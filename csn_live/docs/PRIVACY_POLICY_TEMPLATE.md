# CSN.Live Privacy Policy — owner review required

**Effective date:** [add date]  
**Operator:** [legal company/owner name]  
**Contact:** [support email and postal/business address]  
**Public policy URL:** [publish this page at a stable HTTPS address]

CSN.Live helps people browse clubs and events, watch linked YouTube streams, and connect to RTSP cameras using QR labels. Club and Admin accounts can publish club information, event details, images, and stream links.

## Information used by the app

- Account email and authentication identifiers for staff accounts managed by Firebase Authentication.
- Club details, event descriptions, scheduled times, YouTube links, club logos, and event poster images entered by Admins or Club accounts.
- RTSP addresses and optional OBS overlay URLs encoded in camera QR labels. These are used on the device to connect to the camera and are not uploaded to CSN.Live's Firebase database by the app.
- Camera recordings. They are saved on the device and its Photos/Gallery library; this app version does not upload recordings to Firebase.
- Diagnostic and network information handled by Android/iOS, Firebase, or the device platform. [Owner: describe any analytics/crash reporting added before launch; none is configured by default here.]

## How data is used and shared

Firebase Authentication verifies staff accounts. Cloud Firestore publishes club/event records across devices. Firebase Storage stores club logos and event poster images. Public club/event content and image links can be viewed by anyone using the app. YouTube links open YouTube under its own privacy terms. The app does not sell personal information.

Camera connections go directly from the device to the RTSP camera and the configured overlay website. Anyone who can read a printed QR may be able to see the camera address and embedded camera credentials. Use dedicated camera credentials and restrict access to the label/network.

## Retention, security, and deletion

Firebase account and published content are retained until the account owner deletes them or contacts [support contact]. Recordings remain on the device until the user deletes them. Firebase rules restrict edits to Admin and the assigned Club account, but no online system can promise absolute security.

To request account or content deletion, contact [support email] from the account email. [Owner: explain response timing, legal retention exceptions, and how to remove all linked club/event images.] If in-app account creation is added, provide account deletion inside the app before App Store submission.

## Children, locations, and changes

[Owner: set the intended age group and applicable child/privacy compliance language.] The app is intended to connect to cameras on networks chosen by the user; it does not collect precise location by design. We may update this policy and publish the revised effective date here.

This is a drafting template, not legal advice. The business owner must fill every bracketed field, verify each data flow and jurisdiction, publish it, and align the store privacy forms before release.
