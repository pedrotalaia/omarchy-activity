# pirate.activity

Live CPU and memory usage on the Omarchy top bar. Click opens Activity Monitor (`btop`).

## Install

```bash
omarchy plugin add https://github.com/pedrotalaia/omarchy-activity.git --enable
omarchy bar put pirate.activity --section right
```

## Usage

- Left click: open Activity Monitor
- Middle click: refresh the sample now
- Turns urgent-colored at ≥85% CPU or ≥90% memory
