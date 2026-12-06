# Performance

## Design
- **At rest nothing of AppStack runs.** The widget is rendered by macOS from a saved timeline (policy `.never`); the app reloads it only after a change.
- **No timers, polling or background work.** Saving is debounced by 400 ms after an edit.
- **Widget click:** macOS starts AppStack invisibly, AppStack opens the app and quits about 0.5 s later. That cold start is the main cost of a click.

## How to measure
On a Mac with AppStack installed and at least one collection that contains an app:
```bash
scripts/measure.sh
```
It prints the conditions (macOS, Mac, power) and:
1. whether any AppStack process keeps running at rest, and the widget extension's memory if macOS has it loaded,
2. CPU and memory of the AppStack window while idle,
3. the time from an `appstack://` link (what a widget icon opens) to the app being in front, and to AppStack quitting, over 5 runs.

Limits: timing resolution is about ±30 ms; the time WidgetKit takes to turn a click into the link is not included; the first run starts the app only if it wasn't already running.

## Results
Not measured yet. Paste the output of `scripts/measure.sh` here with the date and the AppStack version.

| Measurement | Result | Conditions |
|---|---|---|
| AppStack processes at rest | not measured | |
| Window open, idle: CPU / memory | not measured | |
| Widget extension memory | not measured | |
| Link → app in front (median of 5) | not measured | |
| Link → AppStack quit (median of 5) | not measured | |
