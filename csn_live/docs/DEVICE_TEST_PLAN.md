# Device test plan

Run these on a real iPhone, and later on an Android phone. A simulator has no camera, so it cannot test the scan or the recording.

Write down the test number and what happened. A photo of the screen helps.

## Before you start

1. The iPhone and the camera are on the same Wi-Fi network.
2. The camera is on and its stream link is known, for example `rtsp://192.168.1.50:554/stream1`.
3. One camera QR label exists. Make it in the app: **Account → Admin / Club sign in → Set up a camera QR**.
4. The Mac is connected to the iPhone by cable, and the app is installed with:

   ```bash
   flutter run --dart-define-from-file=firebase_defines.json
   ```

5. The phone clock and time zone are correct, because event status depends on them.

---

## Test 1 — The app opens

**Do:** tap the CSN.Live icon.
**Expect:** the Home screen opens with no error. Clubs and events from Firebase show. No spinner that never stops.
**If it fails:** if the list is empty, the Firebase values did not reach the build. Run the `flutter run` command above again.

## Test 2 — Admin sign-in

**Do:** person icon → **Admin / Club sign in** → `admin@csnlive.app` with the Admin password from the private handoff file.
**Expect:** the Admin dashboard opens. You can see both clubs.
**If it fails:** a red message under the form says why (wrong password, no internet, no role).

## Test 3 — Club sign-in sees one club only

**Do:** sign out, then sign in as `redtable@csnlive.app` with the Red Table password from the private handoff file.
**Expect:** only Red Table and its events. No City Cues. Try to open a City Cues event by hand: it must not let you edit.

## Test 4 — Add, edit and delete a club (Admin)

**Do:** sign in as Admin → clubs → add a test club called `Test Club` with a logo image.
**Expect:** a confirmation message, and the club shows on the Clubs screen. Open it again, change the name, save. Then delete it.
**Expect on delete:** a confirm dialog first, then the club disappears. A snackbar says every phone updates.

## Test 5 — Add an event

**Do:** as Admin, add an event for a club with a poster image, a YouTube link and a start and end time.
**Expect:** the poster shows on the Events screen. The YouTube link opens when tapped.
**Also check:** tap **Save** in the Add event form with no title. **Expect:** a message says "Enter an event title." and nothing is sent to Firestore.
**Also check:** use a title with 161 or more characters. **Expect:** a message says to use 160 characters or fewer.
**Also check:** if Firestore refuses an event, **Expect:** a clear message about signing in as the Admin or the club (not only the raw "permission denied" text), the event does not stay in the list, and the error is in the app log (**Send app log**).
**Also check:** sign in as a club account and add an event for that club. **Expect:** it saves and appears on the Events screen.

## Test 6 — Event status changes by time

**Do:** make three events: one in the past, one with a start time 5 minutes from now and an end 1 hour from now, one in the future.
**Expect:** the labels read Completed, Live, Upcoming. Turn off automatic timing and set the status by hand; it must stay as you set it.

## Test 7 — QR scan

**Do:** Home → the scan icon in the top bar → allow the camera → point it at the camera QR label.
**Expect:** the scanner closes and the live view opens for that camera. No crash.
**Also check:** scan a QR that is not a CSN.Live camera label. **Expect:** the page stays open and a help note says the QR is not a CSN.Live camera label. The note also says to connect the phone to the same Wi-Fi as the camera, try again, and contact CSN.Live support if it still fails.
**Also check:** deny the camera permission. **Expect:** a panel says the camera could not open, with a **Try again** button and a **Send app log** button. No crash and no sign out.
**Also check:** open the app log after a scan. **Expect:** the log has lines about the scanner, such as "scanner: page opened" and "scanner: camera start requested". Tap **Send app log** to share it with support.

## Test 7b — Camera error panel

**Do:** open a camera link while the phone is not on the camera Wi-Fi. Wait for the error.
**Expect:** the error panel shows the error, a line about the same Wi-Fi and CSN.Live support, a **Try again** button and a **Send app log** button. Tap **Try again** when the Wi-Fi is back; the live feed connects. No sign out.

## Test 8 — Camera link accepted

**Do:** in camera setup, paste `rtsp://…`, then `http://…/stream.m3u8`, then a wrong link such as `ftp://x`.
**Expect:** the first two are accepted. The `ftp://` link shows a message that lists RTSP, RTSPS, RTMP, RTMPS and HTTP/HTTPS.

## Test 9 — Live camera plays

**Do:** save the camera, then open the live view and press play.
**Expect:** the video plays within a few seconds. Sound plays if the camera sends sound.
**If it fails:** check the phone is on the same Wi-Fi, and the link opens in VLC on the Mac.

## Test 10 — Record a video (the main test)

