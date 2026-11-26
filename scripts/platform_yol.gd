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


## Kısayol adı: macOS'ta Cmd, diğerlerinde Ctrl (⌘ glifi Nunito'da yok).
static func kisayol(tus: String) -> String:
	return ("Cmd+" + tus) if mac() else ("Ctrl+" + tus)
