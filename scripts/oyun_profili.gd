class_name OyunProfili
extends Node
## v10a oyun/film profili: tam ekran bir uygulama (oyun, F11 tarayıcı, Netflix tam ekran) ön plandayken Overtime kendiliğinden
## "yalnız bildirim" moduna geçer; tam ekran bitince önceki moda döner. Kullanıcı ayarı `oyun_profili` (varsayılan açık).
## Algılama: tools/tam_ekran/tam_ekran.exe (yalnız okur; durum dosyasına "<0|1> <oturum>" yazar). Burada dosya 0,25 sn.de bir okunur.
## OFIS_TAM_EKRAN_DOSYA=<yol>: yardımcı başlatılmaz, bu dosya okunur (test düzeneği; test modunda da).
## KURALLAR: geçiş otomatik olduğu için ODAK ÇAĞRISI YOK (mod_uygula(..., otomatik=true): _one_getir, onay kartı, dönüş hapı yok).
## Kullanıcı bu sırada modu elle değiştirirse profil o tam ekran oturumu için devreden çıkar (kullanıcının seçimi kazanır).
## Ayar dosyasına "mod" olarak profil öncesi mod yazılır (yeniden açılınca bildirim modunda takılı kalmasın).

var app: Node
var acik := true                 ## kullanıcı ayarı
var etkin := false               ## şu an profil yüzünden bildirim modunda mıyız
var onceki_mod := "plaza"
var tam_ekran := false           ## son bilinen durum
var gecis_say := 0               ## test: kaç otomatik geçiş yapıldı
var yardimci_pid := -1
var _dosya := ""
var _son_icerik := ""
var _oturum := -1
var _zaman: Timer


func _ready() -> void:
	_zaman = Timer.new()
	_zaman.wait_time = 0.25   # v9.6.1: oyun öne gelince hep üstte plaza en geç ~0,25 sn içinde çekilir
	_zaman.timeout.connect(_yokla)
	add_child(_zaman)


## Yardımcıyı başlatır (headless/test/desteklenmeyen OS: başlatmaz; test durum_ver ile sürer). OFIS_TAM_EKRAN=0 kapatır.
func baslat() -> void:
	if not acik or yardimci_pid > 0:
		return
	var td := OS.get_environment("OFIS_TAM_EKRAN_DOSYA")
	if td != "":   # test düzeneği: durum dosyasını dışarıdan biri yazar
		_dosya = td
		_son_icerik = ""
		_zaman.start()
		return
	if DisplayServer.get_name() == "headless" or (OS.get_name() != "Windows" and OS.get_name() != "macOS") or OS.get_environment("OFIS_TAM_EKRAN") == "0":
		return
	if app != null and bool(app.get("test")):
		return
	var exe := _bul()
	if exe == "":
		return
	_dosya = ProjectSettings.globalize_path("user://tam_ekran_durum.txt")
	_son_icerik = ""
	yardimci_pid = OS.create_process(exe, [_dosya, str(OS.get_process_id())])
	_zaman.start()


func durdur() -> void:
	if yardimci_pid > 0:
		OS.kill(yardimci_pid)
	yardimci_pid = -1
	if _zaman != null:
		_zaman.stop()


func _bul() -> String:
	var adaylar: Array[String] = []
	var exe_dir := OS.get_executable_path().get_base_dir()
	if OS.get_name() == "macOS":
		adaylar = [
			exe_dir.path_join("tam_ekran"),
			exe_dir.get_base_dir().path_join("Resources/tam_ekran"),
			ProjectSettings.globalize_path("res://tools/tam_ekran/tam_ekran"),
		]
	else:
		adaylar = [
			exe_dir.path_join("tam_ekran.exe"),
			ProjectSettings.globalize_path("res://tools/tam_ekran/tam_ekran.exe"),
		]
	for a in adaylar:
		if FileAccess.file_exists(a):
			return a
	return ""


func _yokla() -> void:
	if _dosya == "" or not FileAccess.file_exists(_dosya):
		return
	# v9.6.1: içerik karşılaştırması (mtime saniye çözünürlüklü: hızlı alt-tab değişimleri kaçıyordu). Biçim "<0|1> <oturum>" (eski: "0"/"1").
	var s := FileAccess.get_file_as_string(_dosya).strip_edges()
	if s == _son_icerik or s == "":
		return
	_son_icerik = s
	var p := s.split(" ")
	durum_ver(p[0] == "1", int(p[1]) if p.size() > 1 else -1)


## Tam ekran durumu (yardımcıdan ya da testten). oturum: oyun her yeniden ön plana geldiğinde artar (-1 = bilinmiyor).
## Yeni oturum = kullanıcı modu elle değiştirmiş olsa da profil yeniden devreye girer (plaza oyunun üstünde kalıp
## DXGI tam ekrana dönüşü engellemesin: v9.6.1 kilitlenme düzeltmesi).
func durum_ver(tam: bool, oturum := -1) -> void:
	var yeni_oturum := tam and (not tam_ekran or (oturum >= 0 and oturum != _oturum))
	tam_ekran = tam
	if oturum >= 0:
		_oturum = oturum
	if not acik or app == null:
		return
	if tam and not etkin and yeni_oturum:
		if String(app.mod) == "bildirim":
			return   # kullanıcı zaten bildirim modunda: dokunma
		onceki_mod = String(app.mod)
		etkin = true
		gecis_say += 1
		app.mod_uygula("bildirim", false, true)
	elif not tam and etkin:
		etkin = false
		gecis_say += 1
		app.mod_uygula(onceki_mod, false, true)


## Kullanıcı modu elle değiştirdi: profil bu tam ekran oturumu için bırakır.
func kullanici_degistirdi() -> void:
	etkin = false


## Ayar menüsü: kapatılınca profil yüzünden bildirimdeysek önceki moda dön.
func ayarla(a: bool) -> void:
	acik = a
	if a:
		baslat()
	else:
		var geri := etkin
		etkin = false
		durdur()
		if geri and app != null:
			app.mod_uygula(onceki_mod, false, true)


## Ayar dosyasına yazılacak mod.
func kayit_modu(mod: String) -> String:
	return onceki_mod if etkin else mod
