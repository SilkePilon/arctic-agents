<img src="assets/logo.png" width="96" alt="">

# Agents

A plugin for [Arctic](https://github.com/Dither-shell/Arctic-shell) that shows your coding agents: who works, who needs you, and what is left of your plans.

![The chip in the bar with its panel, and the desktop cards](assets/screenshot.png)

It finds Claude Code, Codex, Antigravity, Gemini CLI and OpenCode.

- A chip sits in the bar, next to Wi-Fi, while an agent works or needs you. Click it for all sessions.
- A desktop card lists the sessions. There is a compact size, and a second card for plan limits. Drag them where you want.
- A message comes up when an agent is done or asks you something, unless its window is in front.
- Click a session to go to its window. This needs Hyprland.

## Install

Open Settings → Plugins in Arctic and install Agents. You need plugin API 1.0 or later and Python 3.

To run it from a clone:

```bash
arctic plugins dev .
arctic plugins reload silkepilon.agents
```

## Options

Everything is in Settings → Plugins → Agents: where the chip is, which cards are on the desktop, messages, and motion.

The chip in the bar needs plugin API 1.3. On an older Arctic there is a tab beside the notch instead, and you can pick that on a newer one too. The tab lies under the bar, so the open notch covers it. If you use the full-width bar, turn on "Over the bar".

To open the panel from a keybind, call `agents toggle` over IPC:

```bash
qs -p ~/.local/share/arctic/shell/shell.qml ipc call agents toggle
```

## What it reads

`scripts/agents.py` reads the session files and databases these tools keep in your home folder, and `/proc` to see which ones run. It runs only while something shows agents or messages are on.

`scripts/usage.py` reads the plan limits Claude Code and Codex last saved. For Antigravity it runs `agy usage --json`, which asks Google. It runs only while the panel is open or the plan card is on.

Claude Code keeps its limits in `~/.claude.json`, which can hold other private settings. The script takes only the usage figures from it. The plugin changes none of these files and sends nothing itself.

## Development

```bash
python3 -m unittest discover -s tests
uv run --with pillow tools/logo.py
```

After changing a shader, rebuild its `.qsb` with the command at the top of the file.

## Licence

MIT. The names and signs of the tools belong to their owners.
