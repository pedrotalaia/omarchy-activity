# Omarchy Activity

```text
                                _                        _   _       _ _
  ___  _ __ ___   __ _ _ __ ___| |__  _   _    __ _  ___| |_(_)_   _(_) |_ _   _
 / _ \| '_ ` _ \ / _` | '__/ __| '_ \| | | |  / _` |/ __| __| \ \ / / | __| | | |
| (_) | | | | | | (_| | | | (__| | | | |_| | | (_| | (__| |_| |\ V /| | |_| |_| |
 \___/|_| |_| |_|\__,_|_|  \___|_| |_|\__, |  \__,_|\___|\__|_| \_/ |_|\__|\__, |
                                      |___/                                |___/
```

Live system usage on the Omarchy top bar: CPU, memory, CPU temperature, GPU, disk, network, load and swap. Pick the ones you want. Click opens Activity Monitor (`btop`); right-click opens settings.

## Screenshots

| Normal | Past a warn threshold | Icons off |
|--------|-----------------------|-----------|
| ![CPU and memory in the bar](assets/bar-normal.png) | ![Urgent color under load](assets/bar-busy.png) | ![Numbers only](assets/bar-no-icons.png) |

Everything switched on:

![Every metric in the bar](assets/bar-all.png)

Right-click for settings:

<img src="assets/settings.png" alt="Settings popup" width="400">

## Install

```bash
omarchy plugin add https://github.com/pedrotalaia/omarchy-activity.git --enable
omarchy bar put omarchy-activity --section right
```

## Usage

- Left click: open Activity Monitor (or settings, if that option is off)
- Right click: settings popup
- Middle click: refresh now
- Turns urgent-colored when a shown metric passes its warn threshold

## Customize

Right-click the widget, or use the CLI (values persist in `~/.config/omarchy/shell.json`):

```bash
omarchy bar set omarchy-activity showTemp true --json
omarchy bar set omarchy-activity showNet true --json
omarchy bar set omarchy-activity cpuWarn 70 --json
omarchy bar set omarchy-activity diskPath /home

omarchy bar get omarchy-activity interval
```

| Key | Default | Meaning |
|-----|---------|---------|
| `showCpu` | `true` | CPU % |
| `showMem` | `true` | Memory % |
| `showTemp` | `false` | CPU temperature (°C) |
| `showGpu` | `false` | GPU % (AMD, or NVIDIA through `nvidia-smi`) |
| `showDisk` | `false` | Disk space used % |
| `showNet` | `false` | Download and upload speed, in bytes per second |
| `showLoad` | `false` | 1-minute load average |
| `showSwap` | `false` | Swap used % |
| `showIcons` | `true` | Show an icon beside each metric |
| `clickOpens` | `true` | Left-click opens Activity Monitor |
| `interval` | `2` | Refresh every N seconds (1–10) |
| `diskPath` | `/` | Where to measure disk space |
| `cpuWarn` | `85` | Urgent color at this CPU % |
| `memWarn` | `90` | Urgent color at this memory % |
| `tempWarn` | `85` | Urgent color at this temperature (°C) |
| `diskWarn` | `90` | Urgent color at this disk % |

A metric your hardware doesn't report shows `n/a`; Intel GPUs do, for example.

## Development

A running shell keeps compiled QML in memory, so edits to a widget it has already loaded only show after `omarchy restart shell`. That is why the widget sits in a folder named for its version: rename the folder (and `entryPoints` in `manifest.json`) in each release that changes the QML, and updates load live.

```bash
python3 -m unittest discover tests
```

## Troubleshooting

If the bar shows the word `label` in place of the stats after an update, the shell is still running the old widget. Restart it with `omarchy restart shell`.

Earlier versions had the ID `pirate.activity` (up to 1.2) or `pedrotalaia.activity` (1.3). To move over, remove the old one with `omarchy plugin remove <old id>`, then install as above.
