<div align="center">

<img src="brand/simge_128.png" width="96" alt="Overtime icon">

# Overtime

**A tiny 8-bit office building for your Claude Code sessions.**

Every project is a floor. Every Claude session is a manager at their desk. Every subagent is a worker typing away.
When Claude needs you, the floor glows amber and a small card slides in. Click it and you're back in that session.

[Download for Windows](../../releases/latest) · [Run from source](#run-from-source-windows--macos) · [Developer guide](docs/DEVELOPER.md) · [Türkçe](#türkçe)

<img src="docs/images/plaza.png" width="300" alt="The Overtime plaza: one floor per project">&nbsp;&nbsp;<img src="docs/images/office.png" width="300" alt="Inside an office: managers and workers">

</div>

---

## Why

Running several Claude Code sessions at once is great, until you realize one of them has been waiting for your answer for 40 minutes.
Overtime sits quietly in the corner of your desktop and answers three questions at a glance:

- **Who is waiting for me, and for how long?** Amber floors, an hourglass with the waiting time, a strip and a notification card.
- **What is everyone working on?** Lit windows, the current plan step, worker roles (Senior Engineer, QA Tester, Visual Artist…).
- **Is a session about to run out of context?** A small ring fills up and suggests a fresh session before it's too late.

## Features

| | |
|---|---|
| **Plaza** | An always-on-top isometric building. Closed façade by default, or a cut-away view to see every desk. Day and night, quiet to hectic. |
| **Office** | Click a floor to step inside: managers, workers, speech bubbles with the tool they're using, a project-themed desk model. |
| **Studio Director** | A session running on Claude Fable gets a corner office: a star on its floor, a lilac corner window, a big desk on a purple carpet, and a short entrance when it clocks in. <br><img src="docs/images/director.png" width="260" alt="The Studio Director at their desk"> |
| **Details** | Click a manager: plan progress, Claude's last message, workers and their tasks, **Reply to Claude** and **Open session** buttons. |
| **Three modes** | *Plaza* (the building), *Strip* (a slim two-line ticker at the top of the screen), *Notifications only* (just the cards and a soft sound). |
| **Game & movie aware** | When a full-screen game or video is in front, Overtime switches itself to notifications only and never steals focus. |
| **Timesheet** | Today / this week / this month: your active time vs. the team's (parallel) time, Employee of the Month, CSV export. |
| **Make it yours** | Right-click to rename floors, group sub-projects, move a session to another floor, pick colors, logos and desk models. |
| **English & Türkçe** | English by default; switch from the tray icon or right-click menu (*Language / Dil*). |

<div align="center">

<img src="docs/images/details.png" width="260" alt="Session details">&nbsp;<img src="docs/images/timesheet.png" width="260" alt="Timesheet">&nbsp;<img src="docs/images/plaza_night.png" width="260" alt="The plaza at night">

<img src="docs/images/strip.png" width="640" alt="Strip mode"><br>
<img src="docs/images/notification.png" width="320" alt="Notification card">

</div>

## Privacy and safety

- **Read-only.** Overtime only reads Claude Code's local session logs in `~/.claude/projects/` and the Claude desktop app's session index (for *Open session*). It never writes to them. The one exception is opt-in: the tray item *Hook bridge: permission-prompt card* (off by default, Windows) shows you the exact change and, only after you confirm, adds two observer hooks to `~/.claude/settings.json` so a permission prompt becomes a card within seconds. Turning it off removes them (byte-for-byte restore if you did not edit the file meanwhile).
- **No network, no tokens.** Nothing leaves your machine. It doesn't call any API.
- **Never presses Enter for you.** *Reply to Claude* copies your text, opens the session and pastes it (Windows via `yapistir.exe`; macOS via `yapistir` when Accessibility permission is granted). Sending is always your click.
- **Doesn't steal focus.** Windows are non-activating; background updates never bring Overtime to the front.
- Your settings live in one file: `%APPDATA%\Godot\app_userdata\Overtime\ofis_ayarlar.json` (macOS: `~/Library/Application Support/Godot/app_userdata/Overtime/`).

## Install

### Windows (ready-made)
1. Download `Overtime_vX_windows.zip` from [Releases](../../releases/latest) and unzip it anywhere. Keep the four `.exe` files together.
2. Run `Overtime.exe`. If SmartScreen says *"Windows protected your PC"*, choose **More info → Run anyway** (the executables aren't code-signed).
3. That's it. Floors appear automatically from the projects you use with Claude Code.

The three small helpers next to `Overtime.exe` are optional: `gorev_gizle.exe` hides the windows from the taskbar, `tam_ekran.exe` detects full-screen games and movies, and `yapistir.exe` pastes your reply into Claude.

### macOS helpers (source in repo)
The macOS window extension is loaded on demand in windowed macOS runs only. Its manifest uses a non-autoscanned filename so Windows/Linux imports and launches do not try to load the macOS library.

macOS ships equivalent native helpers compiled from Objective-C source via `tools/mac_derle.sh` (universal `arm64 + x86_64`, automatically built by `baslat.command`, `test-headless.sh` and `build-macos.sh`): `addons/mac_pencere` (GDExtension for Dock/Cmd+Tab toggle, window transparency cleanup, desktop widget level, Accessibility check and notch Dynamic Island alerts), `tam_ekran` (read-only fullscreen detection) and `yapistir` (Cmd+V paste without Enter, only when Accessibility permission is granted).

### Run from source (Windows / macOS)
1. Install **[Godot 4.7.2](https://godotengine.org/download/archive/)** (standard edition, not .NET).
2. `git clone https://github.com/muratcanpayir/overtime-studio.git`
3. **macOS shortcut:** run `./baslat.command` (compiles native helpers, imports on first run, and launches Overtime), `./test-headless.sh` for headless tests, or `./build-macos.sh` for a universal release `.app` / `.zip`.
   Or from a terminal: `godot --path overtime-studio` (first time: `godot --headless --path overtime-studio --import`).
4. To build your own executable: **Project → Export** → preset **"Windows Dagitim"** or **"macOS"** (install export templates via *Editor → Manage Export Templates* first).

> **macOS status:** source runs, headless tests and universal `.app` export work on Apple Silicon (verified with Godot 4.7.2). An unsigned/ad-hoc `.app` may be blocked on first launch: right-click → **Open** (or System Settings → Privacy & Security → **Open Anyway**),
> or run `xattr -dr com.apple.quarantine Overtime.app`. Details & notes: [TASARIM_MAC.md](TASARIM_MAC.md) (Turkish).

## Using it

| To… | Do this |
|---|---|
| Step into a project | Click its floor |
| See a session's plan, last message and workers | Click the manager |
| Answer Claude | *Reply to Claude* in details, or click the notification card |
| Rename a floor, change its color, logo or desk model | Right-click the floor → *Rename floor* / *Edit office* |
| Fix a session that landed on the wrong floor | Right-click the manager → *Move to floor* |
| Group a sub-project under its main project | Right-click the floor → *Move under* |
| Switch modes | Hover the building → *Strip* / *Alerts*, or use the tray icon |
| Come back from Strip / Notifications only | Tray icon, or push the mouse into the bottom-right screen corner |
| Learn what every badge means | Right-click → *How to read* |

<div align="center"><img src="docs/images/legend.png" width="300" alt="How to read the building"></div>

## FAQ

**Does it work with the Claude Code CLI, or only the desktop app?**
Both. Overtime reads the session logs that Claude Code writes locally. *Open session* and *Reply to Claude* need the Claude desktop app.

**Does it cost tokens or slow Claude down?**
No. It only reads files that already exist on disk. Typical usage: ~3 % of one CPU core in plaza mode, under 1 % in notifications-only mode.

**Why are the "team hours" higher than 24 h some days?**
Team time is a parallel total: three workers busy for one hour count as three hours.

**Why is the code in Turkish?**
Overtime started as a personal tool. Code and comments are Turkish, the UI is English by default.
The [developer guide](docs/DEVELOPER.md) explains the architecture in English.

## Project status

Overtime is a personal project shared as-is. Windows is the main platform; macOS native support (GDExtension window/Dock/notch controls and native helpers) builds and runs from source and exports cleanly on Apple Silicon.
This repository is read-only for the public. Feel free to fork it for your own use.
There is **no license** yet, which means all rights are reserved: you can read the code and run it for yourself, but please ask before redistributing.
The font is Nunito (SIL Open Font License, `fonts/Nunito_OFL.txt`). Third-party runtime and font notices are listed in `THIRD_PARTY_NOTICES.txt`.

---

## Türkçe

**Overtime**, Claude Code oturumlarını küçük bir 8-bit ofis binası olarak gösterir: her proje bir kat, her oturum bir müdür, her subagent bir işçi.
Claude seni beklerse kat kehribar yanar, köşede bir kart çıkar; karta tıklayınca o oturuma dönersin.
Fable ile çalışan oturum **Stüdyo Direktörü** olur: katında ★, lila köşe penceresi, mor halılı büyük masası ve kısa bir giriş anı.
Arayüz varsayılan olarak İngilizce, tepsi simgesinden ya da sağ tık menüsünden **Language / Dil → Türkçe** seçilebilir.
Kurulum: [Releases](../../releases/latest) sayfasından zip'i indir, çıkar, `Overtime.exe`'yi aç. Salt okunurdur, internete bağlanmaz, token harcamaz.
Geliştirici notları: [docs/DEVELOPER.md](docs/DEVELOPER.md) (İngilizce) · [docs/GELISTIRICI.md](docs/GELISTIRICI.md) (Türkçe).
