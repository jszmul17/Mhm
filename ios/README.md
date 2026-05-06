# Walkie iOS app

SwiftUI + Apple's `PushToTalk` framework + LiveKit for the audio transport.

## One-time Xcode setup

1. Open Xcode → File → New → Project → **App** (iOS, SwiftUI, Swift).
2. Product name: `WalkieTalkie`. Bundle ID: `com.yourname.walkie`.
3. **Delete** the auto-generated `ContentView.swift` and `WalkieTalkieApp.swift`.
4. Drag the entire `ios/WalkieTalkie/` folder from this repo into the project navigator. Choose **Create groups**, **not** folder references.
5. Project → Target → **Signing & Capabilities**:
   - Enable automatic signing with your Apple Developer team.
   - Click **+ Capability** and add: **Push To Talk**, **Push Notifications**, **Background Modes**.
   - Background Modes: tick *Audio, AirPlay, and Picture in Picture*, *Voice over IP*, *Push to Talk*, *Remote notifications*.
6. Project → Target → **Build Phases** → **Link Binary With Libraries** → add `PushToTalk.framework`.
7. File → Add Package Dependencies →
   `https://github.com/livekit/client-sdk-swift.git` → add `LiveKit` to the WalkieTalkie target.
8. Set the entitlements file on the target's Build Settings → `CODE_SIGN_ENTITLEMENTS = WalkieTalkie/WalkieTalkie.entitlements`.

## The Apple PushToTalk entitlement

Apple **requires** you to request this entitlement explicitly:
https://developer.apple.com/contact/request/push-to-talk

Until they approve it (a few days to a few weeks), the app will compile and run but
`PTChannelManager.channelManager(...)` will throw at startup. Everything else
(channel list, joining channels) still works against the backend.

## Pointing the app at your backend

Two URLs need to be set. Easiest is to set them once in the Simulator/device by
running this in the Xcode debugger console after launching:

```
e UserDefaults.standard.set("https://YOUR-BACKEND.example.com", forKey: "server_url")
e UserDefaults.standard.set("wss://YOUR-PROJECT.livekit.cloud", forKey: "livekit_url")
```

Or hardcode them in `Services/APIClient.swift` (`baseURL`) and
`Services/LiveKitService.swift` (`ServerConfig.livekitURL`).

## What runs in the background

- When **no one is talking**: app is fully suspended. Music plays normally on AirPods.
- When **someone talks**: the backend sends a `apns-push-type: pushtotalk` push.
  iOS resurrects this app silently, calls `incomingPushResult(...)`, which connects to
  LiveKit and plays the audio. The system shows the speaker in the Dynamic Island.
- When **you tap the talk button** (or tap the Dynamic Island PT pill): `requestBeginTransmitting`
  asks the system to activate the mic, ducks music, and we publish to LiveKit.
- Tap again to stop. Music returns to full volume.

## Tap-on / tap-off behavior

The big orange button in `ChannelDetailView` is a toggle (tap to start, tap to stop).
The system Dynamic Island pill is rendered by Apple — tapping it expands the system PT UI
which has its own transmit button. Both call into the same `PTTService` methods so the
behavior is consistent.
