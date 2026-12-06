# Product specification
AppStack is a tiny native macOS app launcher delivered as **native WidgetKit desktop widgets**. Each widget shows the original icons of one collection of installed applications; clicking an icon opens that app. It is not a Dock replacement, file manager or productivity platform.

> AppStack is widget-only: there are no custom desktop windows, menu bar icon or login item.

## Required MVP
- Create, rename and delete collections in the AppStack window; names appear in the window and the widget's Edit sheet, never inside the widget.
- Add .app bundles by dragging them from Finder into the window or with Add Applications; reorder and remove apps without deleting them.
- Native widget in small, medium, large and extra large sizes, showing up to 4, 8, 16 and 32 original app icons; the collection is chosen in the widget's Edit sheet.
- Single click on a widget icon launches or activates the app.
- Persist collections and app order across relaunch.
- No Dock icon or background process except while the AppStack window is open; nothing runs at rest.
- Light/dark appearance, Retina and multiple displays follow system widget behavior.
- No internet or account. All data local.

## Out of scope
Cloud sync, folders of documents, AI, subscriptions, search engine, custom icon packs, themes marketplace, global hotkeys, desktop panels and replacing Finder/Dock.

## Defaults
macOS 26 minimum; one empty collection on first launch. Working name AppStack. MIT license. Not notarized; see DISTRIBUTION.md.
