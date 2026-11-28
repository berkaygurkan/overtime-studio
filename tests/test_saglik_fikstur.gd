extends SceneTree
## v10.4 D2/E7 — veri sağlığı fikstürleri (headless). godot --headless --path . --script res://tests/test_saglik_fikstur.gd
## 8 anonim senaryo (tests/fixtures/saglik/sN_*/; uret.js üretir). Her senaryoda Okuyucu.new(kök).tara(sabit_now): ÇÖKME YOK her zaman şart.
## veri["saglik"] alanı henüz yoksa (okuyucu üretmiyorsa) saglik beklentileri "BEKLIYOR" yazılır, başarısız SAYILMAZ.
## Beklenen: 2 -> uyari + sebep "bozuk"; 3 -> uyari + "bilinmeyen"; 8 -> uyari + kanarya + "kanarya"; 1, 4, 5, 6, 7 -> uyari false.
## Gerekçeler: 4 = kaçışlı \u0000 geçerli JSON; 5 = boş dosya satır yok; 6 = yarım yazılan SON satır canlı yazımın doğal halidir (bozuk sayılmaz);
## 7 = kuyruk penceresi dev satırın ortasından başlar, kesik satır atılır (bozuk sayılmaz).
## v10.4 D2 düzeltmesi: okuyucu eşikleri SAGLIK_MIN = 200 satır (bozuk / bilinmeyen oranı) ve SAGLIK_KANARYA_MIN = 50 satır.
## s2/s3 301, s8 61 satır: dosya boyunda eşik üstü, uyari true beklenir (ölçüt: bozuk/bilinmeyen satırlı fikstürde plaka). Ayrıca "ölçekli"
## kontrolle sınanır: aynı satırlar eşiği aşacak kadar çoğaltılıp Okuyucu.saglik_say/saglik_sonuc'a verilir (4. sütun = beklenen sebep).
const KOK := "res://tests/fixtures/saglik/"
const SENARYO := [
	["s1_saglam", false, ""],
	["s2_bozuk", true, "bozuk", "bozuk"],
	["s3_bilinmeyen", true, "bilinmeyen", "bilinmeyen"],
	["s4_nul", false, ""],
	["s5_bos", false, ""],
	["s6_yarim", false, ""],
	["s7_dev_satir", false, ""],
	["s8_gelecek", true, "kanarya", "kanarya"],
]
var hata := 0
var say := 0
var bekliyor := 0

func kontrol(ad: String, ok: bool) -> void:
	say += 1
	if ok:
		print("  ok ", ad)
	else:
		hata += 1
		print("  X ", ad)

func _en_yeni_mtime(yol: String) -> float:
	var en := 0.0
	var da := DirAccess.open(yol)
	if da == null:
		return en
	for d in da.get_directories():
		en = maxf(en, _en_yeni_mtime(yol + "/" + d))
	for f in da.get_files():
		en = maxf(en, float(FileAccess.get_modified_time(yol + "/" + f)))
	return en

## Senaryo klasöründeki .jsonl satırlarını eşikleri aşacak kadar (≥ 250 satır) çoğaltıp sağlık sonucunu hesaplar.
func _olcekli(yol: String) -> Dictionary:
	var satirlar := PackedStringArray()
	var da := DirAccess.open(yol)
	for d in da.get_directories():
		for f in DirAccess.get_files_at(yol + "/" + d):
			if f.ends_with(".jsonl"):
				satirlar.append_array(FileAccess.get_file_as_string(yol + "/" + d + "/" + f).split("\n", false))
	var cok := PackedStringArray()
	while cok.size() < 250:
		cok.append_array(satirlar)
	var top := {}
	Okuyucu.saglik_ekle(top, Okuyucu.saglik_say(cok))
	return Okuyucu.saglik_sonuc(top)

func _initialize() -> void:
	for s in SENARYO:
		var ad: String = s[0]
		print("== ", ad)
		var yol: String = KOK + ad
		var now := _en_yeni_mtime(yol) + 60.0
		var o := Okuyucu.new(yol)
		var v: Dictionary = o.tara(now)   # çökme olursa betik burada ölür (çıkış kodu != 0)
		kontrol("%s: tara çökmeden döndü, floors dizi" % ad, v.get("floors") is Array)
		kontrol("%s: klasör hatası yok" % ad, not v.has("error"))
		var kat_say := (v["floors"] as Array).size()
		if ad == "s5_bos":
			kontrol("%s: boş dosya -> kat yok" % ad, kat_say == 0)
		elif ad in ["s1_saglam", "s2_bozuk", "s3_bilinmeyen", "s4_nul", "s8_gelecek"]:
			kontrol("%s: oturum görünür (kat >= 1)" % ad, kat_say >= 1)
		# ikinci tarama (önbellekli) de aynı sonucu verir
		var v2: Dictionary = o.tara(now)
		kontrol("%s: ikinci tarama aynı kat sayısı" % ad, (v2["floors"] as Array).size() == kat_say)
		if not v.has("saglik"):
			bekliyor += 1
			print("  BEKLIYOR %s: veri['saglik'] henüz üretilmiyor (uyari beklenen=%s sebep='%s')" % [ad, str(s[1]), s[2]])
			continue
		var sg: Dictionary = v["saglik"]
		for k in ["satir", "bozuk", "bilinmeyen", "bilinmeyen_turler", "cc_surum", "kanarya", "uyari", "sebep"]:
			kontrol("%s: saglik.%s var" % [ad, k], sg.has(k))
		kontrol("%s: uyari == %s (sebep='%s')" % [ad, str(s[1]), String(sg.get("sebep", ""))], bool(sg.get("uyari", false)) == bool(s[1]))
		if bool(s[1]):
			kontrol("%s: sebep == '%s'" % [ad, s[2]], String(sg.get("sebep", "")) == String(s[2]))
		else:
			kontrol("%s: uyari yokken sebep boş" % ad, String(sg.get("sebep", "")) == "")
		if ad == "s8_gelecek":
			kontrol("s8: cc_surum 9.9.9, kanarya düştü (61 satır)", not bool(sg.get("kanarya", true)) and String(sg.get("cc_surum", "")) == "9.9.9")
		if s.size() > 3:
			var ol := _olcekli(yol)
			kontrol("%s: ölçekli (satir %d) uyari + sebep '%s' (bulunan '%s')" % [ad, int(ol["satir"]), s[3], String(ol["sebep"])],
				bool(ol["uyari"]) and String(ol["sebep"]) == String(s[3]))
		if ad == "s1_saglam":
			kontrol("s1: cc_surum 2.1.330, bozuk 0", String(sg.get("cc_surum", "")) == "2.1.330" and int(sg.get("bozuk", -1)) == 0)
		if ad == "s2_bozuk":
			kontrol("s2: bozuk == 29 (15 çöp + 14 yarıya kesik JSON)", int(sg.get("bozuk", 0)) == 29)
		if ad == "s3_bilinmeyen":
			kontrol("s3: bilinmeyen_turler dolu", (sg.get("bilinmeyen_turler", {}) as Dictionary).size() >= 2)
	print("SONUC: %d kontrol, %d basarisiz, %d senaryo BEKLIYOR (saglik alani yok)" % [say, hata, bekliyor])
	quit(1 if hata > 0 else 0)
