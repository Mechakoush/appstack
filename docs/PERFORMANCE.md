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

2026-12-06, AppStack 0.1.2 built from `main` (with the post-release fixes), macOS 27.2.1, Mac16,5 (Apple M4 Max, 48 GB), on AC power.

| Measurement | Result |
|---|---|
| AppStack processes at rest | 0 |
| Window open, idle: CPU | 0.0 % (average over 5 s) |
| Window open, idle: memory | 30.5 MB physical footprint (89.1 MB RSS) |
| Widget extension (run by macOS) | 42.5 MB RSS; 6.2 % CPU in one sample, likely while macOS was rendering (not investigated) |
| Link → app in front, cold start of the app | 400 ms (1 run, Calculator) |
| Link → app in front, app already running | 130–213 ms (4 runs, Calculator); median of all 5 runs including the cold one: 181 ms |
| AppStack quits after a real widget click | Yes: no AppStack process 5 s after clicking an icon (checked by hand) |

Notes:
- In this run the script's own quit check failed: after `open appstack://…` from Terminal, AppStack kept running. A real widget click, checked by hand right after, did quit. The script now makes sure AppStack is quit before timing and records how it ran if it stays open. Why Terminal's `open` behaves differently was not investigated.
- One Mac, one app, 5 runs: indicative, not a benchmark. Timing resolution is about ±30 ms.
