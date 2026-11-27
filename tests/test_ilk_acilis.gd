extends SceneTree
## v10.4: ad durumu (mudur_sira/_son/_kat, havuz_atama) ayar dosyasına değil durum dosyasına yazılır; eski kurulumdaki anahtarlar okunur.
## godot --headless --path . --script res://tests/test_ilk_acilis.gd
var say := 0
var hata := 0

func kontrol(ad: String, ok: bool) -> void:
	say += 1
	if ok:
		print("  ok ", ad)
	else:
		hata += 1
		print("  BASARISIZ ", ad)

func _init() -> void:
	kontrol("durum yolu kardeş", Isimler.durum_yolu_of("user://ofis_ayarlar.json") == "user://ofis_durum.json")
	kontrol("test durum yolu", Isimler.durum_yolu_of("user://ofis_ayarlar_test.json") == "user://ofis_durum_test.json")
	kontrol("başka yol aynen (birim testleri tek dosya)", Isimler.durum_yolu_of("user://x/isim.json") == "user://x/isim.json")
	var dz := "user://test_ilk_acilis"
	DirAccess.make_dir_recursive_absolute(dz)
	var ayar := dz + "/ofis_ayarlar.json"
	var durum := dz + "/ofis_durum.json"
	DirAccess.remove_absolute(durum)
	# eski kurulum: durum ayar dosyasında
	var f := FileAccess.open(ayar, FileAccess.WRITE)
	f.store_string(JSON.stringify({"dil": "tr", "mudur_sira": {"aaa": 3}, "havuz_atama": {"Alfa": "Juno"}}))
	f.close()
	var once := FileAccess.get_sha256(ayar)
	Isimler.yukle(ayar)
	kontrol("eski anahtar okundu (sira)", int(Isimler.sira.get("aaa", 0)) == 3)
	kontrol("eski anahtar okundu (havuz)", String(Isimler.havuz_atama.get("Alfa", "")) == "Juno")
	kontrol("durum_yol kardeş", Isimler.durum_yol == durum)
	Isimler.sira["bbb"] = 4
	Isimler._yaz({"mudur_sira": Isimler.sira})
	kontrol("ayar dosyası bayt bayt aynı", FileAccess.get_sha256(ayar) == once)
	var d = JSON.parse_string(FileAccess.get_file_as_string(durum))
	kontrol("durum dosyasına yazıldı", d is Dictionary and int(d["mudur_sira"].get("bbb", 0)) == 4)
	# yeniden yükle: durum dosyası ezer
	Isimler.yukle(ayar)
	kontrol("yeniden yüklemede durum okunur", int(Isimler.sira.get("bbb", 0)) == 4 and int(Isimler.sira.get("aaa", 0)) == 3)
	# yeni kurulum: ayar dosyası yokken _yaz ayar dosyası oluşturmaz
	DirAccess.remove_absolute(ayar)
	DirAccess.remove_absolute(durum)
	Isimler.yukle(ayar)
	Isimler.sira["ccc"] = 1
	Isimler._yaz({"mudur_sira": Isimler.sira})
	kontrol("yeni kurulum: ayar dosyası oluşmadı", not FileAccess.file_exists(ayar))
	DirAccess.remove_absolute(durum)
	DirAccess.remove_absolute(dz)
	Isimler.yukle("")
	print("SONUC: %d kontrol, %d basarisiz" % [say, hata])
	quit(1 if hata > 0 else 0)
