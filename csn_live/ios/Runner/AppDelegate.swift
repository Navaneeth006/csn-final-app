import Flutter
import UIKit
import MobileVLCKit
import WebKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RtspStreamerNativePlayer") else { return }
    registrar.register(
      RtspStreamerPlayerFactory(messenger: registrar.messenger()),
      withId: "csn_live/native_player"
    )
    registrar.register(
      CsnBrowserOverlayFactory(messenger: registrar.messenger()),
      withId: "csn_live/browser_overlay"
    )
  }
}

private final class CsnBrowserOverlayFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger
  init(messenger: FlutterBinaryMessenger) { self.messenger = messenger }
  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol { FlutterStandardMessageCodec.sharedInstance() }
  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    CsnBrowserOverlayView(frame: frame, viewId: viewId, messenger: messenger)
  }
}

private final class CsnBrowserOverlayView: NSObject, FlutterPlatformView, FlutterStreamHandler, WKNavigationDelegate {
  private let webView: WKWebView
  private let methodChannel: FlutterMethodChannel
  private let eventChannel: FlutterEventChannel
  private var eventSink: FlutterEventSink?
  private var captureTimer: Timer?
  private var captureDirectory: URL?
  private var frameCount = 0
  private var captureInFlight = false

  init(frame: CGRect, viewId: Int64, messenger: FlutterBinaryMessenger) {
    let configuration = WKWebViewConfiguration()
    webView = WKWebView(frame: frame, configuration: configuration)
    methodChannel = FlutterMethodChannel(name: "csn_live/overlay/\(viewId)", binaryMessenger: messenger)
    eventChannel = FlutterEventChannel(name: "csn_live/overlay_events/\(viewId)", binaryMessenger: messenger)
    super.init()
    webView.navigationDelegate = self
    webView.isOpaque = false
    webView.backgroundColor = .clear
    webView.scrollView.backgroundColor = .clear
    webView.scrollView.isScrollEnabled = false
    methodChannel.setMethodCallHandler(handle)
    eventChannel.setStreamHandler(self)
  }

  func view() -> UIView { webView }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "load":
      guard let raw = args["url"] as? String, let url = URL(string: raw) else {
        result(FlutterError(code: "bad_url", message: "Overlay link is missing.", details: nil)); return
      }
      webView.load(URLRequest(url: url)); result(true)
    case "startCapture":
      guard let path = args["directory"] as? String else {
        result(FlutterError(code: "bad_directory", message: "Overlay capture folder is missing.", details: nil)); return
      }
      let directory = URL(fileURLWithPath: path, isDirectory: true)
      do {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let oldFrames = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil).filter { $0.lastPathComponent.hasPrefix("frame_") }
        oldFrames.forEach { try? FileManager.default.removeItem(at: $0) }
        captureDirectory = directory
        frameCount = 0
        captureTimer?.invalidate()
        captureTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in self?.captureFrame() }
        captureFrame()
        result(true)
      } catch {
        result(FlutterError(code: "capture_start_failed", message: error.localizedDescription, details: nil))
      }
    case "stopCapture":
      captureTimer?.invalidate(); captureTimer = nil
      result(["count": frameCount, "directory": captureDirectory?.path ?? ""])
    case "captureFrameCount":
      result(frameCount)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func captureFrame() {
    guard let directory = captureDirectory, !captureInFlight else { return }
    captureInFlight = true
    let configuration = WKSnapshotConfiguration()
    configuration.afterScreenUpdates = true
    webView.takeSnapshot(with: configuration) { [weak self] image, error in
      guard let self else { return }
      self.captureInFlight = false
      guard let image else {
        if let error { self.eventSink?(["type": "captureError", "message": error.localizedDescription]) }
        return
      }
      let scale = min(1.0, 1280.0 / max(image.size.width, image.size.height))
      let targetSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
      let format = UIGraphicsImageRendererFormat.default()
      format.scale = 1
      format.opaque = false
      let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
      let resizedImage = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: targetSize)) }
      guard let data = resizedImage.pngData() else {
        self.eventSink?(["type": "captureError", "message": "Could not encode an OBS overlay frame."])
        return
      }
      let file = directory.appendingPathComponent(String(format: "frame_%06d.png", self.frameCount))
      do { try data.write(to: file, options: .atomic); self.frameCount += 1 }
      catch { self.eventSink?(["type": "captureError", "message": error.localizedDescription]) }
    }
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    eventSink = events; return nil
  }
  func onCancel(withArguments arguments: Any?) -> FlutterError? { eventSink = nil; return nil }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    webView.evaluateJavaScript("document.documentElement.style.background='transparent';document.body.style.background='transparent';document.body.style.margin='0';document.body.style.overflow='hidden';")
    eventSink?(["type": "loaded"])
  }

  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
    emitOverlayLoadError()
  }

  func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
    emitOverlayLoadError()
  }

  func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
    if navigationResponse.isForMainFrame,
       let response = navigationResponse.response as? HTTPURLResponse,
       response.statusCode >= 400 {
      emitOverlayLoadError()
      decisionHandler(.cancel)
      return
    }
    decisionHandler(.allow)
  }

  private func emitOverlayLoadError() {
    DispatchQueue.main.async { [weak self] in
      self?.eventSink?(["type": "loadError", "message": "OBS overlay could not load. Check the overlay link and internet connection."])
    }
  }

  func dispose() {
    captureTimer?.invalidate(); captureTimer = nil
    methodChannel.setMethodCallHandler(nil); eventChannel.setStreamHandler(nil)
    webView.stopLoading(); webView.navigationDelegate = nil
  }
}

