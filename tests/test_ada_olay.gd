extends SceneTree
## Dinamik ada uyarı biçimleme ve kuyruk akışı testi (headless).

const UygulamaScript = preload("res://scripts/uygulama.gd")

var hata := 0

func dogru(ad: String, kosul: bool) -> void:
	if not kosul:
		hata += 1
		print("  X ", ad)
	else:
		print("  ok ", ad)

func esit(ad: String, a, b) -> void:
	if a != b:
		hata += 1
		print("  X ", ad, ": ", a, " != ", b)
	else:
		print("  ok ", ad)

func _init() -> void:
	Dil.ayarla("tr")
	# 1. Biçimleme: tüm olay türleri
	var b := UygulamaScript.ada_uyari_bicimle({
		"tur": "bitti", "kat": "BuildingAcoustics", "ad": "Vera", "mid": "m1",
		"recap": "Tüm hesaplamalar tamamlandı. Ek notlar burada.", "guncel_is": "Hesap",
	})
	esit("bitti başlık (TR)", b["baslik"], "BuildingAcoustics · Vera tamamlandı")
	esit("bitti alt (ilk cümle)", b["alt"], "Tüm hesaplamalar tamamlandı")
	esit("bitti buton (mid var)", b["ac_metin"], "Aç")

	var w := UygulamaScript.ada_uyari_bicimle({
		"tur": "bekliyor", "kat": "Tez", "ad": "Geronimo", "mid": "m2",
		"soru": "Hangi renk temasını uygulayalım?",
	})
	esit("bekliyor başlık (TR)", w["baslik"], "Tez · Geronimo bekliyor")
	esit("bekliyor alt", w["alt"], "Hangi renk temasını uygulayalım?")

	var ib := UygulamaScript.ada_uyari_bicimle({
		"tur": "isci_bitti", "kat": "Overtime", "ad": "Pip", "mid": "m3",
		"sure": 95.0,
	})
	esit("isci_bitti başlık", ib["baslik"], "Pip işini bitirdi")
	dogru("isci_bitti kat içerir", String(ib["alt"]).begins_with("Overtime · "))

	var tk := UygulamaScript.ada_uyari_bicimle({
		"tur": "takildi", "kat": "Overtime", "ad": "Felix", "mid": "m4",
		"sure": 720.0,
	})
	esit("takildi başlık", tk["baslik"], "Felix takıldı")
	dogru("takildi yanıt yok", "yanıt yok" in String(tk["alt"]))

	var gs := UygulamaScript.ada_uyari_bicimle({
		"tur": "gun_sonu", "metin": "Günün özeti: sen ≈1,8 sa, ekip ≈13,9 sa · 44 görev",
	})
	esit("gun_sonu başlık", gs["baslik"], "Günün özeti")
	esit("gun_sonu buton", gs["ac_metin"], "Plazayı aç")
	dogru("gun_sonu önek kırpıldı", not String(gs["alt"]).begins_with("Günün özeti:"))

	var rk := UygulamaScript.ada_uyari_bicimle({"tur": "rekor", "metin": "Yeni zirve: 6 iş"})
	esit("rekor başlık", rk["baslik"], "Yeni rekor!")
	esit("rekor alt", rk["alt"], "Yeni zirve: 6 iş")

	# 2. İngilizce yerelleştirme
	Dil.ayarla("en")
	var b_en := UygulamaScript.ada_uyari_bicimle({"tur": "bitti", "kat": "Studio", "ad": "Vera", "mid": "m1", "recap": "Done."})
	esit("bitti başlık (EN)", b_en["baslik"], "Studio · Vera finished")
	esit("bitti buton (EN)", b_en["ac_metin"], "Open")
	Dil.ayarla("tr")

	# 3. Kuyruk akışı (headless sahne)
	PlatformYol.sahte_os = "macOS"
	var sahne := load("res://scenes/uygulama.tscn") as PackedScene
	var app := sahne.instantiate()
	app.test = true
	root.add_child(app)
	await create_timer(0.1).timeout

	# Plaza modundayken _ada_olay kuyruğa almaz
	app.mod_uygula("plaza", true)
	app._ada_olay({"tur": "bitti", "kat": "A", "ad": "Vera", "mid": "m1", "recap": "Hazır."})
	dogru("plazada uyarı kuyruğa girmez", not app._ada_uyari_aktif and app._ada_kuyruk.is_empty())

	# Windows'ta dinamik ada bildirim modunda da devre dışıdır
	PlatformYol.sahte_os = "Windows"
	app.mod_uygula("bildirim", false, true)
	app._ada_olay({"tur": "bitti", "kat": "A", "ad": "Vera", "mid": "m1", "recap": "Windows."})
	dogru("Windows'ta _ada_olay erken döner", not app._ada_uyari_aktif and app._ada_kuyruk.is_empty())

	PlatformYol.sahte_os = "macOS"
	# Bildirim modunda ilk olay hemen aktif olur, sonraki kuyruğa girer
	app.mod_uygula("bildirim", false, true)
	app._ada_olay({"tur": "bitti", "kat": "A", "ad": "Vera", "mid": "m1", "recap": "Birinci."})
	dogru("bildirimde ilk uyarı aktif", app._ada_uyari_aktif and app._ada_uyari_mid == "m1")

	# Aynı anahtarlı mükerrer olay engellenir
	app._ada_olay({"tur": "bitti", "kat": "A", "ad": "Vera", "mid": "m1", "recap": "Tekrar."})
	esit("mükerrer olay atlanır", app._ada_kuyruk.size(), 0)

	# Ayarda kapalı tür (isci_bitti varsayılan false) kuyruğa girmez
	app._ada_olay({"tur": "isci_bitti", "kat": "A", "ad": "Pip", "mid": "m1", "sure": 30.0})
	esit("kapalı bildirim türü atlanır", app._ada_kuyruk.size(), 0)

	# Farklı olaylar sıraya girer ve kapasite 6'da sınırlanır
	for i in 8:
		app._ada_olay({"tur": "bekliyor", "kat": "K%d" % i, "ad": "M%d" % i, "mid": "mx%d" % i, "soru": "Soru %d" % i})
	esit("kuyruk tavanı 6", app._ada_kuyruk.size(), 6)

	# Sıradaki uyarı ilerler
	app._ada_sonraki_uyari()
	dogru("sıradaki uyarı açıldı", app._ada_uyari_aktif and app._ada_uyari_mid == "mx2")
	esit("kuyruk azaldı", app._ada_kuyruk.size(), 5)

	# Plaza'ya dönünce kuyruk temizlenir
	app.mod_uygula("plaza")
	dogru("plazaya dönünce kuyruk ve aktif durum temiz", not app._ada_uyari_aktif and app._ada_kuyruk.is_empty() and app._ada_uyari_mid == "")

	PlatformYol.sahte_os = ""
	app.queue_free()
	if hata == 0:
		print("SONUC: TAMAM")
		quit(0)
	else:
		print("HATA: ", hata)
		quit(1)
