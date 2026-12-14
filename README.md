# AI Quota (`com.ymwm.aiquota`)

A KDE Plasma 6 desktop and panel widget for monitoring **Antigravity** and **Codex** 5h/weekly quotas, local usage heatmaps, and daily bar charts.

## Features

- **Minimal by default**: On the desktop, displays only the **5h** and **Weekly** remaining progress bars for Antigravity (Gemini & Claude/GPT) and Codex.
- **Click for details**: Clicking the card opens a floating telemetry popup with:
  - All quota pools and reset countdowns
  - Source filter (`All`, `Antigravity`, `Codex`) and metric toggle (`Tokens`, `Requests`)
  - 16-week activity heatmap with per-day hover tooltip
  - 14-day daily usage bar chart with hover tooltip
- **Panel support**: Collapses to compact `AGY` / `CDX` percentages when placed on a panel.

## Requirements

- KDE Plasma 6.0+ (`QtQuick`, `Kirigami`, `Plasma5Support`)
- Python 3
- `agy-stats` in `~/.local/bin/agy-stats` or `PATH` (for Antigravity)
- `codex` CLI + `~/.codex/state_5.sqlite` (for Codex)

## Install / Upgrade

```bash
kpackagetool6 -t Plasma/Applet -i .
# Upgrade existing installation:
kpackagetool6 -t Plasma/Applet -u .
systemctl --user restart plasma-plasmashell.service
```
