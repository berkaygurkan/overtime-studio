class_name Tepsi
extends Node
## Sistem tepsisi simgesi (StatusIndicator) + kendi açılır menüsü (TASARIM_V4 §3, görev 6).
## Neden yerel (native) menü değil: gizli masaüstünde test edilemez; kendi PopupMenu'm aynı işi yapar ve ekran görüntüsü alınabilir.
## pressed (herhangi bir tuş) -> fare konumunda menü. Menü: Plaza · Şerit · Yalnız bildirim · Ses · Ses düzeyi · Bildirimler · Kart konumu · Hep üstte · Çıkış.

var app: Node
var menu: PopupMenu
var simge: StatusIndicator
var _alt_ses: PopupMenu
var _alt_bildir: PopupMenu
var _alt_konum: PopupMenu
var _alt_esik: PopupMenu             ## v8: Mesai eşiği 5 / 10 / 15 dk
var _alt_gorunum: PopupMenu          ## v9a: Plaza görünümü kesit / kapalı / karma
var _alt_dil: PopupMenu              ## v10: Language / Dil (English, Türkçe)

const MOD_ID := {"plaza": 0, "serit": 1, "bildirim": 2}
const DUZEY := ["dusuk", "orta", "yuksek"]
const DUZEY_AD := ["Düşük", "Orta", "Yüksek"]   # dil: yok (kullanımda Dil.t)
const TURLER := ["bekliyor", "bitti", "isci_bitti", "takildi", "gun_sonu", "rekor", "izin"]
const TUR_AD := ["Seni bekliyor", "Oturum bitti", "İşçi bitti", "İşçi takıldı", "Gün sonu özeti", "Rekor (yeni eşzamanlı rekor)", "İzin istemi"]   # dil: yok (kullanımda Dil.t)
const GORUNUM := ["kesit", "kapali"]
const GORUNUM_AD := ["Kesit (açık katlar)", "Kapalı bina (üstüne gelince açılır)"]   # dil: yok (kullanımda Dil.t)
const ESIK_SN := [300, 600, 900]
const ESIK_AD := ["5 dk", "10 dk", "15 dk"]   # dil: yok (kullanımda Dil.t)
const KONUMLAR := ["sag_ust", "sol_ust", "sag_alt", "sol_alt"]
const KONUM_AD := ["Sağ üst", "Sol üst", "Sağ alt", "Sol alt"]   # dil: yok (kullanımda Dil.t)

func _ready() -> void:
	menu = PopupMenu.new()
	menu.name = "TepsiMenu"
	menu.hide_on_checkable_item_selection = true
	menu.hide_on_item_selection = true
	_tema(menu)
	_alt_ses = _alt("SesDuzey")
	_alt_bildir = _alt("Bildirimler")
	_alt_konum = _alt("KartKonum")
	_alt_esik = _alt("MesaiEsigi")
	_alt_gorunum = _alt("PlazaGorunumu")
	_alt_dil = _alt("Dil")
	add_child(menu)
	menu.id_pressed.connect(_secildi)
	_alt_ses.id_pressed.connect(_secildi)
	_alt_bildir.id_pressed.connect(_secildi)
	_alt_konum.id_pressed.connect(_secildi)
	_alt_esik.id_pressed.connect(_secildi)
	_alt_gorunum.id_pressed.connect(_secildi)
	_alt_dil.id_pressed.connect(_secildi)
	if DisplayServer.get_name() != "headless":
		simge = StatusIndicator.new()
		simge.icon = simge_dokusu()
		if PlatformYol.mac():
			menu.prefer_native_menu = true
			if not menu.about_to_popup.is_connected(_doldur):
				menu.about_to_popup.connect(_doldur)
			_doldur()
			simge.tooltip = Dil.t("Overtime — menü")
			simge.visible = true
			add_child(simge)
			simge.menu = simge.get_path_to(menu)
		else:
			simge.tooltip = Dil.t("Overtime — sol tık: plazaya dön, sağ tık: menü")
			simge.visible = true
			simge.pressed.connect(tikla)
			add_child(simge)