private final class RtspStreamerPlayerFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger
  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }
  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol { FlutterStandardMessageCodec.sharedInstance() }
  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    RtspStreamerPlayerView(frame: frame, viewId: viewId, messenger: messenger)
  }
}

private final class RtspStreamerPlayerView: NSObject, FlutterPlatformView, FlutterStreamHandler, VLCMediaPlayerDelegate {
  private let rootView: UIView
  private let player = VLCMediaPlayer()
  private let methodChannel: FlutterMethodChannel
  private let eventChannel: FlutterEventChannel
  private var eventSink: FlutterEventSink?
  private var lastRecordingPath: String?

  init(frame: CGRect, viewId: Int64, messenger: FlutterBinaryMessenger) {
    rootView = UIView(frame: frame)
    rootView.backgroundColor = .black
    methodChannel = FlutterMethodChannel(name: "csn_live/player/\(viewId)", binaryMessenger: messenger)
    eventChannel = FlutterEventChannel(name: "csn_live/events/\(viewId)", binaryMessenger: messenger)
    super.init()
    player.drawable = rootView
    player.delegate = self
    methodChannel.setMethodCallHandler(handle)
    eventChannel.setStreamHandler(self)
  }

  func view() -> UIView { rootView }

  private func emit(_ type: String, _ details: [String: Any] = [:]) {
    DispatchQueue.main.async { [weak self] in
      var event = details
      event["type"] = type
      self?.eventSink?(event)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "connect":
      guard let address = args["url"] as? String, let url = URL(string: address) else {
        result(FlutterError(code: "bad_request", message: "A valid camera address is required.", details: nil)); return
      }
      player.stop()
      let media = VLCMedia(url: url)
      media.addOption(":network-caching=700")
      if args["forceTcp"] as? Bool == true { media.addOption(":rtsp-tcp") }
      player.media = media
      emit("connecting", ["transport": (args["forceTcp"] as? Bool == true) ? "tcp" : "auto"])
      player.play()
      result(true)
    case "startRecording":
      guard let directory = args["directory"] as? String else { result(false); return }
      lastRecordingPath = nil
      // MobileVLCKit returns true when recording starts successfully.
      result(player.startRecording(atPath: directory))
    case "stopRecording":
      _ = player.stopRecording()
      result(lastRecordingPath as Any? ?? NSNull())
    case "mute":
      player.audio?.volume = (args["muted"] as? Bool == true) ? 0 : 100
      result(true)
    case "disconnect":
      player.stop(); emit("disconnected"); result(true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    eventSink = events
    return nil
  }
  func onCancel(withArguments arguments: Any?) -> FlutterError? { eventSink = nil; return nil }

  func mediaPlayerStateChanged(_ notification: Notification) {
    switch player.state {
    case .opening: emit("opening")
    case .buffering: emit("buffering")
    case .playing: emit("playing", ["width": Int(player.videoSize.width), "height": Int(player.videoSize.height)])
    case .error: emit("error", ["message": "LibVLC reported an RTSP playback error. Check the address, credentials, network, and camera stream format."])
    case .ended: emit("ended")
    case .stopped: emit("stopped")
    case .paused: emit("paused")
    @unknown default: break
    }
  }

  func mediaPlayerStartedRecording(_ player: VLCMediaPlayer) {
    emit("recording", ["active": true])
  }
  func mediaPlayer(_ player: VLCMediaPlayer, recordingStoppedAtPath path: String) {
    lastRecordingPath = path
    emit("recording", ["active": false, "path": path])
  }

  deinit {
    methodChannel.setMethodCallHandler(nil)
    eventChannel.setStreamHandler(nil)
    player.stop()
    player.delegate = nil
    player.drawable = nil
  }
}


