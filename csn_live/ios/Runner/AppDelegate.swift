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
  private var pageLoaded = false
  private var loadFailed = false
  private var captureActive = false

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
      pageLoaded = false
      loadFailed = false
      webView.load(URLRequest(url: url)); result(true)
    case "startCapture":
      guard let path = args["directory"] as? String else {
        result(FlutterError(code: "bad_directory", message: "Overlay capture folder is missing.", details: nil)); return
      }
      if !pageLoaded {
        result(false); return
      }
      let directory = URL(fileURLWithPath: path, isDirectory: true)
      do {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let oldFrames = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil).filter { $0.lastPathComponent.hasPrefix("frame_") }
        oldFrames.forEach { try? FileManager.default.removeItem(at: $0) }
        captureDirectory = directory
        frameCount = 0
        captureActive = true
        captureFrame()
        captureTimer?.invalidate()
        captureTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in self?.captureFrame() }
        result(true)
      } catch {
        result(FlutterError(code: "capture_start_failed", message: error.localizedDescription, details: nil))
      }
    case "stopCapture":
      captureActive = false
      captureTimer?.invalidate(); captureTimer = nil
      result(["count": frameCount, "directory": captureDirectory?.path ?? ""])
    case "captureFrameCount":
      result(frameCount)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func captureFrame() {
    guard captureActive, pageLoaded, let directory = captureDirectory, !captureInFlight else { return }
    captureInFlight = true
    let configuration = WKSnapshotConfiguration()
    configuration.afterScreenUpdates = true
    webView.takeSnapshot(with: configuration) { [weak self] image, error in
      guard let self else { return }
      self.captureInFlight = false
      guard self.pageLoaded else { return }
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

  func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
    pageLoaded = false
    loadFailed = false
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    if loadFailed { return }
    pageLoaded = true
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
      emitOverlayLoadError("OBS overlay returned an HTTP error (\(response.statusCode)). Check its URL and access settings.")
      decisionHandler(.cancel)
      return
    }
    decisionHandler(.allow)
  }

  private func emitOverlayLoadError(_ message: String = "OBS overlay could not load. Check the overlay link and internet connection.") {
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      self.pageLoaded = false
      self.loadFailed = true
      self.eventSink?(["type": "loadError", "message": message])
    }
  }

  func dispose() {
    captureActive = false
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
  private var hardwareDecoder = true
  private var outputTimer: Timer?
  private var videoOutReported = false
  private var pendingReported = false
  private var pendingTicks = 0
  private var trackSelectAttempts = 0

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
      let address = (args["url"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      guard !address.isEmpty, let url = URL(string: address) else {
        result(FlutterError(code: "bad_request", message: "A valid camera address is required.", details: nil)); return
      }
      let forceTcp = args["forceTcp"] as? Bool ?? false
      hardwareDecoder = args["hardwareDecoder"] as? Bool ?? true
      stopOutputTimer()
      resetVideoOutputState()
      lastRecordingPath = nil
      player.stop()
      let media = VLCMedia(url: url)
      media.addOption(":network-caching=1200")
      if forceTcp { media.addOption(":rtsp-tcp") }
      // Match the Android retry ladder: the third attempt turns hardware
      // decoding off, so the stream falls back to software decoding.
      if !hardwareDecoder { media.addOption(":avcodec-hw=none") }
      player.media = media
      emit("connecting", ["transport": forceTcp ? "tcp" : "auto", "hardwareDecoder": hardwareDecoder])
      player.play()
      startOutputTimer()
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
      stopOutputTimer()
      resetVideoOutputState()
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
    case .playing:
      let size = player.videoSize
      let hasTrack = player.currentVideoTrackIndex > 0
      let trackCount = Int(player.numberOfVideoTracks)
      emit("playing", [
        "width": Int(size.width),
        "height": Int(size.height),
        "videoTrack": hasTrack,
        "videoTracks": trackCount,
      ])
      // Some live RTSP feeds reach Playing before a video stream is selected.
      // Enable the first real video track so LibVLC can create its output.
      if !player.hasVideoOut && !hasTrack && trackSelectAttempts == 0 {
        trackSelectAttempts = 1
        selectFirstVideoTrack()
      }
    case .error:
      stopOutputTimer()
      resetVideoOutputState()
      emit("error", ["message": "LibVLC reported an RTSP playback error. Check the address, credentials, network, and camera stream format."])
    case .ended:
      stopOutputTimer()
      resetVideoOutputState()
      emit("ended")
    case .stopped:
      stopOutputTimer()
      resetVideoOutputState()
      emit("stopped")
    case .paused: emit("paused")
    @unknown default: break
    }
  }

  private func startOutputTimer() {
    stopOutputTimer()
    let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in self?.checkVideoOutput() }
    RunLoop.main.add(timer, forMode: .common)
    outputTimer = timer
  }

  private func stopOutputTimer() {
    outputTimer?.invalidate()
    outputTimer = nil
  }

  private func resetVideoOutputState() {
    videoOutReported = false
    pendingReported = false
    pendingTicks = 0
    trackSelectAttempts = 0
  }

  private func checkVideoOutput() {
    guard player.state == .playing else { return }
    let size = player.videoSize
    let hasOut = player.hasVideoOut
    if hasOut && size.width > 0 && size.height > 0 {
      pendingTicks = 0
      if !videoOutReported {
        videoOutReported = true
        emit("videoOutput", ["width": Int(size.width), "height": Int(size.height), "outputs": 1])
      }
      return
    }
    if !hasOut {
      pendingTicks = 0
      if videoOutReported {
        videoOutReported = false
        emit("videoOutputLost")
      }
      if trackSelectAttempts < 3 {
        trackSelectAttempts += 1
        selectFirstVideoTrack()
      }
      return
    }
    // Video output exists but the track has no reported size yet.
    pendingTicks += 1
    if pendingTicks >= 4 && !pendingReported {
      pendingReported = true
      emit("videoOutputPending", ["outputs": 1, "width": Int(size.width), "height": Int(size.height)])
    }
  }

  private func selectFirstVideoTrack() {
    guard player.numberOfVideoTracks > 0, player.currentVideoTrackIndex <= 0 else { return }
    let ids = player.videoTrackIndexes.compactMap { ($0 as? NSNumber)?.int32Value }
    guard let first = ids.first(where: { $0 > 0 }) else { return }
    player.currentVideoTrackIndex = first
    NSLog("RtspStreamer: selected video track %d of %d", first, player.numberOfVideoTracks)
  }

  func mediaPlayerStartedRecording(_ player: VLCMediaPlayer) {
    emit("recording", ["active": true])
  }
  func mediaPlayer(_ player: VLCMediaPlayer, recordingStoppedAtPath path: String) {
    lastRecordingPath = path
    emit("recording", ["active": false, "path": path])
  }

  deinit {
    outputTimer?.invalidate()
    methodChannel.setMethodCallHandler(nil)
    eventChannel.setStreamHandler(nil)
    player.stop()
    player.delegate = nil
    player.drawable = nil
  }
}
