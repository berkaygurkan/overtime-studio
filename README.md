<div align="center">

<img src="brand/simge_128.png" width="96" alt="Overtime icon">

# Overtime

**A tiny 8-bit office building for your coding-agent sessions.**

Every project is a floor. Every session is a manager at their desk. Every subagent is a worker typing away.
When an agent needs you, the floor glows amber and a small card slides in. Click it and you're back in that session.

[Download for Windows](../../releases/latest) · [Run from source](#run-from-source-windows--macos) · [Developer guide](docs/DEVELOPER.md) · [Türkçe](#türkçe)

<img src="docs/images/plaza.png" width="300" alt="The Overtime plaza: one floor per project">&nbsp;&nbsp;<img src="docs/images/office.png" width="300" alt="Inside an office: managers and workers">

</div>

---

## Why

Running several coding-agent sessions at once is great, until you realize one of them has been waiting for your answer for 40 minutes.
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
| **Details** | Click a manager: plan progress, the agent's last message, workers and their tasks, **Reply** and **Open session** buttons. |
| **Three modes** | *Plaza* (the building), *Strip* (a slim two-line ticker at the top of the screen), *Notifications only* (just the cards and a soft sound). |
| **Providers** | Claude Code, Codex CLI and OpenCode sessions with subagents; Antigravity CLI conversation listing (basic monitoring). |
| **Game & movie aware** | Windows-only native full-screen detection; macOS relies on Spaces behavior. |
| **Timesheet** | Today / this week / this month: your active time vs. the team's (parallel) time, Employee of the Month, CSV export. |
| **Make it yours** | Right-click to rename floors, group sub-projects, move a session to another floor, pick colors, logos and desk models. |
| **English & Türkçe** | English by default; switch from the tray icon or right-click menu (*Language / Dil*). |

<div align="center">

<img src="docs/images/details.png" width="260" alt="Session details">&nbsp;<img src="docs/images/timesheet.png" width="260" alt="Timesheet">&nbsp;<img src="docs/images/plaza_night.png" width="260" alt="The plaza at night">

<img src="docs/images/strip.png" width="640" alt="Strip mode"><br>
<img src="docs/images/notification.png" width="320" alt="Notification card">

</div>

## Privacy and safety

- **Read-only.** Overtime reads local session data for Claude Code (`~/.claude/projects`), Codex (`~/.codex/sessions`), OpenCode (`~/.local/share/opencode/opencode.db`) and Antigravity CLI metadata/conversation databases. It never writes to provider data. The one exception is opt-in: the tray item *Hook bridge: permission-prompt card* (off by default, Windows) shows you the exact change and, only after you confirm, adds two observer hooks to `~/.claude/settings.json` so a permission prompt becomes a card within seconds. Turning it off removes them (byte-for-byte restore if you did not edit the file meanwhile).
- **No network, no tokens.** Nothing leaves your machine. It doesn't call any model API.
- **Never presses Enter for you.** *Reply* copies your text, opens the session and (on Windows, or macOS with Accessibility permission) pastes it. Sending is always your click.
- **Doesn't steal focus.** Windows are non-activating; background updates never bring Overtime to the front.
- Your settings live in one file: `%APPDATA%\Godot\app_userdata\Overtime\ofis_ayarlar.json` (macOS: `~/Library/Application Support/Godot/app_userdata/Overtime/`).

## Install

### Windows (ready-made)
1. Download `Overtime_vX_windows.zip` from [Releases](../../releases/latest) and unzip it anywhere. Keep the four `.exe` files together.
2. Run `Overtime.exe`. If SmartScreen says *"Windows protected your PC"*, choose **More info → Run anyway** (the executables aren't code-signed).
3. That's it. Floors appear automatically from the projects you use with Claude Code.

The three small helpers next to `Overtime.exe` are optional: `gorev_gizle.exe` hides the windows from the taskbar, `tam_ekran.exe` detects full-screen games and movies, and `yapistir.exe` pastes your reply into Claude.

### Run from source (Windows / macOS)
1. Install **[Godot 4.7.2](https://godotengine.org/download/archive/)** (standard edition, not .NET).
2. `git clone https://github.com/muratcanpayir/overtime-studio.git`
3. Open Godot → **Import** → select `project.godot` → **Run** (F5).
   Or from a terminal: `godot --path overtime-studio` (first time: `godot --headless --path overtime-studio --import`).
   On macOS you can also run `./baslat.command`, `./test-headless.sh` and `./build-macos.sh`.
4. To build your own executable: **Project → Export** → preset **"Windows Dagitim"** or **"macOS"** (install export templates via *Editor → Manage Export Templates* first).

> **macOS status:** source and universal `.app` exports were smoke-tested on macOS 26.5.2 / Apple M1 Pro with Godot 4.7.2.
> The three Windows helpers are disabled there. Builds are ad-hoc signed and not notarized; an unsigned `.app` may be blocked on first launch:
> right-click → **Open**, or run `xattr -dr com.apple.quarantine Overtime.app`. Test checklist: [TASARIM_MAC.md](TASARIM_MAC.md) (Turkish).

## Session providers

Providers are enabled by default and can be configured in `ayarlar.json` (or your user settings):

```json
"oturum_kaynaklari": {
  "claude": {"etkin": true},
  "codex": {"etkin": true, "kok": "", "komut": ""},
  "opencode": {"etkin": true, "db": "", "komut": ""},
  "antigravity": {"etkin": true, "metadata": "", "komut": ""}
}
```

- Claude Code reads `~/.claude/projects` and keeps the existing desktop deep-link integration.
- Codex reads current `rollout-*.jsonl` files under `~/.codex/sessions` (`CODEX_HOME` respected); compressed archives are not scanned. If the CLI is missing but the ChatGPT/Codex desktop app is installed, sessions open through `codex://threads/<id>`.
- OpenCode reads its V2 SQLite database read-only. The default path respects `XDG_DATA_HOME` and `OPENCODE_DB`; `OFIS_OPENCODE_DB` or `db` overrides it. If the Godot build lacks the built-in SQLite3 module, Overtime uses `sqlite3 -readonly` (available at `/usr/bin/sqlite3` on macOS).
- Antigravity reads `~/.gemini/antigravity-cli/cache/conversation_metadata.json`. Status is inferred and marked **basic monitoring**.
- New-provider live sessions and timesheet records cover the most recent 30 days; Claude keeps its existing windows.
- `OFIS_SAGLAYICILAR=claude,codex,opencode,antigravity` limits enabled providers for one run.
- CLI open actions use `codex resume`, `opencode --session` or `agy --conversation`; set `komut` if the executable is not auto-detected.

## Using it

| To… | Do this |
|---|---|
| Step into a project | Click its floor |
| See a session's plan, last message and workers | Click the manager |
| Answer an agent | *Reply* in details, or click the notification card |
| Rename a floor, change its color, logo or desk model | Right-click the floor → *Rename floor* / *Edit office* |
| Fix a session that landed on the wrong floor | Right-click the manager → *Move to floor* |
| Group a sub-project under its main project | Right-click the floor → *Move under* |
| Switch modes | Hover the building → *Strip* / *Alerts*, or use the tray icon |
| Come back from Strip / Notifications only | Tray icon, or push the mouse into the bottom-right screen corner |
| Learn what every badge means | Right-click → *How to read* |

<div align="center"><img src="docs/images/legend.png" width="300" alt="How to read the building"></div>

## FAQ

**Does it work with the Claude Code CLI, or only the desktop app?**
Both. Overtime reads Claude Code's local logs. Claude *Open session* and automatic paste need the desktop app; other providers use their CLI resume commands.

**Does it cost tokens or slow my agents down?**
No. It only reads files that already exist on disk. Typical usage: ~3 % of one CPU core in plaza mode, under 1 % in notifications-only mode.

**Why are the "team hours" higher than 24 h some days?**
Team time is a parallel total: three workers busy for one hour count as three hours.

**Why is the code in Turkish?**
Overtime started as a personal tool. Code and comments are Turkish, the UI is English by default.
The [developer guide](docs/DEVELOPER.md) explains the architecture in English.

## Project status

Overtime is a personal project shared as-is. Windows remains the main platform; macOS source/export smoke tests pass on Apple Silicon, but native helper features are still Windows-only.
This repository is read-only for the public. Feel free to fork it for your own use.
There is **no license** yet, which means all rights are reserved: you can read the code and run it for yourself, but please ask before redistributing.
The font is Nunito (SIL Open Font License, `fonts/Nunito_OFL.txt`). Engine/font notices are in `THIRD_PARTY_NOTICES.txt`.

---

## Türkçe

**Overtime**, Claude Code, Codex, OpenCode ve Antigravity oturumlarını küçük bir 8-bit ofis binası olarak gösterir: her proje bir kat, her oturum bir müdür, her subagent bir işçi.
Claude seni beklerse kat kehribar yanar, köşede bir kart çıkar; karta tıklayınca o oturuma dönersin.
Fable ile çalışan oturum **Stüdyo Direktörü** olur: katında ★, lila köşe penceresi, mor halılı büyük masası ve kısa bir giriş anı.
Arayüz varsayılan olarak İngilizce, tepsi simgesinden ya da sağ tık menüsünden **Language / Dil → Türkçe** seçilebilir.
Kurulum: [Releases](../../releases/latest) sayfasından zip'i indir, çıkar, `Overtime.exe`'yi aç. Salt okunurdur, internete bağlanmaz, token harcamaz.
Geliştirici notları: [docs/DEVELOPER.md](docs/DEVELOPER.md) (İngilizce) · [docs/GELISTIRICI.md](docs/GELISTIRICI.md) (Türkçe).
