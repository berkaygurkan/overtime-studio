extends SceneTree
## v10.4 — okuyucu sağlığı (D2) + hata 8 hızlı yolları + NUL. Headless, geçici klasör (user://saglik_test_gecici), gerçek veriye dokunmaz.
## godot --headless --path . --script res://tests/test_saglik.gd

const O := preload("res://scripts/okuyucu.gd")
const KOK := "user://saglik_test_gecici"

var hata := 0
var say := 0


func esit(ad: String, a, b) -> void:
	say += 1
	if a == b:
		print("  ok ", ad)
	else:
		hata += 1
		print("  X ", ad, "  bulunan=", a, "  beklenen=", b)


func _uuid(n: int) -> String:
	return "00000000-0000-4000-8000-%012d" % n


func _insan(n: int, ts: String, metin := "anonim istek") -> String:
	return "{\"parentUuid\":null,\"isSidechain\":false,\"promptId\":\"p\",\"type\":\"user\",\"message\":{\"role\":\"user\",\"content\":\"%s\"},\"uuid\":\"%s\",\"timestamp\":\"%s\",\"cwd\":\"C:\\\\Anon\\\\proje\",\"sessionId\":\"s\",\"version\":\"2.1.330\"}" % [metin, _uuid(n), ts]


func _asist(n: int, ts: String, stop = "\"end_turn\"", usage := true, arac := "") -> String:
	var ic := "{\"type\":\"text\",\"text\":\"yanit\"}" if arac == "" else "{\"type\":\"tool_use\",\"id\":\"%s\",\"name\":\"Bash\",\"input\":{}}" % arac
	var us := ",\"usage\":{\"input_tokens\":10,\"output_tokens\":5}" if usage else ""
	return "{\"parentUuid\":\"%s\",\"isSidechain\":false,\"message\":{\"model\":\"claude-x\",\"id\":\"m%d\",\"type\":\"message\",\"role\":\"assistant\",\"content\":[%s],\"stop_reason\":%s%s},\"type\":\"assistant\",\"uuid\":\"%s\",\"timestamp\":\"%s\",\"cwd\":\"C:\\\\Anon\\\\proje\",\"sessionId\":\"s\",\"version\":\"2.1.330\"}" % [_uuid(n - 1), n, ic, stop, us, _uuid(n), ts]


func _sonuc(n: int, ts: String, kimlik: String, metin := "ok") -> String:
	return "{\"parentUuid\":\"%s\",\"isSidechain\":false,\"promptId\":\"p\",\"type\":\"user\",\"message\":{\"role\":\"user\",\"content\":[{\"tool_use_id\":\"%s\",\"type\":\"tool_result\",\"content\":\"%s\"}]},\"uuid\":\"%s\",\"timestamp\":\"%s\",\"toolUseResult\":{\"stdout\":\"%s\"},\"userType\":\"external\",\"cwd\":\"C:\\\\Anon\\\\proje\",\"sessionId\":\"s\",\"version\":\"2.1.330\"}" % [_uuid(n - 1), kimlik, metin, _uuid(n), ts, metin]


func _yaz(senaryo: String, govde: String) -> String:
	var d := KOK + "/" + senaryo + "/C--Anon-proje"
	DirAccess.make_dir_recursive_absolute(d)
	var f := FileAccess.open(d + "/a0000000-0000-4000-8000-000000000001.jsonl", FileAccess.WRITE)
	f.store_string(govde)
	f.close()
	return KOK + "/" + senaryo


func _tara(yol: String) -> Dictionary:
	var o := O.new(ProjectSettings.globalize_path(yol))
	return o.tara(Time.get_unix_time_from_system() + 60.0)


func _sil(yol: String) -> void:
	var da := DirAccess.open(yol)
	if da == null:
		return
	for d in da.get_directories():
		_sil(yol + "/" + d)
	for f in da.get_files():
		da.remove(f)
	DirAccess.remove_absolute(yol)


func _konusma(n: int) -> PackedStringArray:
	var L := PackedStringArray()
	L.append(_insan(1, "2026-11-25T10:00:00.000Z"))
	var k := 2
	while L.size() < n:
		L.append(_asist(k, "2026-11-25T10:00:%02d.000Z" % (k % 60), "\"tool_use\"", true, "tu%d" % k))
		L.append(_sonuc(k + 1, "2026-11-25T10:00:%02d.500Z" % (k % 60), "tu%d" % k))
		k += 2
	L.append(_asist(k, "2026-11-25T10:01:00.000Z"))
	return L


