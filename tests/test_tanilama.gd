extends SceneTree
## v10.4 E7 — Tanilama.metin: beklenen alanlar VAR, kişisel veri YOK (headless).
## godot --headless --path . --script res://tests/test_tanilama.gd   (OFIS_TEST=1; TR ve EN'de aynı sonuç)
var hata := 0
var say := 0

func kontrol(ad: String, ok: bool) -> void:
	say += 1
	if ok:
		print("  ok ", ad)
	else:
		hata += 1
		print("  X ", ad)

## v, kucuk içinde harf/rakamla çevrilmemiş (sözcük olarak) geçiyor mu.
func _sozcuk_var(kucuk: String, v: String) -> bool:
	var i := kucuk.find(v)
	while i >= 0:
		var once := i == 0 or not _hr(kucuk[i - 1])
		var sonra := i + v.length() >= kucuk.length() or not _hr(kucuk[i + v.length()])
		if once and sonra:
			return true
		i = kucuk.find(v, i + 1)
	return false

func _hr(ch: String) -> bool:
	return (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9")

func _initialize() -> void:
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	var veri: Dictionary = JSON.parse_string(f.get_as_text())
	veri["saglik"] = {"satir": 120, "bozuk": 14, "bilinmeyen": 3, "bilinmeyen_turler": {"yeni_tur": 3}, "cc_surum": "2.1.330", "kanarya": false, "uyari": true, "sebep": "bozuk"}
	var t := Tanilama.metin(veri, {"surum": "v10.4", "mod": "plaza", "plaza_gorunum": "kesit"})
	print(t)
	for a in ["app: v10.4", "os: ", "lang: ", "mode: plaza", "plaza view: kesit", "floors: 3", "managers: ", "workers: ", "lines=120 bad=14 unknown=3 cc=2.1.330",
			"reason=bozuk", "yeni_tur=3", "reader match version: %d" % Okuyucu.ESLEME_SURUM, "puantaj version: %d" % Puantaj.SURUM, "settings layers", "general: ", "hook bridge: "]:
		kontrol("alan var: %s" % a, t.contains(a))
	var kat_say := (veri["floors"] as Array).size()
	kontrol("kat sayısı veriyle aynı (%d)" % kat_say, t.contains("floors: %d " % kat_say))
	# kişisel veri yok
	var yasak: Array = []
	for k in ["USERPROFILE", "USERNAME", "HOME", "LOCALAPPDATA", "APPDATA", "TEMP"]:
		var v := OS.get_environment(k)
		if v.length() >= 2:
			yasak.append([k, v])
	var kucuk := t.to_lower().replace("\\", "/")
	for y in yasak:
		var v := String(y[1]).to_lower().replace("\\", "/")
		if y[0] == "USERNAME" or v.length() <= 3:
			kontrol("yok: %s" % y[0], not _sozcuk_var(kucuk, v))
		else:
			kontrol("yok: %s" % y[0], not kucuk.contains(v))
	kontrol("yok: C:/", not kucuk.contains("c:/"))
	var ters := char(92)
	kontrol("yok: ters bölü Users", not t.contains(ters + "Users" + ters) and not kucuk.contains("/users/"))
	var adlar: Array = []
	for fl in veri["floors"]:
		for k in ["name", "key", "path"]:
			adlar.append(String(fl.get(k, "")))
		for m in fl.get("managers", []):
			for k in ["title", "id", "local_id", "recap", "last_text"]:
				adlar.append(String(m.get(k, "")))
	var n := 0
	for a in adlar:
		if a.length() >= 4:
			n += 1
			kontrol("yok: fikstür metni '%s'" % a.left(24), not t.contains(a))
	kontrol("en az bir fikstür adı denendi", n >= 3)
	# saglik alanı yoksa da çalışır
	var t2 := Tanilama.metin({"floors": []}, {})
	kontrol("saglik yok: health: -", t2.contains("health: -") and t2.contains("floors: 0 "))
	print("SONUC: %d kontrol, %d basarisiz" % [say, hata])
	quit(1 if hata > 0 else 0)
