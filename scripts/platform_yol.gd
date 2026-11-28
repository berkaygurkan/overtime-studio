class_name PlatformYol
extends RefCounted
## Platforma göre yollar ve küçük farklar (Windows / macOS / Linux). Ayrıntı: TASARIM_MAC.md.
## Windows davranışı DEĞİŞMEZ: her fonksiyon Windows'ta eski değeri döndürür.

static var sahte_os := ""   ## test kancası: "macOS" / "Windows" (boşsa gerçek OS)


static func os_adi() -> String:
	return sahte_os if sahte_os != "" else OS.get_name()


static func mac() -> bool:
	return os_adi() == "macOS"


static func windows() -> bool:
	return os_adi() == "Windows"


## Kullanıcı ev klasörü: Windows %USERPROFILE%, macOS/Linux $HOME.
static func ev() -> String:
	var e := OS.get_environment("USERPROFILE") if windows() else ""
	if e == "":
		e = OS.get_environment("HOME")
	return e.replace("\\", "/").trim_suffix("/")


## Geçici klasör: %TEMP% (Windows), $TMPDIR (macOS), yoksa /tmp.
static func gecici() -> String:
	for ad in ["TEMP", "TMPDIR", "TMP"]:
		var t := OS.get_environment(ad)
		if t != "":
			return t.replace("\\", "/").trim_suffix("/")
	return "/tmp"


## Claude masaüstü uygulamasının veri kökü (claude-code-sessions/ burada ya da bir alt klasörde).
## Windows: %LOCALAPPDATA%/Claude-Data (içinde claude_<profil>/claude-code-sessions).
## macOS:   ~/Library/Application Support/Claude (doğrudan claude-code-sessions).
static func claude_data_kok() -> String:
	if mac():
		var h := ev()
		return (h + "/Library/Application Support/Claude") if h != "" else ""
	var la := OS.get_environment("LOCALAPPDATA")
	return (la.replace("\\", "/") + "/Claude-Data") if la != "" else ""


## Diğer kodlama sağlayıcılarının doğrulanmış yerel depoları.
static func codex_kok() -> String:
	var e := OS.get_environment("OFIS_CODEX_KOK")
	if e == "":
		var home := OS.get_environment("CODEX_HOME")
		e = (home if home != "" else ev() + "/.codex") + "/sessions"
	return e.replace("\\", "/").trim_suffix("/")


static func opencode_db() -> String:
	var xdg := OS.get_environment("XDG_DATA_HOME")
	var veri := ev() + "/.local/share/opencode"
	if xdg != "":
		veri = xdg.trim_suffix("/") + "/opencode"
	var e := OS.get_environment("OFIS_OPENCODE_DB")
	if e == "":
		e = OS.get_environment("OPENCODE_DB")
	if e == "":
		return veri + "/opencode.db"
	if e != ":memory:" and not e.begins_with("/") and not (e.length() >= 2 and e[1] == ":"):
		e = veri + "/" + e
	return e.replace("\\", "/")


static func antigravity_metadata() -> String:
	var e := OS.get_environment("OFIS_ANTIGRAVITY_METADATA")
	if e == "":
		e = ev() + "/.gemini/antigravity-cli/cache/conversation_metadata.json"
	return e.replace("\\", "/")


## Kısayol adı: macOS'ta Cmd, diğerlerinde Ctrl (⌘ glifi Nunito'da yok).
static func kisayol(tus: String) -> String:
	return ("Cmd+" + tus) if mac() else ("Ctrl+" + tus)
