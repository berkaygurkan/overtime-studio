class_name Dil
## v10: arayüz dili. Kaynak metinler TÜRKÇE yazılır ve anahtar olarak kullanılır (gettext gibi): Dil.t("Seni bekliyor") -> "Waiting for you".
## Çeviriler: res://i18n/en/*.json (her dosya {"türkçe kaynak": "english"}; dosyalar birleştirilir, alan başına bir dosya -> işçiler çakışmaz).
## Biçim dizeleri yer tutucularını korur: Dil.t("%d kat daha") % n  -> "%d more floors". Çevirisi olmayan metin olduğu gibi (Türkçe) döner
## ve `eksik`'e yazılır (test: tools/dil_tablo.gd).
## Varsayılan dil İNGİLİZCE. Seçim sırası: OFIS_DIL ortam değişkeni (en|tr) > --script ile koşan testler "tr" > kullanıcı ayarı "dil" > "en".
## Teknik terimler (commit, pull request, token, subagent, plan, CSV…) İngilizce kalır; Claude'un kendi mesajları (soru, recap, başlık) ÇEVRİLMEZ.

const DILLER := ["en", "tr"]
const ADLAR := {"en": "English", "tr": "Türkçe"}
const DOSYALAR := ["uygulama.json", "serit_pano.json", "veri_sahne.json"]   ## i18n/en altındaki alan dosyaları (yeni dosya eklenirse buraya da yaz)

static var kod := ""                       ## "en" | "tr"; boşsa ilk t() çağrısında varsayilan() ile belirlenir
static var surum := 0                      ## dil değişince artar (önbellekli metinler tazelensin)
static var eksik := {}                     ## çevirisi bulunamayan kaynak metinler (yalnız en)
static var _en := {}
static var _yuklendi := false


## Ortam/test/ayar sırasına göre dil. ayar: kullanıcı dosyasındaki "dil" (boş = yok).
static func varsayilan(ayar := "") -> String:
	var e := OS.get_environment("OFIS_DIL").to_lower()
	if e in DILLER:
		return e
	if "--script" in OS.get_cmdline_args() or "-s" in OS.get_cmdline_args():
		return "tr"   # mevcut testler Türkçe metinleri doğrular; İngilizce testler OFIS_DIL=en ile koşar
	if ayar in DILLER:
		return ayar
	return "en"


static func ayarla(yeni: String) -> void:
	if not yeni in DILLER or yeni == kod:
		return
	kod = yeni
	surum += 1


static func en_mi() -> bool:
	if kod == "":
		kod = varsayilan()
	return kod == "en"


## Çeviri. Türkçe kaynak metni alır; İngilizcede sözlükten döner, yoksa kaynak metni.
static func t(kaynak: String) -> String:
	if kaynak == "" or not en_mi():
		return kaynak
	if not _yuklendi:
		_yukle()
	var c = _en.get(kaynak)
	if c == null:
		eksik[kaynak] = true
		return kaynak
	return String(c)


## Dizi hâlinde çeviri (gün adları, roller vb.).
static func ta(kaynaklar: Array) -> Array:
	var o: Array = []
	for k in kaynaklar:
		o.append(t(String(k)))
	return o


static func _yukle() -> void:
	_yuklendi = true
	_en.clear()
	var kok := "res://i18n/en"
	var adlar: Array = DOSYALAR.duplicate()   # dışa aktarılmış pck'de klasör listesi güvenilmez: bilinen dosyalar + liste
	var d := DirAccess.open(kok)
	if d != null:
		for a in d.get_files():
			if not a in adlar:
				adlar.append(a)
	for ad in adlar:
		if not FileAccess.file_exists(kok + "/" + ad):
			continue
		if not ad.ends_with(".json"):
			continue
		var veri = JSON.parse_string(FileAccess.get_file_as_string(kok + "/" + ad))
		if veri is Dictionary:
			for k in veri:
				_en[String(k)] = String(veri[k])


## Testler için: sözlüğü yeniden yükle.
static func yenile() -> void:
	_yuklendi = false
	eksik.clear()
