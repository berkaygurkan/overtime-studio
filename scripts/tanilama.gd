class_name Tanilama
## v10.4 E7 — tanılama metni (saf, panoya kopyalanır). KİŞİSEL VERİ YOK: yol, kullanıcı adı, kat/şirket adı, başlık, oturum kimliği
## ASLA girmez; yalnız sayılar, sürümler ve ayar ANAHTAR adları (+ öğe sayısı). Metin teknik terim olduğu için çevrilmez (hata raporuna eklenir).
## Kullanım: Tanilama.metin(veri, {"surum", "mod", "plaza_gorunum"}) -> String. Pano yazımı uygulama.gd tarafında (OFIS_TEST'te yok).

const UYGULAMA_SURUMU := "v10.5.1"


## veri: Okuyucu.tara() çıktısı (ya da örnek model). durum: uygulamanın kendi alanları (boş olabilir).
static func metin(veri: Dictionary, durum: Dictionary = {}) -> String:
	var s := PackedStringArray()
	s.append("Overtime diagnostics")
	s.append("app: %s" % String(durum.get("surum", UYGULAMA_SURUMU)))
	s.append("os: %s" % String(durum.get("os", OS.get_name())))
	s.append("lang: %s" % String(durum.get("dil", Dil.kod if Dil.kod != "" else Dil.varsayilan())))
	s.append("mode: %s" % String(durum.get("mod", "?")))
	s.append("plaza view: %s" % String(durum.get("plaza_gorunum", "?")))
	var kat := 0
	var mudur := 0
	var isci := 0
	for f in veri.get("floors", []):
		kat += 1
		for m in f.get("managers", []):
			mudur += 1
			isci += (m.get("workers", []) as Array).size()
	s.append("floors: %d  managers: %d  workers: %d" % [kat, mudur, isci])
	var sg: Dictionary = veri.get("saglik", {}) if veri.get("saglik", {}) is Dictionary else {}
	if sg.is_empty():
		s.append("health: -")
	else:
		s.append("health: lines=%d bad=%d unknown=%d cc=%s canary=%s warn=%s reason=%s" % [
			int(sg.get("satir", 0)), int(sg.get("bozuk", 0)), int(sg.get("bilinmeyen", 0)), _temiz(String(sg.get("cc_surum", ""))),
			str(bool(sg.get("kanarya", false))), str(bool(sg.get("uyari", false))), _temiz(String(sg.get("sebep", "")))])
		var bt: Dictionary = sg.get("bilinmeyen_turler", {}) if sg.get("bilinmeyen_turler", {}) is Dictionary else {}
		var anah: Array = bt.keys()
		anah.sort()
		var p := PackedStringArray()
		for k in anah:
			p.append("%s=%d" % [_temiz(String(k)), int(bt[k])])
		s.append("unknown types: %s" % (", ".join(p) if not p.is_empty() else "-"))
	s.append("reader match version: %d" % Okuyucu.ESLEME_SURUM)
	s.append("puantaj version: %d" % Puantaj.SURUM)
	var katmanlar := PackedStringArray()
	var adlar := ["general", "personal", "user"]
	var yollar := ["res://ayarlar.json", "res://ayarlar_kisisel.json", AyarKaynak.kullanici_yolu]
	for i in 3:
		if i == 1 and OS.get_environment("OFIS_KISISEL") == "0":
			katmanlar.append("%s: -" % adlar[i])
			continue
		var d = null
		if FileAccess.file_exists(yollar[i]):
			d = JSON.parse_string(FileAccess.get_file_as_string(yollar[i]))
		if not d is Dictionary:
			katmanlar.append("%s: -" % adlar[i])
			continue
		var ks: Array = (d as Dictionary).keys()
		ks.sort()
		var q := PackedStringArray()
		for k in ks:
			var v = d[k]
			var n := (v as Array).size() if v is Array else ((v as Dictionary).size() if v is Dictionary else 1)
			q.append("%s(%d)" % [_temiz(String(k)), n])
		katmanlar.append("%s: %s" % [adlar[i], ", ".join(q) if not q.is_empty() else "-"])
	s.append("settings layers (keys only):")
	for l in katmanlar:
		s.append("  " + l)
	s.append("hook bridge: %s" % _kopru_durumu())
	return "\n".join(s) + "\n"


