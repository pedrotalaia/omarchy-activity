# pirate.activity

```text
       _           _                    _   _       _ _
 _ __ (_)_ __ __ _| |_ ___    __ _  ___| |_(_)_   _(_) |_ _   _
| '_ \| | '__/ _` | __/ _ \  / _` |/ __| __| \ \ / / | __| | | |
| |_) | | | | (_| | ||  __/ | (_| | (__| |_| |\ V /| | |_| |_| |
| .__/|_|_|  \__,_|\__\___|  \__,_|\___|\__|_| \_/ |_|\__|\__, |
|_|                                                       |___/
```

Live CPU and memory usage on the Omarchy top bar. Click opens Activity Monitor (`btop`); right-click opens settings.

## Screenshots

| Normal | Past a warn threshold | Icons off |
|--------|-----------------------|-----------|
| ![CPU and memory in the bar](assets/bar-normal.png) | ![Urgent color under load](assets/bar-busy.png) | ![Numbers only](assets/bar-no-icons.png) |

Right-click for settings:

<img src="assets/settings.png" alt="Settings popup" width="400">

## Install

```bash
omarchy plugin add https://github.com/pedrotalaia/omarchy-activity.git --enable
omarchy bar put pirate.activity --section right
```

## Usage

- Left click: open Activity Monitor (or settings, if that option is off)
- Right click: settings popup
- Middle click: refresh now
- Turns urgent-colored past the CPU/memory warn thresholds

## Customize

Right-click the widget, or use the CLI (values persist in `~/.config/omarchy/shell.json`):

```bash
omarchy bar set pirate.activity showCpu true --json
omarchy bar set pirate.activity showMem true --json
omarchy bar set pirate.activity showIcons true --json
omarchy bar set pirate.activity clickOpens true --json
omarchy bar set pirate.activity interval 2 --json
omarchy bar set pirate.activity cpuWarn 85 --json
omarchy bar set pirate.activity memWarn 90 --json

omarchy bar get pirate.activity interval
```

| Key | Default | Meaning |
|-----|---------|---------|
| `showCpu` | `true` | Show CPU % |
| `showMem` | `true` | Show memory % |
| `showIcons` | `true` | Show CPU/memory icons |
| `clickOpens` | `true` | Left-click opens Activity Monitor |
| `interval` | `2` | Refresh every N seconds (1–10) |
| `cpuWarn` | `85` | Urgent color at this CPU % |
| `memWarn` | `90` | Urgent color at this memory % |

## Troubleshooting

If the bar shows the word `label` in place of the stats after an update, the shell is still running the old widget. Restart it with `omarchy restart shell`.
