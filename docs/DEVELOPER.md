# Overtime: developer guide (for humans and AI assistants)

This guide is for anyone (or their Claude) opening the project for the first time and wanting to read or change the code safely.
**Code, identifiers and comments are Turkish; the UI is English by default with Turkish as an option.** A short glossary is at the end.
Engine: **Godot 4.7.2** (GDScript, no .NET). Platforms: Windows (primary), macOS (builds, untested).

## 1. What it does and doesn't do
- Reads Claude Code sessions and shows one **floor** (`kat`) per company/project. A **manager** (`müdür`) on the floor is a main session.
  Its **workers** (`işçi`) are the session's subagents. Codex and OpenCode use the same model; Antigravity currently provides basic conversation listing.
- **Read-only.** It reads Claude (`~/.claude/projects/**`), Codex (`~/.codex/sessions/**/rollout-*.jsonl`), OpenCode's SQLite database and Antigravity CLI metadata. It never writes provider data.
  Provider-specific parsing lives in `scripts/*_adaptor.gd`; `scripts/coklu_okuyucu.gd` merges them into the existing contract. Contract: `VERI_SOZLESMESI.md`.
- **Unobtrusive.** It never steals focus, is always-on-top by default and uses little CPU. When a full-screen game or movie is detected it switches to notifications-only.
- The only file it writes is the user settings file `user://ofis_ayarlar.json`.
  - Windows: `%APPDATA%\Godot\app_userdata\Overtime\`
  - macOS: `~/Library/Application Support/Godot/app_userdata/Overtime/`
- It touches Claude only on a user click. It opens `claude://code/continue?session=local_…`.
  For a reply it copies the text to the clipboard and (Windows only) sends Ctrl+V when Claude is in front. **It never presses Enter.**

## 2. File map
| File | Role |
|---|---|
| `scenes/uygulama.tscn` + `scripts/uygulama.gd` | Main scene: window, modes (plaza / strip / notifications), menus, navigation (Plaza → Office → Details), settings, data loop |
| `scripts/coklu_okuyucu.gd` + `scripts/*_adaptor.gd` | **Multi-provider data source.** Normalizes Claude, Codex, OpenCode and Antigravity into the existing floor model. OpenCode uses read-only SQLite3 or `sqlite3 -readonly`. |
| `scripts/okuyucu.gd` | Claude parser plus shared floor/group/naming logic |
| `scripts/dil.gd` + `i18n/en/*.json` | UI language (see §4) |
| `scripts/ayar_kaynak.gd` | Settings layers: `res://ayarlar.json` (defaults) → `res://ayarlar_kisisel.json` (optional, git-ignored) → user file |
| `scripts/platform_yol.gd` | Windows/macOS path differences. Use it instead of reading env vars directly |
| `scripts/sahne_plaza.gd`, `plaza_parca.gd` | 3D plaza (island, floors, closed/cut-away views, floor plate badges) |
| `scripts/sahne_ofis.gd`, `modeller.gd`, `maketler.gd` | Office diorama: procedurally built low-poly people/furniture, desk models |
| `scripts/detay.gd` | Manager details card |
| `scripts/serit.gd` | Strip mode (two-line ticker) |
| `scripts/bildirim.gd`, `kart.gd`, `kart_dugme.gd` | Corner notification cards: native windows, non-activating, clickable when the session is known |
| `scripts/olaylar.gd` | Events from two consecutive scans (waiting / done / worker done / stuck) |
| `scripts/oyun_profili.gd` | Full-screen detection via the Windows helper `tam_ekran.exe` |
| `scripts/puantaj.gd`, `puantaj_pano.gd`, `kariyer_karti.gd`, `yogunluk.gd` | Timesheet, career card, office busyness. Puantaj consumes Claude files plus normalized provider records |
| `scripts/isimler.gd` | Persistent employee names and roles |
| `scripts/ofis_duzenle.gd` | *Edit office* panel |
| `scripts/yazi.gd` | 2D text layer (Nunito), status language (`Yazi.durum`), text cleanup |
| `scripts/tepsi.gd` | Tray icon and menu |
| `tools/gorev_gizle/`, `tools/yapistir/`, `tools/tam_ekran/` | Small C# Windows helpers (source `.cs`; build below). Guarded by `OS.get_name()=="Windows"` |
| `tests/`, `tools/ekran_goruntusu_*.gd` | Headless tests and hidden-desktop screenshot/click tests |
| `TASARIM_V*.md` | Per-version design notes (Turkish) |

