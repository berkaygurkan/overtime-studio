extends SceneTree
## Yogunluk birim testi (headless): godot --headless --path . --script res://tests/test_yogunluk.gd
var hata := 0

func esit(ad: String, a, b) -> void:
	if a != b:
		hata += 1
		print("  X ", ad, ": ", a, " != ", b)
	else:
		print("  ok ", ad)

func yakin(ad: String, a: float, b: float, tol := 0.05) -> void:
	if absf(a - b) > tol:
		hata += 1
		print("  X ", ad, ": ", a, " != ", b)
	else:
		print("  ok ", ad)

## kat adı, müdür durumları, işçi durumları (+ tool_count) -> veri
func _v(now: float, katlar: Array) -> Dictionary:
	var floors: Array = []
	for k in katlar:
		var ms: Array = []
		for md in k["m"]:
			var ws: Array = []
			for w in md.get("w", []):
				ws.append({"id": w["id"], "state": w.get("state", "working"), "tool_count": w.get("n", 0)})
			ms.append({"id": md.get("id", "m"), "state": md["s"], "workers": ws, "arac_ts": md.get("ts", [])})
		floors.append({"name": k["ad"], "key": k["ad"], "managers": ms})
	return {"now": now, "floors": floors}

func _isc(ids: Array) -> Array:
	var l: Array = []
	for i in ids:
		l.append({"id": i})
	return l

func _unix(s: String) -> float:
	return float(Time.get_unix_time_from_datetime_string(s))

