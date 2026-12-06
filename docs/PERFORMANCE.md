# Performance

AppStack runs only while you use it. Nothing runs in the background, and there are no timers.

## Results
Measured on an Apple M4 Max, macOS 27.2.1, 2026-12-06.

| | Result |
|---|---|
| Running at rest | Nothing |
| AppStack window, idle | 0 % CPU, 30 MB memory |
| Widget click → app in front | about 0.2 s (0.4 s if the app wasn't open yet) |
| After the click | AppStack quits on its own |

Slower Macs will take longer. These are 5 runs on one Mac, not a benchmark.

## Measure on your Mac
```bash
scripts/measure.sh
```
It prints your Mac's details and the same numbers. The widget-click time is measured from the link the widget opens, so the moment of the click itself isn't included.