**Do:** with the live view playing, press **Record video**. Wait 20 seconds. Press stop.
**Expect:** a short message that the video was saved. Open the phone's **Photos** app: the clip is there, 20 seconds long, and plays.
**Also check:** the in-app Recording Library lists it.
**This is the test that proves it records the camera, not the screen.** Move the phone while recording: the picture must stay steady, because the camera is the source.

## Test 11 — Overlay and its size

**Do:** add an OBS overlay link in camera setup, set the overlay size slider, then record again.
**Expect:** the overlay appears in the saved video at about the size you chose. Change the size and record again to compare.

## Test 12 — Logo on or off

**Do:** turn the **CSN.Live logo on recordings** switch off, make a new QR, scan it, record.
**Expect:** no logo in the top-right of the saved video. Turn it on and repeat: the logo is there.

## Test 13 — Wrong camera and no network

**Do:** connect the phone to mobile data only, then play the camera.
**Expect:** an error message, not a frozen screen. Press stop and go back without a crash.
**Do:** put a wrong stream link in. **Expect:** the player shows an error and the app stays usable.

## Test 14 — Permissions

**Do:** install again, and this time tap **Deny** for the camera, then **Deny** for Photos. Then record and save.
**Expect:** the app explains what to turn on. It does not crash. Then allow both in the phone Settings → CSN.Live and try again.

## Test 15 — Background and lock screen

**Do:** start a recording, then lock the phone, and note what happens.
**Expect (unknown):** iOS may pause the recording. Write down the real result. Do not promise background recording to a client until this test passes.

## Test 16 — Pull to refresh

**Do:** pull the Clubs and Events lists down.
**Expect:** a short spinner, then fresh data. No error.

## Test 17 — Two phones stay in sync

**Do:** sign in as Admin on the iPhone. On the Android phone or the Windows app, add a club.
**Expect:** the new club appears on the iPhone within a few seconds, without a restart.

## Test 18 — Sign out

**Do:** sign out from the Account screen, then open the staff screens.
**Expect:** the app asks you to sign in. The public screens still work.

## Test 19 — Long recording stop

**Do:** skip this test unless you have time and space. The limit is 60 minutes by design.
**Expect:** the recording stops by itself and is saved.

## Test 20 — iPhone-only checks

1. First launch: **Settings → General → VPN & Device Management → your Apple ID → Trust**. The app does not open before this.
2. The phone asks for **Local Network** permission when the camera plays. Allow it. If you said no, the camera will not connect.
3. Rotate the phone during playback and during a recording. Note the result.

## Test 21 — Recordings grid and actions

**Do:** open **Recordings** with at least three completed videos.
**Expect:** square video tiles show a central play control and a three-dot menu. Tap a tile to play it. Use its menu to share, save to Gallery, or delete it from CSN.Live.
**Also check:** long-press a tile, select another, use **Select all**, then share both. Cancel a delete confirmation once; no files should be removed. Confirm a delete; the selected app recordings disappear. A previous Gallery copy remains there, as the confirmation explains.

## Test 22 — More than one phone on one camera QR

**Do:** connect two phones to the camera Wi-Fi and scan the same camera QR on both.
**Expect:** each phone attempts its own RTSP connection and can record to its own local storage. Neither recording is sent to the other phone or Firebase.
**If one phone buffers or cannot connect:** check the camera model's simultaneous RTSP client limit and the Wi-Fi access point load. The QR label itself does not increase that limit. Try one phone at a time and record the difference.

## Test 23 — Android screen lock and interruptions

**Do:** on Android, start a short recording, lock the screen for two minutes, then unlock and stop it using CSN.Live. Repeat once while the app is in the background. If practical, receive a phone call during a short test.
**Expect:** the foreground recording notification remains visible and its Stop action works. The app uses CPU and Wi-Fi locks while the recording service is active. After a call or network interruption, check the saved video for gaps and check the overlay; a live camera or overlay can still pause even while the service remains active.
**Power loss/force-stop:** do not treat these as protected cases. Shutting down the phone, force-stopping the app, or losing battery can interrupt the camera source before CSN.Live finalizes the MP4.

## Test 24 — Low storage and failed finalization

**Do:** with a few hundred MB free, record a short clip and stop. Do not fill storage deliberately on a device with important data.
**Expect:** successful finalization verifies a video stream and decodes a frame before showing success and copying to Gallery. If encoding or storage fails, the app displays an error and does not claim the unusable output was saved. Check the app log and available storage.

---

## What to send back

For every test that fails, send:

1. The test number.
2. What you did.
3. What you saw, or a photo of the screen.
4. The phone model and the iOS version.

The red text from `flutter run` in the Terminal is the most useful thing of all. Copy the last 30 lines.