## 3. Rules you must keep
1. **Read-only:** never write, delete or move provider session data under `~/.claude`, `~/.codex`, `~/.local/share/opencode` or `~/.gemini/antigravity-cli`. No hooks in provider settings, except the opt-in Claude hook bridge (`scripts/hook_kopru.gd`): written only after the user confirms the exact diff in a dialog, removed on disable (byte-for-byte restore when unchanged). Tests must set `OFIS_HOOK_SETTINGS` to a temp file; with `OFIS_TEST=1` and no override every write is refused.
2. **Focus safety.** When a flag changes on a *focusable* window (always-on-top, no_focus), Godot calls `SetWindowPos` without `SWP_NOACTIVATE`, which activates the window.
   - The plaza is therefore **non-focusable by default**. `odak_al()` runs on a user click, `odak_birak()` when the app loses focus.
   - Every automatic flag change must happen while the window is non-focusable.
   - If focus moved to one of our own small dialogs, the main window must not touch its flags (`_diyalog_acik()`). Otherwise it jumps above the dialog.
   - Bring-to-front (`_one_getir`) runs only on an explicit user choice, never from a data tick or an event.
3. **User clicks only** for session open/reply, clipboard and paste. In test mode (`OFIS_TEST=1`) no shell open, clipboard or helper is called; only counters change.
4. **Text is drawn on a 2D layer** (`Yazi`, Nunito). No Label3D. Readability: ≥ 11 px, contrast ≥ 4.5. No red alarms; "waiting" is amber.
5. **Lightweight:** draw only when the state signature changes, animate at ≤ 5 fps, free 3D scenes in strip/notification modes.
6. **No personal data in code.** Project→floor mappings go to `ayarlar_kisisel.json` or are set from the UI into the user file.

## 4. Languages (v10)
- Source strings are **Turkish** and double as keys: `Dil.t("Seni bekliyor")` → `"Waiting for you"` in English, unchanged in Turkish.
  Arrays: `Dil.ta([...])`. Format strings keep their placeholders: `Dil.t("%d kat daha") % n` → `"%d more floors"`.
- Translations live in `i18n/en/uygulama.json`, `serit_pano.json`, `veri_sahne.json` (one file per area; list them in `Dil.DOSYALAR`). Glossary: `i18n/SOZLUK.md`.
- Language resolution: env `OFIS_DIL=en|tr` → tests started with `--script` use `tr` → user setting `"dil"` → `en`.
  Existing settings files without `"dil"` keep Turkish; fresh installs start in English.
  Switching language from the tray or right-click menu calls `dil_ayarla()` and redraws immediately.
- **Never translate Claude's own text** (titles, questions, recaps, plan steps, task names). Technical terms stay English (commit, token, context, subagent…).
- New UI text: wrap it in `Dil.t()`, add the English line to the matching JSON, run `tools/dil_denetim.gd`.
  The tool reports missing keys and unwrapped Turkish literals. Mark intentional ones with `# dil: yok`.

## 5. Running
`$G` = the Godot 4.7.2 executable. Scripts read `OFIS_GODOT` if set.
- First run (imports font/sounds): `$G --headless --path . --import`
- Run: `$G --path .` (or F5 in the editor)
- Parse check: `$G --headless --path . --quit-after 60`. Expect no `SCRIPT ERROR`. Expect no "Unexpected NUL character" warnings either (v10.4: they came from `\u0000` escapes in tool output inside transcripts; the reader now neutralizes them).

| Env var | Effect |
|---|---|
| `OFIS_TEST=1` | Test mode: window off-screen, never focused, no external actions |
| `OFIS_ORNEK=1` / `OFIS_ORNEK=en` | Sample data instead of real logs (`tests/fixtures/ornek_model.json` / `ornek_model_en.json`) |
| `OFIS_DIL=en\|tr` | Force UI language |
| `OFIS_KISISEL=0` | Ignore `ayarlar_kisisel.json` (clean-machine behaviour) |
| `OFIS_KOK=<dir>` | Read Claude sessions from this folder instead of `~/.claude/projects` |
| `OFIS_SAGLAYICILAR=claude,codex,opencode,antigravity` | Enable only the listed providers for one run |
| `OFIS_CODEX_KOK`, `OFIS_OPENCODE_DB`, `OFIS_ANTIGRAVITY_METADATA` | Override provider data paths |
| `OFIS_MOD=plaza\|serit\|bildirim` | Start mode |
| `OFIS_YOGUNLUK=sakin\|normal\|yogun\|haldir`, `OFIS_GECE=1` | Visual preview (quiet/normal/busy/hectic, night) |
| `OFIS_TAM_EKRAN=0`, `OFIS_GOREV_GIZLE=0` | Disable the Windows helpers |

