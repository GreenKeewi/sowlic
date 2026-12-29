<div align="center">

<img src="assets/screenshot.png" width="628" alt="Sowlic's real menu on a Mac: While Agents Run is selected, 1 agent is working, and a tooltip lists Claude Code and T3 Code">

<img src="assets/logo.png" width="128" alt="Sowlic icon: a wide-awake cat with coffee">

# Sowlic

**S**tay **O**n **W**hen **L**id **I**s **C**losed

A tiny caffeinated cat in your Mac's menu bar that keeps it awake,<br>even with the lid closed, for as long as your coding agents are working.

[![Download](https://img.shields.io/badge/Download-for_Mac-3F7DB5?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/GreenKeewi/sowlic/releases/latest)

[![CI](https://github.com/GreenKeewi/sowlic/actions/workflows/ci.yml/badge.svg)](https://github.com/GreenKeewi/sowlic/actions/workflows/ci.yml)
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-173C5D)
![Swift 6](https://img.shields.io/badge/Swift-6-7DB4DE)
[![MIT license](https://img.shields.io/badge/license-MIT-3F7DB5)](LICENSE)

</div>

## Why

You start a long agent run, close your laptop, and it goes to sleep mid-task. Sowlic fixes that, then lets your Mac sleep once the work is done.

## The cat tells you what's happening

<img src="assets/modes.png" alt="Asleep means off, one eye open means waiting for agents, both eyes open means awake">

| Mode | What it does |
|---|---|
| **Off** | Your Mac sleeps as usual. Sowlic does nothing in the background. |
| **Keep Awake** | Your Mac stays on until you change it. |
| **While Agents Run** | Your Mac stays on while Claude Code, Codex or T3 Code is working, and can sleep about 2 minutes after they finish. |

Click the cat to switch modes or see how many agents are working. Hover over that line to see which ones.

## Your screen still turns off

That's normal. Sowlic keeps your Mac running, not your screen, so your agents, downloads and music carry on in the dark.

- **When you close the lid**, the built-in screen turns off. An external monitor stays on.
- **When you step away**, the screen turns off on your usual schedule. To change that, go to **System Settings → Lock Screen**.
- **When you come back**, you may need to unlock your Mac. Everything will still be running.

## Install

1. [Download the latest DMG](https://github.com/GreenKeewi/sowlic/releases/latest) and drag the cat into **Applications**.
2. Open Sowlic. macOS will block it the first time, because the app isn't notarized by Apple yet.
3. Go to **System Settings → Privacy & Security**, scroll down, and click **Open Anyway**.

The cat appears in your menu bar and opens at login from then on. You can turn that off in its menu.

<details>
<summary><b>Build it yourself instead</b></summary>

<br>

You need macOS 14 or later and Apple's command line tools (`xcode-select --install`). Full Xcode isn't required.

```sh
git clone https://github.com/GreenKeewi/sowlic.git
cd sowlic
scripts/install.sh
```

</details>

## Built to be safe

- **Battery:** on battery power, it lets your Mac sleep at 10%.
- **Heat:** it lets go if your Mac gets critically hot. Still, don't put a working Mac in a bag.
- **Crashes:** if Sowlic ever dies, a tiny watchdog restores normal sleep.
- **Lid closed:** it turns the display off right away. That also locks your Mac if you require a password immediately.

## Light on your Mac

It's native Swift with no dependencies. macOS tells Sowlic when the lid, battery, temperature or displays change, so it only checks on a timer in **While Agents Run**: every 5 seconds while waiting, and every 20 while agents work.

## Privacy

No analytics and no accounts. Sowlic reads your agents' local status and never sends it anywhere. Its only network request asks GitHub, at most once a day, whether there's a new version. If there is, one line appears in the menu. Nothing downloads by itself.

## How it works

<details>
<summary><b>Staying awake with the lid closed</b></summary>

<br>

Normal macOS sleep prevention stops working when you close the lid. The way around that is `pmset disablesleep`, which needs admin rights. The first time you pick an awake mode, Sowlic asks for your password once and adds `/etc/sudoers.d/sowlic`. That rule lets your account run exactly two commands without a password:

```
/usr/bin/pmset -a disablesleep 0
/usr/bin/pmset -a disablesleep 1
```

You can say no, and Sowlic will still keep your Mac awake while the lid is open. While it's holding your Mac awake with this setting, Apple menu → Sleep won't work either.

</details>

<details>
<summary><b>Knowing when agents are working</b></summary>

<br>

An open agent isn't always a busy one, so Sowlic looks for actual work:

| Agent | Counts as working when |
|---|---|
| Claude Code | its session file in `~/.claude/sessions` says `busy` and its process is alive |
| Codex | a log held open by a running Codex shows a task that hasn't ended |
| T3 Code | its own "keep awake while agents work" setting is active |

These are internal details of each tool, so an update could change them. If the count looks wrong, run this and [open an issue](https://github.com/GreenKeewi/sowlic/issues):

```sh
/Applications/Sowlic.app/Contents/MacOS/Sowlic --status
```

Want another agent supported? Each one is a small class in [`Agents.swift`](Sources/SowlicCore/Agents.swift).

</details>

## Uninstall

Turn off **Launch at Login** in the menu, then run this from a copy of the repo:

```sh
scripts/uninstall.sh
```

It removes the app, its settings and the admin rule, and restores normal lid sleep.

## Develop

```sh
scripts/test.sh    # run the tests
scripts/art.sh     # redraw the icon and images from art/
scripts/dmg.sh     # build the installer
```

To release a version, update `VERSION`, commit, then push a matching tag such as `v1.0.1`. GitHub builds the installer and publishes it, and everyone's cat mentions it within a day or so.

## License

[MIT](LICENSE)