func _alt(ad: String) -> PopupMenu:
	var p := PopupMenu.new()
	p.name = ad
	_tema(p)
	menu.add_child(p)
	return p

func _tema(p: PopupMenu) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Yazi.KOYU
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(1)
	sb.border_color = Color(1, 1, 1, 0.3)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	var hv := StyleBoxFlat.new()
	hv.bg_color = Color("34406a")
	hv.set_corner_radius_all(5)
	p.add_theme_stylebox_override("panel", sb)
	p.add_theme_stylebox_override("hover", hv)
	p.add_theme_font_override("font", Yazi.font())
	p.add_theme_font_size_override("font_size", 14)
	p.add_theme_color_override("font_color", Color.WHITE)
	p.add_theme_color_override("font_hover_color", Color.WHITE)
	p.add_theme_color_override("font_separator_color", Color("c5cde0"))
	p.add_theme_constant_override("v_separation", 7)
	p.add_theme_constant_override("h_separation", 8)
	p.add_theme_color_override("font_disabled_color", Color("c5cde0"))
	p.add_theme_icon_override("unchecked", _kutu_ikon(false))
	p.add_theme_icon_override("radio_unchecked", _kutu_ikon(true))

## Koyu zeminde görünen işaretsiz kutu/halka (varsayılan simge koyu zeminde kayboluyor).
static func _kutu_ikon(yuvarlak: bool) -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Color(1, 1, 1, 0.55)
	for y in 16:
		for x in 16:
			var ok := false
			if yuvarlak:
				var d := Vector2(x - 7.5, y - 7.5).length()
				ok = d <= 7.2 and d >= 5.6
			else:
				ok = (x >= 1 and x <= 14 and y >= 1 and y <= 14) and (x <= 2 or x >= 13 or y <= 2 or y >= 13)
			if ok:
				img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _doldur() -> void:
	menu.clear()
	_alt_ses.clear()
	_alt_bildir.clear()
	_alt_konum.clear()
	_alt_esik.clear()
	_alt_gorunum.clear()
	_alt_dil.clear()
	menu.add_radio_check_item(Dil.t("Plaza"), 0)
	menu.add_radio_check_item(Dil.t("Şerit"), 1)
	menu.add_radio_check_item(Dil.t("Yalnız bildirim"), 2)
	menu.set_item_checked(MOD_ID.get(app.mod, 0), true)
	menu.add_item(Dil.t("Puantaj panosu (Mesai Defteri)"), 5)
	menu.add_item(Dil.t("Ekip ağacı"), 6)   # v10.2b
	menu.add_item(Dil.t("Günün brifingi"), 7)   # v10.3 E5
	menu.add_item(Dil.t("Tanılama bilgisini kopyala"), 13)   # v10.4 E7: kişisel veri içermeyen tanılama metni -> pano
	for i in GORUNUM.size():
		_alt_gorunum.add_radio_check_item(Dil.t(GORUNUM_AD[i]), 70 + i)
		_alt_gorunum.set_item_checked(i, app.plaza_gorunum == GORUNUM[i])
	menu.add_submenu_node_item(Dil.t("Plaza görünümü"), _alt_gorunum)
	menu.add_separator()
	menu.add_check_item(Dil.t("Ses açık"), 10)
	menu.set_item_checked(menu.get_item_index(10), bool(app.ses_acik))
	for i in 3:
		_alt_ses.add_radio_check_item(Dil.t(DUZEY_AD[i]), 30 + i)
		_alt_ses.set_item_checked(i, app.ses_duzey == DUZEY[i])
	menu.add_submenu_node_item(Dil.t("Ses düzeyi"), _alt_ses)
	for i in TURLER.size():
		_alt_bildir.add_check_item(Dil.t(TUR_AD[i]), 40 + i)
		_alt_bildir.set_item_checked(i, bool(app.bildir.get(TURLER[i], false)))
	menu.add_submenu_node_item(Dil.t("Bildirimler"), _alt_bildir)
	for i in 4:
		_alt_konum.add_radio_check_item(Dil.t(KONUM_AD[i]), 50 + i)
		_alt_konum.set_item_checked(i, app.kart_konum == KONUMLAR[i])
	menu.add_submenu_node_item(Dil.t("Kart konumu"), _alt_konum)
	for i in ESIK_SN.size():
		_alt_esik.add_radio_check_item(Dil.t(ESIK_AD[i]), 60 + i)
		_alt_esik.set_item_checked(i, int(app.mesai_esik_sn) == int(ESIK_SN[i]))
	menu.add_submenu_node_item(Dil.t("Mesai eşiği"), _alt_esik)
	menu.add_check_item(Dil.t("Şeritte token satırı"), 11)   # v10.3: kullanıcı ayarı (serit_token)
	menu.set_item_checked(menu.get_item_index(11), bool(app.serit_token))
	if HookKopru.desteklenir():   # v10.4 E6: isteğe bağlı hook köprüsü (yalnız Windows); onay diyaloğuyla
		menu.add_check_item(Dil.t("Hook köprüsü: izin istemi kartı"), 91)
		menu.set_item_checked(menu.get_item_index(91), bool(app.hook_acik_mi()))
	menu.add_check_item(Dil.t("Hep üstte (plaza)"), 20)
	menu.set_item_checked(menu.get_item_index(20), bool(app.hep_ustte))
	if PlatformYol.mac():
		menu.add_check_item(Dil.t("Masaüstü widgetı (plaza)"), 23)
		menu.set_item_checked(menu.get_item_index(23), bool(app.masaustu_widget))
	if PlatformYol.mac() or OS.get_name() == "Windows":
		menu.add_check_item(Dil.t("Dock'ta göster") if PlatformYol.mac() else Dil.t("Görev çubuğunda göster"), 21)
		menu.set_item_checked(menu.get_item_index(21), not bool(app.gorev_cubugunda_gizle))
		menu.add_check_item(Dil.t("Tam ekranda yalnız bildirim (oyun/film)"), 22)
		menu.set_item_checked(menu.get_item_index(22), bool(app.oyun_profili_acik))
	var dk := "en" if Dil.en_mi() else "tr"
	_alt_dil.add_radio_check_item("English", 80)
	_alt_dil.set_item_checked(0, dk == "en")
	_alt_dil.add_radio_check_item("Türkçe", 81)   # dil: yok
	_alt_dil.set_item_checked(1, dk == "tr")
	menu.add_submenu_node_item("Language / Dil", _alt_dil)
	menu.add_separator()
	menu.add_item(Dil.t("Çıkış"), 99)