## 6. Tests
**Test safety (Windows):** windowed tests never open on the user's screen. They run on a separate hidden desktop: `tools/gizli_masaustu.ps1`,
wrapped by `tools/kilitli_calistir.ps1`, which allows one Godot test at a time. Only your own process tree is ever killed, never by name.
- Headless (any OS):
  - `$G --headless --path . --script res://tests/test_okuyucu.gd`. Checks that need personal mappings are reported as `ATLANDI` (skipped).
  - `res://tests/test_puantaj.gd`, `res://tests/test_yogunluk.gd`, `res://tools/test_olaylar.gd`
  - `res://tests/test_codex_adaptor.gd`, `res://tests/test_opencode_adaptor.gd`, `res://tests/test_antigravity_adaptor.gd`, `res://tests/test_coklu_okuyucu.gd`
  - `res://tools/test_oyun_profili.gd` with `OFIS_TEST=1 OFIS_ORNEK=1`
  - These headless tests expect Turkish strings (they run in `tr` automatically). English coverage comes from the windowed tests (`OFIS_DIL=en`) and the `dil en:` checks inside `test_okuyucu.gd`.
- Screenshot + click tests (Windows, hidden desktop):
  - Run one with `.\tools\kilitli_calistir.ps1 -Ornek 1 -Betik res://tools/ekran_menu_duzenle.gd -Zaman 240`.
  - Scripts are named by area: `tools/ekran_<area>_<topic>.gd` (plaza, ofis, detay, serit, pano, bildirim, menu); the full K2 matrix is `tools/k2_matris.ps1`.
  - Output goes to `shots/`. Each prints `SONUC: N kontrol, 0 basarisiz` (N checks, 0 failed). `-Ornek 2` uses the English sample data.
- Focus/mode switching: `.\tools\gecis_testi.ps1 -Mod plaza|serit|bildirim -Senaryo tek|spam` → `ihlal=0` (violations).
- README screenshots: `$env:OFIS_DIL="en"; .\tools\kilitli_calistir.ps1 -Ornek 2 -Betik res://tools/readme_goruntu.gd` → `docs/images/`.
- macOS has no windowed test harness; manual checklist in `TASARIM_MAC.md` §3. `./test-headless.sh` runs the portable suite; `./build-macos.sh` exports and verifies the universal app.

## 7. Building
Install export templates first (Editor → Manage Export Templates).
- **Windows** (distribution, no personal mappings): `$G --headless --path . --export-release "Windows Dagitim" build/Overtime/Overtime.exe`.
  Copy the three helpers next to it. Build each with `C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe /target:winexe /out:gorev_gizle.exe gorev_gizle.cs`, and the same for `yapistir` and `tam_ekran`.
- **macOS** (universal, ad-hoc signed, not notarized): `$G --headless --path . --export-release "macOS" build/Overtime_mac/Overtime.zip`.
- The "Windows Desktop" preset is the maintainer's personal build (it embeds `ayarlar_kisisel.json`). Use "Windows Dagitim" for sharing.
- Export presets include `THIRD_PARTY_NOTICES.txt` and `fonts/Nunito_OFL.txt`; `build-macos.sh` verifies them inside the PCK.

## 8. Data model (short)
`Okuyucu.tara()` returns `floors[]`.
- Each floor: `key`, `name`, `grup`, `klasor`, `managers[]`.
- Each manager: `id`, `status` (working / delegating / waiting / idle / stale / away), `title`, `guncel_is` (current task), `soru` (question), `recap`, `son_mesaj` (last message), `plan`, `local_id`, `bekleme_bas` (waiting since), `baglam {token, pencere, oran, seviye}` (context) and `workers[]`.
- Floor naming order: user's manual name → personal mapping → project identity (`project.godot` / `package.json` / `CLAUDE.md` title) → folder name.

## 9. Glossary (Turkish identifiers)
| Turkish | English |
|---|---|
| kat | floor |
| şirket | company |
| müdür | manager |
| işçi | worker |
| oturum | session |
| okuyucu | reader |
| sahne | scene |
| şerit | strip |
| bildirim | notification |
| kart | card |
| olay | event |
| bekleme | waiting |
| bağlam | context |
| puantaj | timesheet |
| yoğunluk | busyness |
| ayar | setting |
| dil | language |
| yazı | text |
| çiz | draw |
| tara | scan |
| geri | back |
| düzenle | edit |
| tepsi | tray |
| test kontrol / başarısız | check / failed |
| gizli masaüstü | hidden desktop |
| odak | focus |
| hep üstte | always on top |
