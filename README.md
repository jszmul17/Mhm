# Walkie

A walkie-talkie-style group voice app for iOS. Built around Apple's
[`PushToTalk`](https://developer.apple.com/documentation/pushtotalk) framework
so that:

- **Music keeps playing on AirPods.** When someone transmits, iOS automatically
  ducks the music; when they stop, it un-ducks. You don't have to leave the app.
- **The app runs in the background indefinitely.** No polling, no battery drain.
  iOS wakes the app via a special Push to Talk push only when someone is talking.
- **Channels show up in the Dynamic Island.** Apple renders a system pill while
  someone is talking; tapping it shows the active speaker and a transmit button.
- **You don't need to keep the app open.** Speak from the home screen, the
  lock screen, the Dynamic Island, or your in-app talk button.

> **AirPod taps cannot be re-bound by third-party apps.** That's an Apple
> platform restriction, not a limitation of this app. To trigger transmit
> hands-free while wearing AirPods, use one of:
> - Tap the **Dynamic Island** PT pill (one tap on iPhone)
> - "Hey Siri, transmit on `<channel>`"
> - **Apple Watch** side button (works through AirPods)
> - **Action Button** on iPhone 15/16 Pro

## Pieces

| Folder      | What it is                                                               |
| ----------- | ------------------------------------------------------------------------ |
| `ios/`      | SwiftUI app. Uses Apple's `PushToTalk` framework + LiveKit Swift SDK.   |
| `backend/`  | Node.js + Fastify. Channels, users, APNs PT push fan-out, LiveKit JWTs. |

Audio runs phone → **LiveKit** SFU → other phones. The backend never touches
audio bytes, only authorizes who can join which room.

## End-to-end setup (one-time)

You'll need three things from outside this repo:

### 1. An Apple Developer account ($99/yr)

Required to install on real iPhones (Simulator can't test PushToTalk audio fully).

### 2. The `PushToTalk` entitlement

Request it from Apple here:
https://developer.apple.com/contact/request/push-to-talk

It usually takes a few days to a couple of weeks. The app compiles without it
but `PTChannelManager` will fail at startup until Apple approves it on your team.

While waiting, you can still develop everything else (UI, backend, channel
joining) and test on Simulator with the PT pieces stubbed out.

### 3. APNs auth key

Apple Developer → **Certificates, Identifiers & Profiles** → **Keys** →
create a new key with **Apple Push Notifications service (APNs)** checked.
Download the `.p8` file (Apple only lets you download it once). Note the Key ID
and your Team ID.

### 4. LiveKit project

Either:
- **LiveKit Cloud** (easiest, free tier): https://cloud.livekit.io → create a project,
  copy the `wss://` URL, API key, API secret.
- Self-host: https://github.com/livekit/livekit

## Running it

### Backend

```bash
cd backend
cp .env.example .env
# Fill in LIVEKIT_URL/KEY/SECRET, APNS_KEY_ID/TEAM_ID/BUNDLE_ID/KEY_PATH
npm install
npm run migrate
npm run dev
```

For real-device testing, expose it with `ngrok http 8080` and point the iOS app
at the ngrok URL.

### iOS

See `ios/README.md` for the full Xcode setup. TL;DR:

1. Create a fresh Xcode iOS app project named `WalkieTalkie`.
2. Drag the `ios/WalkieTalkie/` folder into it.
3. Add capabilities: **Push To Talk**, **Push Notifications**, **Background Modes**
   (Audio, Voice over IP, Push to Talk, Remote notifications).
4. Add the LiveKit Swift SDK package dependency.
5. Set the entitlements file path on the target.
6. Run on your phone. Run on a friend's phone (TestFlight is the easiest way
   to share).

## Distributing to your coworkers

1. In Xcode, archive the app: Product → Archive.
2. Upload to App Store Connect via the Organizer.
3. Add coworkers as **Internal Testers** in TestFlight.
4. They install TestFlight from the App Store and get the build there.
5. Each opens the app, creates or joins a channel by code, and they're on the air.

## Architecture quick reference

```
                                    ┌────────────────────┐
   ┌──────────────┐                  │  LiveKit SFU       │
   │ iPhone (you) │ ◀─audio (WebRTC)─┤  (LiveKit Cloud or │
   └──────────────┘                  │   self-hosted)     │
        │                            └─────────▲──────────┘
        │ HTTPS                                │
        ▼                                      │ audio
   ┌────────────────────┐                      │
   │  Walkie backend     │  PT push (APNs) ─▶  ┌──────────────┐
   │  (this repo)        │ ───────────────────▶│ iPhone (mate)│
   └────────────────────┘                       └──────────────┘
```

When you tap the talk button:
1. iOS app POSTs `/channels/:id/transmit-start` to the backend.
2. Backend looks up every other member's per-channel PT push token and sends
   `apns-push-type: pushtotalk` to each.
3. Apple wakes their app, calls `incomingPushResult(...)`, the app connects
   to the LiveKit room as subscribe-only.
4. Your app calls `requestBeginTransmitting`. iOS configures the audio
   session (ducking music), then `didBeginTransmittingFrom` fires and we
   publish the mic to LiveKit.
5. Audio flows through the SFU to everyone else's app.
6. Tap the button again → `stopTransmitting` → mic unpublished → music returns.

## Status

This is a scaffold. To turn it into a shipping app you still need to:

- Apple PTT entitlement approval
- Apple Developer signing setup
- Deploy the backend somewhere
- (Optional) swap SQLite for Postgres
- (Optional) add channel admin features (kick, transfer ownership)
- (Optional) message history / who's online indicators
