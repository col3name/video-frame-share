# Integrating Save Frame into FeedPrototype

The player is a UIKit controller built with Telegram Display and AsyncDisplayKit, targeting iOS 26. FeedPrototype already includes Display.

1. Copy the Swift files from `Sources/` into the FeedPrototype app target, except `TelegramSaveFrameDemoApp.swift`. Ensure the target links the Display and AsyncDisplayKit products.
2. Add `Resources/Demo.mp4`, `Resources/DemoPreview.jpg` and the `Resources/ChatPortraits/` folder to the app bundle. Preserve the `ChatPortraits` folder structure for the share panel.
3. Add the following key to the app's Info.plist.

```xml
<key>NSPhotoLibraryAddUsageDescription</key>
<string>Save the selected video frame to your Photos library.</string>
```

4. Push `TelegramVideoPlayerController()` onto a navigation controller. The back button returns to the previous controller. If presenting it as a sheet, provide a navigation controller or adapt the close actions to dismiss it.

For XcodeGen projects, include the sources and resources in `project.yml` and regenerate the project with `xcodegen generate`. The share panel's chat list is mocked and can be replaced with app data.