## v10: dil değişince tepsi ipucu yeniden yazılır (menü her açılışta _doldur ile zaten yeniden kurulur: önbellek yok).
func dil_yenile() -> void:
	if simge != null:
		simge.tooltip = Dil.t("Overtime — menü") if PlatformYol.mac() else Dil.t("Overtime — sol tık: plazaya dön, sağ tık: menü")

## pos: ekran koordinatı (tepsi tıklaması).
func menu_goster(pos: Vector2i) -> void:
	if menu == null:
		return
	_doldur()
	var boy := menu.get_contents_minimum_size()
	var ur := DisplayServer.screen_get_usable_rect()
	var p := pos
	if pos.y > ur.position.y + ur.size.y / 2:
		p.y = pos.y - int(boy.y) - 6
	else:
		p.y = pos.y + 6
	p.x = clampi(pos.x - int(boy.x) / 2, ur.position.x + 4, ur.end.x - int(boy.x) - 4)
	p.y = clampi(p.y, ur.position.y + 4, ur.end.y - int(boy.y) - 4)
	menu.popup(Rect2i(p + app.test_ofset(), Vector2i(boy)))

## Menü sinyalinin içinde pencere boyutlandırmak sorunlu olabilir: iş bir kare ertelenir (menü kapandıktan sonra).
func _secildi(id: int) -> void:
	_calistir.call_deferred(id)