## Hook köprüsü (başka işçi yazıyor): sınıf yoksa "?" — derleme bağımlılığı oluşturmamak için betik yüklenir.
static func _kopru_durumu() -> String:
	if not ResourceLoader.exists("res://scripts/hook_kopru.gd"):
		return "?"
	var sc = load("res://scripts/hook_kopru.gd")
	if sc == null or not sc.has_method("acik_mi"):
		return "?"
	return "on" if bool(sc.acik_mi()) else "off"


## Metin içinde yol benzeri/satır sonu bırakma (anahtar adları teknik, ama yine de güvenli).
static func _temiz(t: String) -> String:
	return t.replace("\n", " ").replace("\\", "/").left(60)


# ---------------------------------------------------------------- v10.4 D2: "Veri biçimi değişmiş olabilir" plakası
const PLAKA_KENAR := Color("e0a21a")
const PLAKA_YAZI := Color("ffe9a8")

## veri.saglik.uyari true mu (alan yoksa / false: false).
static func uyari_var(veri: Dictionary) -> bool:
	var sg = veri.get("saglik", {})
	return sg is Dictionary and bool((sg as Dictionary).get("uyari", false))


static func cc_surum(veri: Dictionary) -> String:
	var sg = veri.get("saglik", {})
	return _temiz(String((sg as Dictionary).get("cc_surum", ""))) if sg is Dictionary else ""


static func plaka_alt_metin(cc: String) -> String:
	return Dil.t("Claude Code %s · Tanılama: tepsi menüsü") % cc if cc != "" else Dil.t("Tanılama: tepsi menüsü")


## Plaza: iki satırlı küçük kehribar plaka (başlık 12 px + alt satır 11 px). Merkez x = cx, üst kenar = y; [0, maxw] içine sıkıştırılır. Tıklanmaz.
static func plaka_ciz(c: CanvasItem, cx: float, y: float, cc: String, maxw: float) -> Rect2:
	var b := Dil.t("Veri biçimi değişmiş olabilir")
	var a := plaka_alt_metin(cc)
	var w := maxf(Yazi.olc(b, 12), Yazi.olc(a, 11)) + 26.0
	var h := Yazi.yuk(12) + Yazi.yuk(11) + 8.0
	var x := clampf(cx - w * 0.5, 4.0, maxf(4.0, maxw - w - 4.0))
	var r := Rect2(Vector2(x, y), Vector2(w, h))
	Yazi.kutu(c, r, Yazi.KOYU, 4.0, PLAKA_KENAR, 1.5)
	Yazi.ikon(c, "unlem", r.position + Vector2(12, h * 0.5), 5.0, PLAKA_KENAR, Yazi.KOYU)
	Yazi.yaz(c, b, r.position + Vector2(22, 3), 12, PLAKA_YAZI, Yazi.KOYU)
	Yazi.yaz(c, a, r.position + Vector2(22, 3.0 + Yazi.yuk(12)), 11, PLAKA_YAZI, Yazi.KOYU)
	return r


## Şerit: tek satır kehribar çip; sağ kenarı sag_x, üst kenarı y. Çip rect'ini döner.
static func serit_cipi_ciz(c: CanvasItem, sag_x: float, y: float) -> Rect2:
	var b := Dil.t("Veri biçimi değişmiş olabilir")
	var w := Yazi.olc(b, 11) + 24.0
	var r := Rect2(Vector2(sag_x - w, y), Vector2(w, Yazi.yuk(11) + 4.0))
	Yazi.kutu(c, r, Yazi.KOYU, 4.0, PLAKA_KENAR, 1.5)
	Yazi.ikon(c, "unlem", r.position + Vector2(10, r.size.y * 0.5), 4.0, PLAKA_KENAR, Yazi.KOYU)
	Yazi.yaz(c, b, r.position + Vector2(19, 2), 11, PLAKA_YAZI, Yazi.KOYU)
	return r
