# Telegram Grab the Perfect Moment

An iOS 26 prototype of Telegram's video player with frame capture, Photos saving and sharing to chats. Built on Telegram-iOS's own `Display` framework with AsyncDisplayKit nodes, native glass controls, Telegram context-menu icons and rlottie animations. The player uses a bundled video and a mock chat picker. Frame extraction and Photos saving use AVFoundation and PhotoKit.

<p>
  <img src="docs/previews/display-player.webp" width="360" alt="AsyncDisplayKit player in the iPhone simulator">
</p>

[Earlier prototype promo](Artifacts/promo.mp4)

## What's in it

- **Player** — Telegram-style glass controls, playback speed, timeline scrubbing and 15-second jumps.
- **Save frame** — Pauses playback and saves the selected frame to Photos as a PNG. A confirmation appears at the bottom of the player.
- **Chat** — Return to the chat and reopen the video preview.
- **Share frame or video** — Tap Share and choose **This Frame** to send the current frame as an image, or **This Video** to send the full video. Share via the iOS share sheet or the mock chat picker.
- **Telegram animations** — Share progress, share completion and photo confirmations render bundled TGS files with rlottie.

## Run

Requires Xcode 26 or later and the iOS 26 SDK. The app is iPhone-only and runs in portrait.

```sh
open TelegramSaveFrameDemo.xcodeproj
```

Select the `TelegramSaveFrameDemo` scheme and an iPhone simulator or device. For a device, select your team under **Signing & Capabilities** and change the bundle identifier if needed. Saving to Photos requests add-only permission.

The Xcode project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen). After changing the project layout, edit `project.yml` and run

```sh
xcodegen generate
```

## Try Save Frame

1. Play the video, then pause it or drag the timeline to the desired position.
2. Adjust the position with the timeline.
3. Open **… → Save Frame to Photos** and allow Photos access if prompted.
4. The frame is saved as a PNG. Playback remains paused.

An earlier recording of the confirmation is in [SavePhotosNotification.mp4](Artifacts/SavePhotosNotification.mp4).

## Layout

- `Sources/` — Display nodes for chat, player, menus, notifications and sharing; native controller hosts, playback model, frame extraction and Photos writing.
- `Packages/Display/` — Vendored Telegram Display and AsyncDisplayKit Swift package.
- `Packages/RLottieKit/` — Local rlottie C++ renderer, Objective-C bridge and Swift decoder.
- `Resources/Animations/` — Telegram's Photos, ShareProgress, ShareDone and anim_savemedia TGS assets.
- `Packages/RLottieKit/` — Telegram’s rlottie wrapper and renderer for bundled TGS animations.
- `UITests/` — Simulator UI tests for player controls, saving and sharing.
- `Resources/` — Bundled video, preview and mock chat portraits.
- `Artifacts/` — Screenshots and recordings of the prototype.
- `References/` — Player UI reference.
- `FeedPrototypeIntegration/` — Notes for integrating the player into FeedPrototype.
- `project.yml` — XcodeGen project definition.

## FeedPrototype integration

The standalone app uses the Telegram Display package from [FeedPrototype](https://github.com/IlyaGrshin/FeedPrototype). See [integration notes](FeedPrototypeIntegration/README.md) for adding the player to that app. The package is local and the demo makes no network requests.

## Rendering

Chat, player controls, menus, share selection and confirmation icons are display nodes. Native view controllers host navigation and the system share sheet. AVPlayer and the native glass effect use view-backed nodes. Telegram TGS assets animate the share button and confirmations. Source and license details are in `Packages/RLottieKit/VENDORED`.

## Framework and license

The Display package is vendored from [FeedPrototype](https://github.com/IlyaGrshin/FeedPrototype). Its upstream revision and build differences are documented in `Packages/Display/VENDORED` and `Packages/Display/README.md`. The vendored Telegram code is GPL-2.0; see [LICENSE](LICENSE). Display uses some private UIKit APIs, as described in its README. Review distribution requirements before shipping.

RLottieKit is adapted from `Telegram/WatchApp/Packages/RLottieKit` in the local Telegram-iOS checkout at `15474360f2943ea605e3bb6d0facef7983bbc176`. The TGS files come from `Telegram/Telegram-iOS/Resources` at the same revision. The package adds iOS support and retains the rlottie licenses under `Sources/RLottieCore/rlottie/`. Toasts are in-app overlays.

Context-menu artwork is from Telegram iOS's `submodules/TelegramUI/Images.xcassets/Chat/Context Menu` at the same revision. The frame icon combines Image and AddCircle.

## UI tests

Select the `TelegramSaveFrameDemo` scheme and run tests on an iPhone simulator, or run

```sh
xcodebuild -project TelegramSaveFrameDemo.xcodeproj -scheme TelegramSaveFrameDemo \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -parallel-testing-enabled NO test
```
