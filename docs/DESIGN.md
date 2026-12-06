# Native visual specification
The goal is a calm launcher that looks like a built-in macOS widget. Real app icons are the only content inside the widget: no collection name, labels or buttons. Do not use SF Symbols in place of real app icons (an SF Symbol is used only for the empty state).

## Widget
System widget families only (small, medium, large, extra large). Icons are square and sit in the family's fixed grid (2×2, 4×2, 4×4, 8×4), filling left-to-right, top-to-bottom. The grid spreads over the whole widget: icon size leaves at least 8 pt between icons and at the edges, and the remaining space is shared equally, so the gaps are equal in each direction. The system provides the container, corner radius, material, light/dark and accented/dimmed rendering; do not draw custom glass, borders or shadows. Icons request full-color rendering in accented mode.

## Interaction
Single click opens the app. Configuration (which collection) uses the system's Edit Widget sheet. Moving, resizing and removing widgets are system behaviors.

## AppStack window
A standard titled window with a collection sidebar and an inset list: name field, app list with icons (drag to reorder, drop .app files to add, remove buttons) and a short note on adding the widget. Standard App, Edit and Window menus. Closing the window quits the app.

## Visual review
Check the widget on light/dark, busy and plain wallpapers, Retina and external displays, at actual size, in active and dimmed desktop states.
