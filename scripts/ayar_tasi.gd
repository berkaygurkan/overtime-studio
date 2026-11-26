class_name AyarTasi
extends RefCounted
## Ad değişince (Ofis -> Overtime) user:// klasörü de değişir. İlk açılışta eski ayar dosyasını yeni klasöre KOPYALAR
## (eskisini silmez; yeni dosya varsa dokunmaz).

const ESKI_AD := "Ofis"
const DOSYA := "ofis_ayarlar.json"

## Eski kullanıcı klasörü: .../app_userdata/Ofis (yeni klasörün kardeşi).
static func eski_klasor(yeni_klasor: String) -> String:
	return yeni_klasor.get_base_dir().path_join(ESKI_AD)

## true: dosya taşındı. Yollar parametre (test için).
static func tasi(eski_dosya: String, yeni_dosya: String) -> bool:
	if FileAccess.file_exists(yeni_dosya) or not FileAccess.file_exists(eski_dosya):
		return false
	var icerik := FileAccess.get_file_as_string(eski_dosya)
	if icerik == "":
		return false
	var f := FileAccess.open(yeni_dosya, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(icerik)
	f.close()
	return true

static func ilk_acilis() -> bool:
	var yeni := OS.get_user_data_dir()
	return tasi(eski_klasor(yeni).path_join(DOSYA), yeni.path_join(DOSYA))
