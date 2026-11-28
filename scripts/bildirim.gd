class_name Bildirim
extends Node
## Bildirim kartları (TASARIM_V4 §3c): ayrı native Window — şeffaf, kenarlıksız, hep üstte, odak almaz (NOACTIVATE),
## tıklama geçirir (mouse_passthrough), görev çubuğunda görünmez. Köşeden kayarak gelir, 6 sn kalır, gider; sıraya girer.
## Ses: kart açılırken AudioStreamPlayer (ses/*.wav). Ayarlar uygulama.gd'den okunur: bildir, kart_konum, ses_acik, ses_duzey.

const KAL_SN := 6.0
const KAL_SN_YOGUN := 3.0
const SES_DB := {"dusuk": -20.0, "orta": -10.0, "yuksek": 0.0}
const SESLER := {
	"bekliyor": "res://ses/bekliyor.wav", "bitti": "res://ses/bitti.wav",
	"isci_bitti": "res://ses/isci_bitti.wav", "takildi": "res://ses/takildi.wav",
	"izin": "res://ses/bekliyor.wav",   # v10.4 E6: hook köprüsü izin istemi bekliyor sesini kullanır
	"gun_sonu": "res://ses/bitti.wav",   # v8: gün sonu özeti bitti sesini kullanır; rekor sessiz
}

var app: Node
var kuyruk: Array = []
var pencere: Window = null          ## şu an görünen kart (test için)
var kart: Kart = null
var dugme_pencere: Window = null    ## yalnız bildirim modunda kartın sağ üstündeki ⌂ düğmesi (test için)
var ses_say := 0
var son_ses := ""
var kart_say := 0
var sessiz_say := 0                 ## v8b: kart yerine balon gösterilen olay sayısı (test)
var tikla_say := 0                  ## v9.6.2: kullanıcı tıklamasıyla açılan kart sayısı (test)
var son_tikla_mid := ""
var _bitir_cb: Callable = Callable()
var _tw: Tween = null
var kal_sn := KAL_SN               ## test hızlandırması için ayarlanabilir
var _oyuncu: AudioStreamPlayer
var _akis := {}

func _ready() -> void:
	get_tree().root.gui_embed_subwindows = false
	_oyuncu = AudioStreamPlayer.new()
	add_child(_oyuncu)
	for k in SESLER:
		_akis[k] = load(SESLER[k])

## Olay geldi: türü açıksa sıraya al.
func olay(e: Dictionary) -> void:
	var tur := String(e.get("tur", ""))
	if not bool((app.bildir as Dictionary).get(tur, false)):
		return
	if not e.has("direktor") and String(e.get("mid", "")) != "" and app.has_method("direktor_mi"):   # v10.1: direktör müdür olayı: başlıkta ★
		e["direktor"] = app.direktor_mi(String(e["mid"]))
	kuyruk.append(e)
	if pencere == null:
		_siradaki()

## v8b: plaza ekrandayken kart çıkmaz, ses aynen çalar (balon + rozet görseli sahne_plaza'da).
func sadece_ses(e: Dictionary) -> void:
	var tur := String(e.get("tur", ""))
	if not bool((app.bildir as Dictionary).get(tur, false)):
		return
	sessiz_say += 1
	ses_cal(tur)

func ses_cal(tur: String) -> void:
	if not app.ses_acik or not _akis.has(tur):
		return
	_oyuncu.stream = _akis[tur]
	_oyuncu.volume_db = float(SES_DB.get(app.ses_duzey, -10.0))
	_oyuncu.play()
	ses_say += 1
	son_ses = tur

func _siradaki() -> void:
	if kuyruk.is_empty():
		return
	var e: Dictionary = kuyruk.pop_front()
	_goster(e)