func _calistir(id: int) -> void:
	match id:
		0: app.plazaya_don()
		1: app.mod_uygula("serit")
		2: app.mod_uygula("bildirim")
		5: app.puantaj_ac()
		6: app.ekip_agaci_ac()
		7: app.brifing_ac()
		13: app.tanilama_kopyala()
		11: app.serit_token_ayarla(not app.serit_token)
		91: app.hook_kopru_tikla()   # 12 değil: alt menü öğelerinin otomatik kimlikleriyle (dizin) çakışır
		21: app.gorev_cubugu_ayarla(app.gorev_cubugunda_gizle)   # gizliyse göster, gösteriliyorsa gizle
		22: app.oyun_profili_ayarla(not app.oyun_profili_acik)
		10: app.ses_ayarla(not app.ses_acik, app.ses_duzey)
		20: app.hep_ustte_ayarla(not app.hep_ustte)
		23: app.masaustu_widget_ayarla(not app.masaustu_widget)
		99: app.kapat()
		80: app.dil_ayarla("en")
		81: app.dil_ayarla("tr")
		_:
			if id >= 30 and id < 33:
				app.ses_ayarla(true, DUZEY[id - 30])
				app.ses_dene()
			elif id >= 40 and id < 40 + TURLER.size():
				app.bildir_ayarla(TURLER[id - 40], not bool(app.bildir.get(TURLER[id - 40], false)))
			elif id >= 70 and id < 70 + GORUNUM.size():
				app.plaza_gorunum_ayarla(GORUNUM[id - 70])
			elif id >= 60 and id < 60 + ESIK_SN.size():
				app.mesai_esik_ayarla(int(ESIK_SN[id - 60]))
			elif id >= 50 and id < 54:
				app.kart_konum_ayarla(KONUMLAR[id - 50])

## 32×32 piksel bina simgesi (sprites.gd paleti).
static func bina_ikon() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var k: Color = Sprites.renk("k")
	var duvar: Color = Sprites.renk("B")
	var duvar2: Color = Sprites.renk("b")
	var cam := Color("2a2140")
	var sari: Color = Sprites.renk("y")
	# gövde 22×24 (x 5..26, y 6..29) ve çizgi
	img.fill_rect(Rect2i(4, 5, 24, 25), k)
	img.fill_rect(Rect2i(5, 6, 22, 23), duvar)
	img.fill_rect(Rect2i(5, 6, 22, 2), duvar2)       # çatı şeridi
	img.fill_rect(Rect2i(14, 1, 4, 5), k)            # anten
	img.fill_rect(Rect2i(15, 2, 2, 4), duvar2)
	img.fill_rect(Rect2i(15, 0, 2, 2), Sprites.renk("r"))
	# pencereler 3 sütun × 4 sıra
	var yak := [[1, 0, 1], [0, 1, 1], [1, 1, 0], [1, 0, 0]]
	for sy in 4:
		for sx in 3:
			var px := 7 + sx * 7
			var py := 10 + sy * 4
			img.fill_rect(Rect2i(px, py, 5, 3), sari if yak[sy][sx] == 1 else cam)
	# kapı
	img.fill_rect(Rect2i(13, 24, 6, 6), k)
	img.fill_rect(Rect2i(14, 25, 4, 5), Sprites.renk("n"))
	# zemin
	img.fill_rect(Rect2i(2, 30, 28, 2), Sprites.renk("G"))
	img.fill_rect(Rect2i(2, 30, 28, 1), Sprites.renk("g"))
	return ImageTexture.create_from_image(img)

## Sol / çift tık: doğrudan plazaya dön. Sağ tık: menü (orta tuş da menü).
func tikla(btn: int, pos: Vector2i) -> void:
	if btn == MOUSE_BUTTON_LEFT:
		if app != null:
			app.plazaya_don()
	else:
		menu_goster(pos)

## Tepsi simgesi: marka simgesi (brand/simge_32.png); yoksa eski piksel bina.
static func simge_dokusu() -> Texture2D:
	var t := Marka.simge(32)
	return t if t != null else bina_ikon()
