class_name GeriYol
extends Node
## Şerit / yalnız bildirim modundan plazaya DÖNÜŞ yolları (QA_KONTROL_LISTESI B):
##  1) Sıcak köşe: fare konumu (DisplayServer.mouse_get_position, global, odak gerektirmez) 4 Hz yoklanır.
##     Fare çalışma alanının (görev çubuğu hariç) sağ alt köşesine 6 px yakınken 0,6 sn kalırsa 5 sn tıklanabilir "⌂ Overtime'a dön" hapı çıkar.
##  2) Bildirim moduna girerken 6 sn onay kartı (geri dönüş yolunu söyler).
##  3) Açılışta ayar dosyasındaki mod "bildirim" ise ilk 5 sn hap kendiliğinden görünür.
## Test kancası: sahte_konum (>= 0 ise gerçek fare yerine kullanılır).

const YOKLAMA_SN := 0.25
const YAKIN_PX := 6
const BEKLE_SN := 0.6
const HAP_SN := 5.0
const KART_SN := 6.0
const HAP_W := 196
const HAP_H := 36
const KART_W := 372
const KART_H := 84
const KART_METIN := "Bildirim modu: geri dönmek için fareyi sağ alt köşeye götür ya da tepsi simgesine tıkla"   # dil: yok (kullanılmıyor)

var app: Node
var etkin := true                 ## false ise (ör. macOS'ta notch adası + menü çubuğu simgesi varken) sağ alt köşe animasyonu/kartları kapalıdır
var sahte_konum := Vector2i(-1, -1)
var hap_pencere: Window = null
var kart_pencere: Window = null
var hap_say := 0                  ## kaç kez hap gösterildi (test)
var kart_say := 0
var _zaman: Timer
var _kosede_ms := -1
var _hap_bitis := 0

func _ready() -> void:
	_zaman = Timer.new()
	_zaman.wait_time = YOKLAMA_SN
	_zaman.timeout.connect(yokla)
	add_child(_zaman)

## Yoklama yalnız şerit/bildirim modunda çalışır (etkin değilse sağ alt köşe tamamen kapalı kalır).
func mod_degisti(mod: String) -> void:
	if etkin and (mod == "serit" or mod == "bildirim"):
		if _zaman.is_stopped():
			_zaman.start()
	else:
		_zaman.stop()
		_kosede_ms = -1
		hap_kapat()
		kart_kapat()

func fare_konumu() -> Vector2i:
	if sahte_konum.x >= 0:
		return sahte_konum
	if DisplayServer.get_name() == "headless":
		return Vector2i(-1, -1)
	return DisplayServer.mouse_get_position()

func kose_nokta() -> Vector2i:
	var ur := DisplayServer.screen_get_usable_rect()
	return ur.end

func yakin_mi(p: Vector2i) -> bool:
	if p.x < 0:
		return false
	var k := kose_nokta()
	if absi(p.x - k.x) <= YAKIN_PX and absi(p.y - k.y) <= YAKIN_PX:
		return true
	if PlatformYol.mac() and sahte_konum.x < 0 and DisplayServer.get_name() != "headless":
		var sr := Rect2i(DisplayServer.screen_get_position(), DisplayServer.screen_get_size())
		var k2 := sr.end
		if absi(p.x - k2.x) <= 12 and absi(p.y - k2.y) <= 12:
			return true
		if absi(p.x - k.x) <= 12 and absi(p.y - k.y) <= 12:
			return true
	return false

func yokla() -> void:
	if hap_pencere != null and is_instance_valid(hap_pencere):
		if Time.get_ticks_msec() >= _hap_bitis:
			hap_kapat()
		return
	if yakin_mi(fare_konumu()):
		if _kosede_ms < 0:
			_kosede_ms = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - _kosede_ms >= int(BEKLE_SN * 1000.0):
			_kosede_ms = -1
			hap_goster()
	else:
		_kosede_ms = -1

func _pencere(w_: int, h_: int, baslik: String, tikla: bool) -> Window:
	var w := Window.new()
	w.visible = false
	w.title = baslik
	w.size = Vector2i(w_, h_)
	w.borderless = true
	w.unresizable = true
	w.transparent = true
	w.transparent_bg = true
	w.always_on_top = not app.test
	w.unfocusable = not (tikla and PlatformYol.mac())
	w.exclusive = false
	w.mouse_passthrough = not tikla
	w.gui_snap_controls_to_pixels = true
	return w

func _konum(w_: int, h_: int, ic: int) -> Vector2i:
	var ur := DisplayServer.screen_get_usable_rect()
	return Vector2i(ur.end.x - w_ - ic, ur.end.y - h_ - ic) + app.test_ofset()

func hap_goster() -> void:
	if not etkin:
		return
	hap_say += 1
	hap_kapat()
	_hap_bitis = Time.get_ticks_msec() + int(HAP_SN * 1000.0)
	if DisplayServer.get_name() == "headless":
		return
	var w := _pencere(HAP_W, HAP_H, "Overtime'a dön", true)   # dil: yok (pencere başlığı: görev çubuğu gözcüsü "Overtime" önekini arar)
	var c := HapDugme.new()
	c.app = app
	w.add_child(c)
	hap_pencere = w
	_hap_ekle.call_deferred(w)   # açılışta kök meşgul ("Parent node is busy"): ağaca bir kare sonra eklenir

