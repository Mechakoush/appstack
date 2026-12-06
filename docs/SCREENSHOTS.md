# Taking README screenshots

Screenshots must come from the real app on a Mac. Do not use mockups.

1. Use a plain, uncluttered wallpaper and an empty desktop (temporarily move desktop files into a folder, or use a separate macOS user account).
2. Add three widgets of different sizes, each showing a different collection.
3. Window screenshots (no shadow, transparent background): press ⇧⌘4, then Space, then hold ⌥ and click the AppStack window. Or:
   ```bash
   screencapture -o -w docs/images/window.png
   ```
4. Desktop with widgets: ⇧⌘4 and drag around the widgets, or:
   ```bash
   screencapture -R 0,0,1440,900 docs/images/widgets-desktop.png
   ```
5. Check every screenshot for personal information: app names you would not share, notifications, your user name in a window title, file names on the desktop.
6. Keep images under ~500 KB (`sips -Z 1600 docs/images/*.png`), then uncomment the screenshot block at the top of `README.md`.
