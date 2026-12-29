# 🍡 Nook: a desktop companion for your Mac

**🌐 Website: https://gurwaanshgrover.github.io/mochi/**

**Nook** puts a set of new widgets on your desktop, plus **Mochi**, a small mochi‑blob character who stays on your screen and keeps track of your tasks.

## Mochi
- Floats above your windows on every Space. Drag Mochi anywhere and the spot is remembered.
- **Click** Mochi to open the Nook dashboard. **Right‑click** for a quick menu.
- Mochi's eyes follow your cursor. Mochi blinks, bobs and changes mood (and color):
  happy 🍑 · focused 🌿 · sleepy 💜 · worried 🟡 · excited 💗 · thirsty 💧
- Speech bubbles tell you when tasks are due, when to rest your eyes, drink water or stretch, and when your day is nearly over.
- Optional: Mochi can read the bubbles out loud (Settings card).

## Widgets
| Widget | What it does |
|---|---|
| **Tasks** | Type tasks in plain English: `Call Sam in 30m`, `Standup at 10:30`, `Gym at 6pm`. Mochi reminds you when each one is due. |
| **Day Battery** | Shows your workday as a battery that runs down, with how many 50‑minute focus blocks are left. Also shows how far through the week and year you are. |
| **Body Check** | *Unbroken*: how long you've been at the keyboard without a 5‑minute break. Plus a 20‑20‑20 eye‑break countdown and a water tracker. |
| **Downloads Pile** | Counts what's in ~/Downloads and how much has gone untouched for 30+ days. |

The menu bar 🍡 has Open, Quick Add Task (⌘N), "What's next?", Hide/Show Mochi and Quit.

## Build & run
```bash
./build.sh
open build/Nook.app
```
You only need the Xcode Command Line Tools. Tasks are saved in `~/Library/Application Support/Nook/tasks.json`.

To have Mochi start with your Mac: copy `build/Nook.app` to /Applications, then add it under System Settings → General → Login Items.