func _initialize() -> void:
	_sil(KOK)
	print("== sağlık: küçük fikstürler (çökme yok, sayaçlar)")
	# 1) bozuk satır + bilinmeyen tür + \u0000 + yarım son satır (az satır: uyari yok)
	var L := PackedStringArray([_insan(1, "2026-11-25T10:00:00.000Z"), "bu satir json degil", "{\"type\":\"zeta-olay\",\"x\":1}",
		_sonuc(3, "2026-11-25T10:00:02.000Z", "tu9", "\\u0000K\\u0000O"), _asist(4, "2026-11-25T10:00:03.000Z", "null"),
		"{\"parentUuid\":\"x\",\"isSidechain\":false,\"message\":{\"role\":\"assi"])
	var v := _tara(_yaz("kucuk", "\n".join(L)))
	var sg: Dictionary = v.get("saglik", {})
	esit("küçük: kat görünür (stop_reason null SCRIPT ERROR vermez)", (v["floors"] as Array).size(), 1)
	esit("küçük: satir (yarım son satır sayılmaz)", sg.get("satir"), 5)
	esit("küçük: bozuk 1", sg.get("bozuk"), 1)
	esit("küçük: bilinmeyen 1 (zeta-olay)", [sg.get("bilinmeyen"), sg.get("bilinmeyen_turler")], [1, {"zeta-olay": 1}])
	esit("küçük: cc_surum", sg.get("cc_surum"), "2.1.330")
	esit("küçük: az satır -> uyari yok", [sg.get("uyari"), sg.get("sebep"), sg.get("kanarya")], [false, "", true])
	# 2) boş dosya
	var vb := _tara(_yaz("bos", ""))
	esit("boş: kat yok, satir 0, uyari yok", [(vb["floors"] as Array).size(), vb["saglik"]["satir"], vb["saglik"]["uyari"]], [0, 0, false])
	# 3) eşik üstü: sağlam konuşma (uyari yok)
	var vs := _tara(_yaz("saglam", "\n".join(_konusma(260)) + "\n"))
	esit("sağlam 260+: uyari yok, kanarya true", [vs["saglik"]["uyari"], vs["saglik"]["kanarya"], vs["saglik"]["bozuk"]], [false, true, 0])
	# 4) eşik üstü: %3 bozuk -> bozuk
	var K := _konusma(260)
	for i in range(10, 250, 30):
		K[i] = "kesik {\"type\":"
	var vz := _tara(_yaz("bozuk", "\n".join(K) + "\n"))
	esit("bozuk %3: uyari + sebep bozuk", [vz["saglik"]["uyari"], vz["saglik"]["sebep"], vz["saglik"]["bozuk"]], [true, "bozuk", 8])
	# 5) eşik üstü: %30 bilinmeyen -> bilinmeyen
	var B := _konusma(200)
	for i in 90:
		B.append("{\"type\":\"%s\",\"sessionId\":\"s\"}" % ["yeni-a", "yeni-b", "yeni-c"][i % 3])
	var vy := _tara(_yaz("bilinmeyen", "\n".join(B) + "\n"))
	esit("bilinmeyen %30: uyari + sebep bilinmeyen", [vy["saglik"]["uyari"], vy["saglik"]["sebep"]], [true, "bilinmeyen"])
	esit("bilinmeyen_turler 3 tür", (vy["saglik"]["bilinmeyen_turler"] as Dictionary).size(), 3)
	# 6) kanarya: 60 satır, assistant satırlarında usage yok -> kanarya false
	var C := PackedStringArray([_insan(1, "2026-11-25T10:00:00.000Z")])
	for i in 60:
		C.append(_asist(i + 2, "2026-11-25T10:00:%02d.000Z" % (i % 60), "\"end_turn\"", false))
	var vk := _tara(_yaz("kanarya", "\n".join(C) + "\n"))
	esit("kanarya: usage yok -> kanarya false, sebep kanarya", [vk["saglik"]["kanarya"], vk["saglik"]["uyari"], vk["saglik"]["sebep"]], [false, true, "kanarya"])
	# 7) artımlı: önbellekli ikinci tara aynı toplamı verir
	var o2 := O.new(ProjectSettings.globalize_path(KOK + "/saglam"))
	var t1: Dictionary = o2.tara(Time.get_unix_time_from_system() + 60.0)
	var t2: Dictionary = o2.tara(Time.get_unix_time_from_system() + 60.0)
	esit("önbellekli ikinci tara aynı saglik", t2["saglik"], t1["saglik"])

	print("== NUL / sessiz JSON")
	var ham := "{\"a\":\"\\u0000x\\\\u0000y\"}"
	esit("_json: \\u0000 -> U+FFFD, kaçışlı \\\\u0000 metni korunur", O._json(ham), {"a": "\ufffdx\\u0000y"})
	esit("_json: bozuk satır null (sessiz)", O._json("{\"a\":"), null)
	esit("_s(null) boş", O._s(null), "")
	esit("surum_buyuk 2.1.330 > 2.1.99", O.surum_buyuk("2.1.330", "2.1.99"), true)

	print("== hata 8 hızlı yollar = tam ayrıştırma")
	var satirlar := PackedStringArray([_insan(1, "2026-11-25T10:00:00.000Z"), _asist(2, "2026-11-25T10:00:01.000Z", "\"tool_use\"", true, "tuA"),
		_asist(3, "2026-11-25T10:00:02.000Z", "\"tool_use\"", true, "tuB"), _sonuc(4, "2026-11-25T10:00:03.250Z", "tuA", "{ \\\"tool_use_id\\\":\\\"tuB\\\" }")])
	var hiz := O._oturum_ozeti(satirlar)
	esit("hızlı yol: tuA kapandı, tuB açık (alıntılanan kimlik sayılmaz)", [hiz["bekleyen_arac"], hiz["bekleyen_arac_ad"]], [true, "Bash"])
	esit("hızlı yol: son_ts = sonuç satırı", hiz["son_ts"], O.iso_sn("2026-11-25T10:00:03.250Z"))
	esit("hızlı yol: cwd çözülür", hiz["cwd"], "C:\\Anon\\proje")
	esit("_sonuc_kimlikleri yarım satırda null", O._sonuc_kimlikleri(_sonuc(5, "2026-11-25T10:00:04.000Z", "tuC").substr(0, 150)), null)
	var ib := {}
	O._isci_bekleyen(satirlar, ib)
	esit("işçi bekleyen: tuB açık", ib["bekleyen_arac"], true)

	_sil(KOK)
	print("SONUC: %d kontrol, %d başarısız" % [say, hata])
	quit(1 if hata > 0 else 0)
