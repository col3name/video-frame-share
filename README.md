# Telegram Save Frame Demo

An iOS 26 prototype of Telegram's video player with a **Save Frame to Photos** action. Built with SwiftUI and AVFoundation, the player opens a bundled video and extracts the selected frame as a PNG.

<p>
  <img src="docs/previews/save-frame-menu.webp" width="360" alt="Save Frame menu">
  <img src="docs/previews/share-menu.webp" width="360" alt="Share menu">
</p>

[Watch promo video](Artifacts/promo.mp4)

## What's in it

- **Player** — Telegram-style glass controls, playback speed, timeline scrubbing and 15-second jumps.
- **Save frame** — Pauses playback and saves the selected frame to Photos as a PNG. A confirmation appears at the bottom of the player.
- **Share frame or video** — Tap Share and choose **This Frame** to send the current frame as an image, or **This Video** to send the full video. Share via the iOS share sheet or the mock chat picker.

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

A recording of the confirmation is in [SavePhotosNotification.mp4](Artifacts/SavePhotosNotification.mp4).

## Layout

- `Sources/` — App entry point, player UI and model, share panel, frame extraction and Photos writing.
- `Resources/` — Bundled video, preview and mock chat portraits.
- `Artifacts/` — Screenshots and recordings of the prototype.
- `References/` — Player UI reference.
- `FeedPrototypeIntegration/` — Notes for integrating the player into FeedPrototype.
- `project.yml` — XcodeGen project definition.

## FeedPrototype integration

The standalone app follows the iOS 26 project conventions of [FeedPrototype](https://github.com/IlyaGrshin/FeedPrototype). See [integration notes](FeedPrototypeIntegration/README.md) for adding the player to that app. The demo has no third-party runtime dependencies or network requests.
