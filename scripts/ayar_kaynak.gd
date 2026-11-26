class_name AyarKaynak
## v9.6: ayar katmanları tek yerde (sonraki öncekini ezer):
##   1) res://ayarlar.json           — genel varsayılanlar (dağıtım exe'sine girer)
##   2) res://ayarlar_kisisel.json   — geliştiricinin kişisel eşlemeleri (kat_adlari, sirketler, gruplar, oturum_sirket, temalar, logolar…);
##                                     yalnız "Windows Desktop" (kişisel) exe'ye girer, "Windows Dagitim" exe'sinde YOK. OFIS_KISISEL=0 yok sayar (temiz makine testi).
##   3) kullanici_yolu (user://ofis_ayarlar.json; testte uygulama test dosyasını verir) — kullanıcının arayüzden yaptığı düzenlemeler.
## Arayüzden düzenleme: kullanici_yaz(anahtar, alt, deger) -> dosyaya birleştirerek yazar, `surum` artar; okuyucular `yeniden_yukle()` ile tazelenir.

static var kullanici_yolu := "user://ofis_ayarlar.json"
static var surum := 0                       ## her kullanıcı yazımında +1 (okuyucular değişimi buradan anlar)


static func dosyalar() -> Array:
	var l := ["res://ayarlar.json"]
	if OS.get_environment("OFIS_KISISEL") != "0" and FileAccess.file_exists("res://ayarlar_kisisel.json"):
		l.append("res://ayarlar_kisisel.json")
	l.append(kullanici_yolu)
	return l


## Varsa katman dosyalarının ayrıştırılmış sözlükleri (sırayla).
static func katmanlar() -> Array:
	var out: Array = []
	for y in dosyalar():
		if not FileAccess.file_exists(y):
			continue
		var d = JSON.parse_string(FileAccess.get_file_as_string(y))
		if d is Dictionary:
			out.append(d)
	return out


## Bir sözlük anahtarının katmanlar boyunca birleşimi (alt anahtar düzeyinde ezer).
static func sozluk(anahtar: String) -> Dictionary:
	var out := {}
	for d in katmanlar():
		if d.get(anahtar) is Dictionary:
			for k in d[anahtar]:
				out[String(k)] = d[anahtar][k]
	return out


static func kullanici() -> Dictionary:
	if not FileAccess.file_exists(kullanici_yolu):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(kullanici_yolu))
	return d if d is Dictionary else {}


## Kullanıcı katmanına yazar. alt == "": d[anahtar] = deger. alt != "": d[anahtar][alt] = deger (deger null -> alt silinir).
## Diğer anahtarlar korunur (uygulama ayarları aynı dosyada).
static func kullanici_yaz(anahtar: String, alt: String, deger) -> void:
	var d := kullanici()
	if alt == "":
		if deger == null:
			d.erase(anahtar)
		else:
			d[anahtar] = deger
	else:
		var s = d.get(anahtar, {})
		if not (s is Dictionary):
			s = {}
		if deger == null:
			s.erase(alt)
		else:
			s[alt] = deger
		d[anahtar] = s
	var f := FileAccess.open(kullanici_yolu, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()
	surum += 1
