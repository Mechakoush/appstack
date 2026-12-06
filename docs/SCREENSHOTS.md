# Taking README screenshots

Screenshots must come from the real app on a Mac. Do not use mockups.

1. Use a plain, uncluttered wallpaper and an empty desktop (temporarily move desktop files into a folder, or use a separate macOS user account).
2. Use apps you're happy to show publicly. The README uses `docs/images/widget-medium.png` (a medium widget) and `docs/images/window.png` (the AppStack window).
3. Window screenshots (no shadow, transparent background): press ⇧⌘4, then Space, then hold ⌥ and click the AppStack window. Or:
   ```bash
   screencapture -o -w docs/images/window.png
   ```
4. Widget: ⇧⌘4 and drag around the widget. Screenshot tools that hide desktop widgets (some third-party ones do) won't work; use macOS's own.
5. Check every screenshot for personal information: app names you would not share, notifications, your user name in a window title, file names on the desktop.
6. Keep images under ~500 KB (`sips -Z 1600 docs/images/*.png`) and strip metadata before committing (the images in the repository contain only image data). Update the `alt` text in `README.md` if the content changed.