func _goster(e: Dictionary) -> void:
	kart_say += 1
	ses_cal(String(e.get("tur", "")))
	var kal := kal_sn if kuyruk.size() < 2 else minf(kal_sn, KAL_SN_YOGUN)
	if DisplayServer.get_name() == "headless":
		pencere = null
		get_tree().create_timer(0.05).timeout.connect(_siradaki)
		return
	var w := Window.new()
	w.visible = false
	w.title = "Overtime bildirim"   # dil: yok (pencere başlığı: görev çubuğu gözcüsü "Overtime" önekini arar)
	w.size = Vector2i(Kart.W, Kart.H)
	w.borderless = true
	w.unresizable = true
	w.transparent = true
	w.transparent_bg = true
	w.always_on_top = not app.test
	w.unfocusable = true
	w.exclusive = false
	w.gui_snap_controls_to_pixels = true
	var k := Kart.new()
	k.olay_ver(e)
	# v9.6.2: müdürün Claude oturumu bulunabiliyorsa kart tıklanabilir (unfocusable/NOACTIVATE aynen kalır)
	var mid: String = String(e.get("mid", ""))
	var acik: bool = Kart.tur_acilabilir(String(e.get("tur", ""))) and mid != "" and app.oturum_acilabilir(mid)
	var kh := Kart.yukseklik(acik, e)
	w.size = Vector2i(Kart.W, kh)
	w.mouse_passthrough = not acik
	if acik:
		k.tikla_ayarla(true, func(): _kart_tiklandi(mid))
	w.add_child(k)
	get_tree().root.add_child(w)
	pencere = w
	kart = k
	var dw: Window = null
	if app.mod == "bildirim":
		dw = Window.new()
		dw.visible = false
		dw.title = "Overtime plazaya dön"   # dil: yok (pencere başlığı)
		dw.size = Vector2i(KartDugme.W, KartDugme.H)
		dw.borderless = true
		dw.unresizable = true
		dw.transparent = true
		dw.transparent_bg = true
		dw.always_on_top = not app.test
		dw.unfocusable = true
		dw.exclusive = false
		dw.gui_snap_controls_to_pixels = true
		var kd := KartDugme.new()
		kd.app = app
		dw.add_child(kd)
		get_tree().root.add_child(dw)
		dugme_pencere = dw
	var ur := DisplayServer.screen_get_usable_rect()
	var safe := DisplayServer.get_display_safe_area() if PlatformYol.mac() else ur
	var top_y := maxi(ur.position.y, safe.position.y)
	var konum := String(app.kart_konum)
	var sag := konum.begins_with("sag")
	var ust := konum.ends_with("ust")
	var hx := (ur.end.x - Kart.W - 14) if sag else (ur.position.x + 14)
	var hy := (top_y + 14) if ust else (ur.end.y - kh - 14)
	var bx := (ur.end.x + 4) if sag else (ur.position.x - Kart.W - 4)
	var of: Vector2i = app.test_ofset()
	w.position = Vector2i(bx, hy) + of
	w.show()
	if dw != null:
		dw.position = Vector2i(bx + Kart.W - KartDugme.W - 5, hy + 5) + of
		dw.show()
	if app != null and app.has_method("_mac_pencere_temizle"):
		app._mac_pencere_temizle.call_deferred()
	app.hizli(true)
	var tw := create_tween()
	_tw = tw
	tw.tween_method(func(x: float): _konumla(w, dw, int(x), hy, of), float(bx), float(hx), 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(kal)
	tw.tween_method(func(x: float): _konumla(w, dw, int(x), hy, of), float(hx), float(bx), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	var bitir := func():
		app.hizli(false)
		if is_instance_valid(w):
			w.queue_free()
		if dw != null and is_instance_valid(dw):
			dw.queue_free()
		if dugme_pencere == dw:
			dugme_pencere = null
		if pencere == w:
			pencere = null
			kart = null
			_tw = null
			_bitir_cb = Callable()
		_siradaki()
	_bitir_cb = bitir
	tw.tween_callback(bitir)

## Karta tıklandı: oturumu aç (pano/yapıştırma yok), kartı hemen kapat. YALNIZ kullanıcı tıklamasıyla.
func _kart_tiklandi(mid: String) -> void:
	tikla_say += 1
	son_tikla_mid = mid
	app.oturum_ac_karttan(mid)
	var cb := _bitir_cb
	if _tw != null and _tw.is_valid():
		_tw.kill()
	if cb.is_valid():
		cb.call_deferred()

func _konumla(w: Window, dw: Window, x: int, hy: int, of: Vector2i) -> void:
	if is_instance_valid(w):
		w.position = Vector2i(x, hy) + of
	if dw != null and is_instance_valid(dw):
		dw.position = Vector2i(x + Kart.W - KartDugme.W - 5, hy + 5) + of

## Görünen kartı hemen kapat, sırayı temizle (mod değişiminde).
func temizle() -> void:
	kuyruk.clear()
	if not PlatformYol.mac():
		return
	if _tw != null and _tw.is_valid():
		_tw.kill()
		if app != null:
			app.hizli(false)
	_tw = null
	_bitir_cb = Callable()
	if pencere != null and is_instance_valid(pencere):
		pencere.queue_free()
	pencere = null
	kart = null
	if dugme_pencere != null and is_instance_valid(dugme_pencere):
		dugme_pencere.queue_free()
	dugme_pencere = null
