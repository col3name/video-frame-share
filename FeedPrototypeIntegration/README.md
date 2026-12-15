# Integrating Save Frame into FeedPrototype

The player is a standalone SwiftUI view targeting iOS 26.

1. Copy the Swift files from `Sources/` into the FeedPrototype app target, except `TelegramSaveFrameDemoApp.swift`.
2. Add `Resources/Demo.mp4`, `Resources/DemoPreview.jpg` and the `Resources/ChatPortraits/` folder to the app bundle. Preserve the `ChatPortraits` folder structure for the share panel.
3. Add the following key to the app's Info.plist.

```xml
<key>NSPhotoLibraryAddUsageDescription</key>
<string>Save the selected video frame to your Photos library.</string>
```

4. Present `TelegramVideoPlayerView()` from a navigation destination or sheet. The optional `onClose` callback can return the user to the feed.

For XcodeGen projects, include the sources and resources in `project.yml` and regenerate the project with `xcodegen generate`. The share panel's chat list is mocked and can be replaced with app data.