func _hap_ekle(w: Window) -> void:
	if not is_instance_valid(w) or hap_pencere != w:
		if is_instance_valid(w):
			w.queue_free()
		return
	get_tree().root.add_child(w)
	w.position = _konum(HAP_W, HAP_H, 14)
	w.show()
	if app != null and app.has_method("_mac_pencere_temizle"):
		app._mac_pencere_temizle.call_deferred()

func hap_kapat() -> void:
	if hap_pencere != null and is_instance_valid(hap_pencere):
		hap_pencere.queue_free()
	hap_pencere = null
	_hap_bitis = 0

## Bildirim moduna girerken onay kartı.
func kart_goster() -> void:
	if not etkin:
		return
	kart_say += 1
	var msg := Dil.t("Geri dönmek için fareyi sağ alt köşeye götür ya da menü çubuğu simgesine tıkla.") if PlatformYol.mac() else Dil.t("Geri dönmek için fareyi sağ alt köşeye götür ya da tepsi simgesine tıkla.")
	_kart_ac(Dil.t("Overtime — Bildirim modu"), msg, KART_SN)

## v9.4: kısa ipucu (ör. "Panoya kopyalandı · Claude'da Ctrl+V, sonra Enter"). Aynı tıklama geçiren kart; başlık "Overtime…" olduğundan görev çubuğunda görünmez.
var ipucu_say := 0
var son_ipucu := ""
func ipucu_goster(baslik: String, metin: String, sn := 6.0) -> void:
	ipucu_say += 1
	son_ipucu = metin
	_kart_ac(baslik, metin, sn)

func _kart_ac(baslik: String, metin: String, sn: float) -> void:
	kart_kapat()
	if DisplayServer.get_name() == "headless":
		return
	var w := _pencere(KART_W, KART_H, "Overtime ipucu", false)   # dil: yok (pencere başlığı)
	var c := OnayKarti.new()
	c.baslik = baslik
	c.metin = metin
	w.add_child(c)
	get_tree().root.add_child(w)
	w.position = _konum(KART_W, KART_H, 14)
	w.show()
	if app != null and app.has_method("_mac_pencere_temizle"):
		app._mac_pencere_temizle.call_deferred()
	kart_pencere = w
	var ref: WeakRef = weakref(w)
	var tw := create_tween()
	tw.tween_interval(sn)
	tw.tween_callback(func():
		var o = ref.get_ref()
		if o != null:
			(o as Window).queue_free()
			if kart_pencere == o:
				kart_pencere = null)

func kart_kapat() -> void:
	if kart_pencere != null and is_instance_valid(kart_pencere):
		kart_pencere.queue_free()
	kart_pencere = null


## Tıklanabilir "⌂ Overtime'a dön" hapı.
class HapDugme extends Control:
	var app: Node
	var hover := false

	func _init() -> void:
		custom_minimum_size = Vector2(GeriYol.HAP_W, GeriYol.HAP_H)
		size = Vector2(GeriYol.HAP_W, GeriYol.HAP_H)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _ready() -> void:
		mouse_entered.connect(func(): hover = true; queue_redraw())
		mouse_exited.connect(func(): hover = false; queue_redraw())

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			tikla()

	func tikla() -> void:
		if app != null:
			app.plazaya_don.call_deferred()

	func _draw() -> void:
		var bg := Color("34406a") if hover else Yazi.KOYU
		Yazi.kutu(self, Rect2(1, 1, size.x - 2, size.y - 2), bg, 14.0, Color("ffd24a"), 2.0)
		Yazi.ikon(self, "ev", Vector2(22, size.y * 0.5 + 0.5), 6.0, Color("ffd24a"), bg)
		Yazi.yaz(self, Dil.t("Overtime'a dön"), Vector2(40, (size.y - Yazi.yuk(14)) * 0.5), 14, Color.WHITE, bg)


## Bildirim modu onay kartı (tıklama geçirir).
class OnayKarti extends Control:
	var baslik := Dil.t("Overtime — Bildirim modu")
	var metin := Dil.t("Geri dönmek için fareyi sağ alt köşeye götür ya da tepsi simgesine tıkla.")

	func _init() -> void:
		custom_minimum_size = Vector2(GeriYol.KART_W, GeriYol.KART_H)
		size = Vector2(GeriYol.KART_W, GeriYol.KART_H)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var z := Yazi.KOYU
		Yazi.kutu(self, Rect2(2, 2, size.x - 4, size.y - 4), Color(z.r, z.g, z.b, 0.97), 14.0, Color("ffd24a"), 2.0)
		Yazi.ikon(self, "ev", Vector2(26, 24), 6.5, Color("ffd24a"), z)
		Yazi.yaz(self, baslik, Vector2(42, 14), 14, Color("ffd24a"), z, size.x - 56.0)
		var satirlar := Yazi.sar(metin, 13, size.x - 40.0, 2)
		var y := 38.0
		for l in satirlar:
			Yazi.yaz(self, String(l), Vector2(20, y), 13, Color.WHITE, z)
			y += Yazi.yuk(13) + 2.0