func _init() -> void:
	# ---- seviye eşikleri
	esit("seviye 0", Yogunluk.seviye(0.0), "sakin")
	esit("seviye 9.9", Yogunluk.seviye(9.9), "sakin")
	esit("seviye 10", Yogunluk.seviye(10.0), "normal")
	esit("seviye 39.9", Yogunluk.seviye(39.9), "normal")
	esit("seviye 40", Yogunluk.seviye(40.0), "yogun")
	esit("seviye 74.9", Yogunluk.seviye(74.9), "yogun")
	esit("seviye 75", Yogunluk.seviye(75.0), "haldir")
	esit("seviye 100", Yogunluk.seviye(100.0), "haldir")
	# ---- ham puan
	esit("ham: 1 müdür", Yogunluk.ham_puan(1, 0, 0.0, 0), 15.0)
	esit("ham: 1 müdür + 2 işçi + 1 bekleyen", Yogunluk.ham_puan(1, 2, 0.0, 1), 40.0)
	esit("ham: araç 20/dk = 40", Yogunluk.ham_puan(0, 0, 20.0, 0), 40.0)
	esit("ham: kırpma", Yogunluk.ham_puan(9, 9, 0.0, 9), 100.0)
	# ---- besle: ham puan, şirket ve plaza ayrı
	var y := Yogunluk.new()
	var d := _v(1000.0, [{"ad": "A", "m": [{"s": "working", "w": _isc(["w1", "w2"])}, {"s": "waiting", "id": "m2"}]}, {"ad": "B", "m": [{"s": "idle"}]}])
	y.besle(d, 0.0)
	yakin("ilk besleme ham (A = 15+20+5)", y.puan("A"), 40.0)
	yakin("B sakin", y.puan("B"), 0.0)
	yakin("plaza = 40", y.puan_plaza(), 40.0)
	esit("A seviye", y.seviye_sirket("A"), "yogun")
	esit("B seviye", y.seviye_sirket("B"), "sakin")
	esit("eşzamanlı = 1 müdür + 2 işçi", y.eszaman(), 3)
	# ---- yumuşatma: etkinlik kesilince tau = 10 sn
	var bos := _v(1010.0, [{"ad": "A", "m": [{"s": "idle"}]}])
	y.besle(bos, 10.0)
	yakin("10 sn sonra 40*e^-1", y.puan("A"), 40.0 * exp(-1.0))
	bos["now"] = 1030.0
	y.besle(bos, 30.0)
	yakin("30 sn sonra ~2", y.puan("A"), 40.0 * exp(-3.0), 0.1)
	esit("plaza da söndü (sakin)", y.seviye_plaza(), "sakin")
	# ---- ani sıçrama yumuşar
	var y2 := Yogunluk.new()
	y2.besle(_v(1000.0, [{"ad": "A", "m": [{"s": "idle"}]}]), 0.0)
	var dort := [{"s": "working", "w": _isc(["a", "b", "c", "d"])}]
	y2.besle(_v(1010.0, [{"ad": "A", "m": dort}]), 10.0)
	yakin("sıçrama: ham 55, 10 sn sonra %63", y2.puan("A"), 55.0 * (1.0 - exp(-1.0)))
	y2.besle(_v(1040.0, [{"ad": "A", "m": dort}]), 40.0)
	yakin("sıçrama: 30 sn daha, ~%98 oturur", y2.puan("A"), 55.0 * (1.0 - exp(-4.0)), 0.5)
	# ---- araç çağrısı hızı: işçi tool_count farkı (60 sn'de 10 çağrı = 10/dk)
	var y3 := Yogunluk.new()
	y3.besle(_v(1000.0, [{"ad": "A", "m": [{"s": "idle", "w": [{"id": "w", "state": "done", "n": 0}]}]}]), 0.0)
	y3.besle(_v(1060.0, [{"ad": "A", "m": [{"s": "idle", "w": [{"id": "w", "state": "done", "n": 10}]}]}]), 60.0)
	yakin("araç: işçi farkı", y3.ozet()["arac_dk"], 10.0, 0.01)
	yakin("araç: puan = 10/dk x 2 (60 sn yumuşatma)", y3.puan("A"), 20.0, 0.1)
	# ---- araç çağrısı: müdür zaman damgaları (son 120 sn'de 6 çağrı = 3/dk)
	var y4 := Yogunluk.new()
	y4.besle(_v(1000.0, [{"ad": "A", "m": [{"s": "idle", "ts": [850.0, 900.0, 950.0, 960.0, 970.0, 990.0, 999.0]}]}]), 0.0)
	yakin("araç: müdür damgaları (880-1000 içinde 6)", y4.ozet()["arac_dk"], 3.0, 0.01)
	# ---- rekor
	var r := Yogunluk.new()
	var uc := [{"s": "working", "w": _isc(["a", "b"])}]   # eşzamanlı 3
	esit("rekor: <120 sn açıkken olay yok", r.besle(_v(1000.0, [{"ad": "A", "m": uc}]), 0.0).size(), 0)
	esit("rekor: yine 3, 119 sn'de olay yok", r.besle(_v(1119.0, [{"ad": "A", "m": uc}]), 119.0).size(), 0)
	esit("rekor: gün rekoru 3 tutuldu", r.gun_rekoru(), 3)
	var d4 := [{"s": "working", "w": _isc(["a", "b", "c"])}]   # eşzamanlı 4
	var ol := r.besle(_v(1130.0, [{"ad": "A", "m": d4}]), 130.0)
	esit("rekor: 4 > 3 ve >=120 sn -> olay", ol.size(), 1)
	esit("rekor: olay türü/sayı/metin", [ol[0]["tur"], ol[0]["sayi"], ol[0]["metin"]] if ol.size() > 0 else [], ["rekor", 4, Dil.t("Yeni rekor: %d iş aynı anda!") % 4])
	esit("rekor: aynı sayı tekrar olay yok", r.besle(_v(1140.0, [{"ad": "A", "m": d4}]), 140.0).size(), 0)
	var d5 := [{"s": "working", "w": _isc(["a", "b", "c", "d"])}]
	esit("rekor: 5 > 4 olay", r.besle(_v(1150.0, [{"ad": "A", "m": d5}]), 150.0).size(), 1)
	var r2 := Yogunluk.new()
	r2.besle(_v(1000.0, [{"ad": "A", "m": [{"s": "working", "w": _isc(["a"])}]}]), 0.0)
	esit("rekor: eşzamanlı < 3 olay yok", r2.besle(_v(1200.0, [{"ad": "A", "m": [{"s": "working", "w": []}, {"s": "working", "id": "m2", "w": []}]}]), 200.0).size(), 0)
	# gün değişince rekor sıfırlanır; tohumlanan rekor geçilmeden olay yok
	var r3 := Yogunluk.new()
	r3.rekor_ata(5, "2026-01-12")
	r3.besle(_v(1000.0, [{"ad": "A", "m": []}]), 0.0)   # now=1000 -> 1970-01-01: gün farklı, rekor sıfırlanır
	esit("rekor: yeni gün sıfırlar", r3.gun_rekoru(), 0)
	var r4 := Yogunluk.new()
	r4.rekor_ata(5, "2026-11-25")
	var uc3 := [{"s": "working", "w": _isc(["a", "b", "c"])}]
	esit("rekor: tohum 5, 4 geçmez", r4.besle(_v(_unix("2026-11-25T12:00:00"), [{"ad": "A", "m": uc3}]), 500.0).size(), 0)
	esit("rekor: tohum korundu", r4.gun_rekoru(), 5)
	# ---- gece
	var g := Yogunluk.new()
	var gece_now := _unix("2026-11-25T23:00:00")
	g.besle(_v(gece_now, [{"ad": "A", "m": [{"s": "working", "w": []}]}]), 0.0)
	esit("gece: 23:00 + puan 15 > 10", g.gece(), true)
	var g2 := Yogunluk.new()
	g2.besle(_v(_unix("2026-11-25T12:00:00"), [{"ad": "A", "m": [{"s": "working", "w": []}]}]), 0.0)
	esit("gece: öğlen değil", g2.gece(), false)
	var g3 := Yogunluk.new()
	g3.besle(_v(gece_now, [{"ad": "A", "m": [{"s": "idle"}]}]), 0.0)
	esit("gece: puan <= 10 değil", g3.gece(), false)
	var g4 := Yogunluk.new()
	g4.besle(_v(_unix("2026-11-25T07:59:00"), [{"ad": "A", "m": [{"s": "working", "w": []}]}]), 0.0)
	esit("gece: 07:59 hala gece", g4.gece(), true)
	g4.besle(_v(_unix("2026-11-25T08:00:00"), [{"ad": "A", "m": [{"s": "working", "w": []}]}]), 1.0)
	esit("gece: 08:00 gündüz", g4.gece(), false)
	print("SONUC: ", "TAMAM" if hata == 0 else "%d HATA" % hata)
	quit(1 if hata else 0)
