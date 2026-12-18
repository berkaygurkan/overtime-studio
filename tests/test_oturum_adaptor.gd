extends SceneTree
## Ortak sağlayıcı sözleşmesi testleri.

const A := preload("res://scripts/oturum_adaptor.gd")

var hata := 0
var eski_tz := 0.0


func _init() -> void:
	eski_tz = A.tz_sn
	A.tz_sn = 0.0
	_model_testleri()
	_puantaj_kayit_testleri()
	A.tz_sn = eski_tz
	print("SONUC: ", "TAMAM" if hata == 0 else "%d HATA" % hata)
	quit(1 if hata else 0)


func esit(ad: String, a, b) -> void:
	if a != b:
		hata += 1
		print("  X ", ad, ": ", a, " != ", b)
	else:
		print("  ok ", ad)


func _model_testleri() -> void:
	print("== normalize model")
	var m := A.yeni_mudur("abc", "codex", "/tmp/proje", "Test", 100.0)
	esit("global id", m["id"], "codex:abc")
	esit("native id", m["native_id"], "abc")
	esit("provider", m["provider"], "codex")
	esit("kalıcı eşleme anahtarı", m["esleme_anahtari"], "codex:abc")
	esit("varsayılan hedef kapalı", m["hedef"]["acilabilir"], false)
	var h := A.cli_hedef("codex", "abc", "/tmp/proje", "", ["resume", "abc"])
	esit("komut yoksa açılamaz", h["acilabilir"], false)
	esit("args korunur", h["args"], ["resume", "abc"])
	esit("otomatik yapıştırma yok", h["otomatik_yapistir"], false)


func _puantaj_kayit_testleri() -> void:
	print("== Puantaj kaydı")
	var r := A.kayit_yeni("m", "/tmp/proje", 600.0)
	var t := float(Time.get_unix_time_from_datetime_string("2026-11-27T12:00:00"))
	A.kayit_mesaj(r, t, "user", "ilk istek")
	A.kayit_mesaj(r, t + 60.0, "assistant", "araç", false, "shell", true)
	A.kayit_mesaj(r, t + 120.0, "user", "sonuç", false, "", false, true)
	A.kayit_mesaj(r, t + 180.0, "assistant", "bitti", true)
	esit("ilk istek", r["ilk_istek"], "ilk istek")
	esit("insan mesajı", r["mesaj"], [t])
	esit("tek tur aralığı", r["tur"], [[t, t + 180.0]])
	esit("açık tur yok", r["acik"], -1.0)
	esit("araç sayısı", r["sayac"]["2026-11-27"]["arac"], 1)
	esit("tur sayısı", r["sayac"]["2026-11-27"]["tur"], 1)
	esit("son zaman", r["ts_son"], t + 180.0)
	var imza := A.kayit_imza(r)
	esit("imza kararlı", A.kayit_imza(r), imza)

	var w := A.kayit_yeni("i", "/tmp/proje", 600.0)
	A.kayit_mesaj(w, t, "assistant", "çalış", false, "shell", true)
	A.kayit_bitir(w, t + 30.0)
	esit("işçi bitti", w["bitti"], true)
	esit("işçi aralığı", w["tur"], [[t, t + 30.0]])
