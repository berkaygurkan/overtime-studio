extends SceneTree
## v10.3: token defteri doğrulama tablosu (headless, GERÇEK veri, SALT OKU).
## Çalıştır: godot --headless --path . --script res://tools/token_tablo.gd [-- --tekrar 3] [-- --okuyucu]
## Puantaj'ı BOŞ, geçici bir veri dizinine (user://token_tablo_tmp/N) tarar — kullanıcının user://puantaj önbelleğine dokunmaz.
## Çıktı: JSON stdout'a ve %TEMP%\token_tablo.json'a (bağımsız tools/token_say.js ile karşılaştırma için):
##   {tum:{token,cr,istek}, bugun:{token,cr,istek}, son7:{tarih:{token,cr,istek}}, model:{ad:{token,cr}}, yonetici, isci, en_cok:[5 oturum],
##    sure:{puantaj_ilk_ms:[...], okuyucu_tara_ms:[...]}}
## Kişisel başlık yazılmaz (oturum id + şirket adı + sayılar).

const TMP := "user://token_tablo_tmp"
var okuyucu_tur := {}


func _sil(yol: String) -> void:
	var da := DirAccess.open(yol)
	if da == null:
		return
	for d in da.get_directories():
		_sil(yol + "/" + d)
	for f in da.get_files():
		da.remove(f)
	DirAccess.remove_absolute(yol)


func _init() -> void:
	var argv := OS.get_cmdline_user_args()
	var tekrar := 1
	var i := argv.find("--tekrar")
	if i >= 0 and i + 1 < argv.size():
		tekrar = maxi(1, int(argv[i + 1]))
	var okuyucu_olc := argv.has("--okuyucu")
	var sure_p: Array = []
	var sure_o: Array = []
	var p: Puantaj = null
	for n in tekrar:
		_sil(TMP + "/" + str(n))
		var pn := Puantaj.new("", TMP + "/" + str(n), TMP + "/yok_ayar.json")
		pn.tara_senkron()
		sure_p.append(pn.ilk_tarama_ms)
		if p == null:
			p = pn
		if okuyucu_olc:
			var ok := Okuyucu.new()
			var t0 := Time.get_ticks_msec()
			var d: Dictionary = ok.tara()
			sure_o.append(Time.get_ticks_msec() - t0)
			var tur := {}   # v10.3 E4: pencere içindeki işçilerin tur_say dağılımı
			for kat in d.get("floors", []):
				for m in kat["managers"]:
					for w in m.get("workers", []):
						var k := str(int(w.get("tur_say", 0)))
						tur[k] = int(tur.get(k, 0)) + 1
			okuyucu_tur = tur
	var cikti := {"sure": {"puantaj_ilk_ms": sure_p, "okuyucu_tara_ms": sure_o}, "isci_tur_say": okuyucu_tur}
	if p.has_method("token_aralik"):
		var bugun := p.bugun_anahtar()
		var gunler := p.gunler_listesi()
		var ilk := String(gunler[0]) if not gunler.is_empty() else bugun
		var tum: Dictionary = p.token_aralik(ilk, bugun)
		var bg: Dictionary = p.token_bugun()
		var son7 := {}
		for k in range(6, -1, -1):
			var t := p.tarih_ekle(bugun, -k)
			son7[t] = p.token_gun(t)["toplam"]
		var oturumlar: Array = []
		for mid in tum["oturum"]:
			var o: Dictionary = tum["oturum"][mid]
			oturumlar.append({"mid": mid, "token": o["token"], "isci_token": o["isci_token"], "model": o["model"]})
		oturumlar.sort_custom(func(a, b): return int(a["token"]) > int(b["token"]))
		cikti["tum"] = tum["toplam"]
		cikti["bugun"] = bg["toplam"]
		cikti["son7"] = son7
		cikti["model"] = tum["model"]
		cikti["yonetici"] = tum["yonetici"]
		cikti["isci"] = tum["isci"]
		cikti["sirket"] = tum["sirket"]
		cikti["en_cok"] = oturumlar.slice(0, 5)
		cikti["bugun_tarih"] = bugun
	var metin := JSON.stringify(cikti, "  ")
	print(metin)
	var f := FileAccess.open(PlatformYol.gecici().path_join("token_tablo.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(metin)
		f.close()
	for n in tekrar:
		_sil(TMP + "/" + str(n))
	quit(0)
