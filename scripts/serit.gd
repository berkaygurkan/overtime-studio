class_name Serit
extends Control
## Şerit modu (TASARIM_V5 §2-3): 48 px, iki satır, 12 px köşe, kenar çizgisi. Yalnız 2B çizim, 3B yok.
## Sol blok şirket renginde (⌂ Plaza düğmesi + şirket adı + "▶ N"); şirket değişince renk 0,5 sn'de soldan sağa silinir, metin kayar.
## 1. satır (14 px): güncel iş (guncel_is) · ilerleme · bekleyen rozeti. 2. satır (12 px): işin ayrıntısı, 6 sn'de bir döner.
## 1. satırdaki oturum 12 sn'de bir değişir. Olay olunca o oturum hemen öne gelir, 2. satır olayı yazar ve 8 sn kalır.
## İş yoksa tek satıra iner: "Overtime sakin — N şirket, bekleyen yok".
## Windows'ta Godot passthrough çokgeni pencereyi KIRPAR; bu yüzden iki pencere: hap = ayrı Window (tamamen tıklama geçirir, odak almaz),
## tutamak + "⌂ Plaza" = ana pencere (ALAN_W×yuk, şeffaf; yalnız o alan tıklanır). Public: veri_ver(d) · olay(e) · pencere_kur() · isler · bekleyen

const YUK := 48
const YUK_SAKIN := 30
const TAM := 760
const SAKIN := 440
const TUTAMAC := 26.0
const ALAN_W := 87                       ## ana (tıklanır) pencere genişliği: tutamak + Plaza düğmesi
const SOL_W := 262.0                     ## sol (şirket rengi) blok genişliği
const YAZI_X := 276.0                    ## sağ metin başlangıcı
const SATIR1_SN := 12.0
const SATIR2_SN := 6.0
const OLAY_SN := 8.0
const WIPE_SN := 0.24
const KAYMA_SN := 0.16
const KOSE := 12.0
const MARQ_HIZ := 30.0                   ## px/sn
const MARQ_BEKLE := 1.5
const ALTIN := Color("ffd24a")
const SOLUK := Color("b9c4de")
const HAP := Color(0.085, 0.095, 0.15, 1.0)

var app: Node                       ## uygulama.gd (ayar/konum kaydı için)
var pencere: Window = null          ## hap penceresi (headless: null)
var test := false
var isler: Array = []               ## {mid, sirket, is, durum, plan_done, plan_total, n, ad, satirlar:[{m, tur}]}
var bekleyen := 0
var _en_eski_bas := INF             ## v10a: bekleyenler arasında en eski bekleme başlangıcı (unix sn); yaş canlı hesaplanır
var aktif_say := 0
var sirket_say := 0
var genislik := TAM
var yuk := YUK
var _odak_mid := ""
var _sat2 := 0
var _t1 := 0.0
var _t2 := 0.0
var _onc_item := {}                 ## kayma sırasında çıkan oturum
var _onc_satir := ""
var _kay1 := 1.0                    ## 0..1: 1. satır + sol metin kayması
var _kay2 := 1.0                    ## 0..1: 2. satır kayması
var _wipe := 1.0                    ## 0..1: renk silme
var _renk_eski := Color.BLACK
var _renk_yeni := Color.BLACK
var _olay := {}                     ## {metin, tur, bitis(msec), item}
var _parla_bitis := 0               ## "!" rozeti sarı parlaması (msec)
var _imza := ""
var _bas_basili := false
var _bas_ekran := Vector2i.ZERO
var _bas_pencere := Vector2i.ZERO
var _saat: Timer
var _anim: Timer
var _plaza_hv := false
var _hover := false
var _kare := 0
var _m_t0 := 0                      ## kayan metin başlangıcı (msec)
var _marq_gerek := false
const OK_W := 21.0   ## v10.2b: yol okunun (vektör) genişliği
var _m_tasma := 0.0
var _m_metin := ""
var _marq: Timer
var _cx := -1
var _y := 0
var _ofset := Vector2i.ZERO
var _a_blok: Control
var _a_s1: Control
var _a_s2: Control

## v8b: olay anı (yanıp sönme, sol blok rozeti, sayaç). Durum OlayGorsel'de (app.olay_gorsel); bekliyor öncelikli döner.
var og: OlayGorsel = null
var _son_veri := {}
var _don_say := 0
var _bek_sira := 0
var _dgr_sira := 0
var _fl_tm: Timer
var _fl_son := false
var _fl_hz := false
var _og_imza := ""
var _og_deg := -1

## v8 B: yoğunluk görselleri (≤ 5 fps) ve rekor konfetisi
const SAKIN_V8 := 540                    ## Puantaj verisi varken sakin hap: "Ofis sakin · bugün ekip ≈13,9 sa mesai yaptı" # dil: yok (yorum)
const KONFETI_SN := 2.0
const KONFETI_RENK := [Color("ff5d5d"), Color("ffd23f"), Color("46c878"), Color("4aa8ff"), Color("ff7ee0"), Color("ffffff")]
var seviye := "normal"                  ## sakin | normal | yogun | haldir (uygulama yogunluk_ver ile besler)
var eszaman := 0                        ## aynı anda çalışan müdür + işçi
var ekip_sn := -1.0                     ## bugün ekip süresi (Puantaj); < 0: veri yok
var serit_saglik_r := Rect2()           ## v10.4 D2: test: son çizimdeki veri uyarısı çipi (boş: yok)
var token_satiri := ""                  ## v10.3: serit_token açıkken "Bugün ≈X token · yönetici %Y" (boş: yok)   # dil: yok
var _konfeti_bas := 0                   ## msec; 0: yok

## Kırpılmış alt bölge (kayan metin için).
class Alan extends Control:
	var ciz_f := Callable()
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
	func _draw() -> void:
		if ciz_f.is_valid():
			ciz_f.call(self)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_a_blok = _alan_ekle(_blok_ciz)
	_a_s1 = _alan_ekle(_s1_ciz)
	_a_s2 = _alan_ekle(_s2_ciz)
	_yerlestir()
	_saat = Timer.new()
	_saat.wait_time = 0.25
	_saat.timeout.connect(_tik)
	add_child(_saat)
	_saat.start()
	_anim = Timer.new()
	_anim.wait_time = 0.5
	_anim.timeout.connect(_animasyon)
	add_child(_anim)
	_anim.start()
	_marq = Timer.new()
	_marq.wait_time = 0.016
	_marq.timeout.connect(_kare_tik)
	add_child(_marq)
	_marq.start()
	_fl_tm = Timer.new()
	_fl_tm.wait_time = 0.05
	_fl_tm.timeout.connect(_fl_tik)
	add_child(_fl_tm)

func _alan_ekle(f: Callable) -> Control:
	var a := Alan.new()
	a.ciz_f = f
	add_child(a)
	return a

func plaza_r() -> Rect2:
	return Rect2(27, (yuk - 20) * 0.5, 58, 20)

## Sağ metin alanının sağ kenarı (ilerleme + rozet payı düşülmüş).
func _sag_kenar(_it: Dictionary) -> float:
	var rx := float(genislik) - 14.0
	if bekleyen > 0:
		rx -= 34.0 + Yazi.olc(_bek_cip_metni(), 12) + 10.0
	var bn := bitti_say()
	if bn > 0:
		rx -= 34.0 + Yazi.olc(_bitti_cip_metni(), 12) + 10.0
	return rx

func _plan_gen(it: Dictionary) -> float:
	var w := 0.0
	if _baglam_goster(it):
		w += Yazi.olc(Bekleme.token_metni(int(it["baglam"]["token"])), 12) + 24.0
	if int(it.get("plan_total", 0)) <= 0:
		return w
	return w + 48.0 + 6.0 + Yazi.olc("%d/%d" % [int(it["plan_done"]), int(it["plan_total"])], 12) + 12.0

## v10a: bağlam göstergesi yalnız uyarı / devir seviyesinde (normalde şerit kalabalıklaşmasın).
func _baglam_goster(it: Dictionary) -> bool:
	if it.is_empty() or not (it.get("baglam") is Dictionary):
		return false
	var b: Dictionary = it["baglam"]
	return String(b.get("seviye", "")) in ["uyari", "devir"] and int(b.get("token", 0)) > 0

## En eski bekleyenin yaşı (sn, canlı); bekleyen yoksa -1.
func en_eski_yas() -> float:
	if bekleyen <= 0 or _en_eski_bas == INF:
		return -1.0
	return maxf(0.0, Bekleme.simdi() - _en_eski_bas)

## v9.5: etiketli çipler: "2 bekliyor · 14 dk" (yaş ≥ 1 dk ise) / "1 bitti".
func _bek_cip_metni() -> String:
	var t := Dil.t("%d bekliyor") % bekleyen
	var y := en_eski_yas()
	if y >= 60.0:
		t += " · " + Bekleme.yas_metni(y)
	return t

func _bitti_cip_metni() -> String:
	return Dil.t("%d bitti") % bitti_say()

## Bu oturum bekliyorsa canlı yaşı (sn), değilse -1.
func _yas_it(it: Dictionary) -> float:
	if it.is_empty() or String(it.get("durum", "")) != "waiting" or float(it.get("bek_bas", 0.0)) <= 0.0:
		return -1.0
	return maxf(0.0, Bekleme.simdi() - float(it["bek_bas"]))

func _yerlestir() -> void:
	if _a_blok == null:
		return
	_a_blok.position = Vector2(94, 0)
	_a_blok.size = Vector2(SOL_W - 94.0 - 8.0, yuk)
	var g := float(genislik)
	_a_s1.position = Vector2(YAZI_X, 3)
	_a_s1.size = Vector2(maxf(g - YAZI_X - 20.0, 10.0), 25)
	_a_s2.position = Vector2(YAZI_X, 26)
	_a_s2.size = Vector2(maxf(g - YAZI_X - 20.0, 10.0), 20)

func _yenile() -> void:
	queue_redraw()
	if _a_blok:
		_a_blok.queue_redraw()
		_a_s1.queue_redraw()
		_a_s2.queue_redraw()

# ---------------------------------------------------------------- pencere
## Pencereleri şerit biçimine sokar. cx<0: ekranın üst ortası.
func pencere_kur(cx: int, y: int, ofset: Vector2i) -> void:
	_cx = cx
	_y = y
	_ofset = ofset
	custom_minimum_size = Vector2(genislik, yuk)
	size = Vector2(genislik, yuk)
	if DisplayServer.get_name() == "headless" or pencere == null:
		return
	var rw := app.get_window()
	rw.min_size = Vector2i(0, 0)
	rw.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, not test)
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array())   # tutamak penceresinin tamamı tıklanır
	var ur := DisplayServer.screen_get_usable_rect()
	var safe := DisplayServer.get_display_safe_area() if PlatformYol.mac() else ur
	var top_y := maxi(ur.position.y, safe.position.y)
	if _cx < 0 or not ur.grow(100).has_point(Vector2i(_cx, _y)):
		_cx = ur.position.x + ur.size.x / 2
		_y = top_y + 4
	else:
		_y = clampi(_y, top_y + 2, maxi(top_y + 2, ur.end.y - yuk - 2))
	_boyut_uygula()
	modulate.a = 0.0
	pencere.show()
	_boyut_uygula()   # gösterildikten sonra konum/boyut yeniden uygulanır (gizli pencerede konum yok sayılıyordu)
	_anim_acilis()
	if app != null and app.has_method("_mac_pencere_temizle"):
		app._mac_pencere_temizle.call_deferred()

func _anim_acilis() -> void:
	if not is_inside_tree():
		modulate.a = 1.0
		return
	_hizli(true)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): _hizli(false))

func _boyut_uygula() -> void:
	custom_minimum_size = Vector2(genislik, yuk)
	size = Vector2(genislik, yuk)
	_yerlestir()
	if DisplayServer.get_name() == "headless" or pencere == null:
		return
	var konum := Vector2i(_cx - genislik / 2, _y) + _ofset
	pencere.size = Vector2i(genislik, yuk)
	pencere.position = konum
	var rw := app.get_window()
	rw.size = Vector2i(ALAN_W, yuk)
	rw.position = konum

func _boyut_ayarla(g: int, h: int) -> void:
	if g == genislik and h == yuk:
		return
	genislik = g
	yuk = h
	_boyut_uygula()
	_yenile()

func _tam_mod() -> bool:
	return not isler.is_empty() or bekleyen > 0 or not _olay.is_empty()

func _boyut_duzelt() -> void:
	if _tam_mod():
		_boyut_ayarla(TAM, YUK)
	else:
		_boyut_ayarla(sakin_genislik(), YUK_SAKIN)

## Sakin hap genişliği: Puantaj verisi varsa uzun metin için geniş (v8), yoksa v7 genişliği.
func sakin_genislik() -> int:
	return (SAKIN_V8 if ekip_sn >= 0.0 else SAKIN) + (int(ceilf(Yazi.olc(" · " + token_satiri, 13))) if token_satiri != "" else 0)   # v10.3: token satırı açıkken hap genişler

## v8: yoğunluk seviyesi (şerit görseli) + bugünkü ekip süresi. Değişince yeniden boyutlanır / çizilir.
func yogunluk_ver(sev: String, esz: int, ekip: float) -> void:
	var degisti := sev != seviye or esz != eszaman or (ekip >= 0.0) != (ekip_sn >= 0.0) or int(ekip / 360.0) != int(ekip_sn / 360.0)
	seviye = sev
	eszaman = esz
	ekip_sn = ekip
	if degisti:
		_boyut_duzelt()
		_yenile()

## v10.3: isteğe bağlı token satırı ("Bugün ≈1,2M token · yönetici %62"); boş = kapalı (şerit çizimi v10.2 ile aynı). Hesap uygulama.gd'de, burada yalnız çizilir.
func token_ver(metin: String) -> void:
	if metin == token_satiri:
		return
	token_satiri = metin
	_boyut_duzelt()
	_yenile()

## Token satırı genişliği (şerit tam modunda satır-2 metninden ayrılan pay); kapalıyken 0.
func _tok_pay() -> float:
	return Yazi.olc(token_satiri, 11) + 18.0 if token_satiri != "" else 0.0

## v10.4 D2: veri uyarısı çipinin satır-2 metninden ayırdığı pay (çip metnin üstüne binmesin); uyarı yokken 0.
func _saglik_pay() -> float:
	return Yazi.olc(Dil.t("Veri biçimi değişmiş olabilir"), 11) + 24.0 + 8.0 if Tanilama.uyari_var(_son_veri) else 0.0

## v8: rekor anı, 2 sn konfeti (ses yok).
func konfeti_baslat() -> void:
	_konfeti_bas = maxi(1, Time.get_ticks_msec())
	_yenile()

func konfeti_aktif() -> bool:
	return _konfeti_bas > 0 and Time.get_ticks_msec() - _konfeti_bas < int(KONFETI_SN * 1000.0)

func nabiz_aktif() -> bool:
	return _tam_mod() and (seviye == "yogun" or seviye == "haldir")

## Nabız 0..1 (2 sn'de bir tam tur).
func nabiz() -> float:
	return 0.5 - 0.5 * cos(TAU * fmod(float(Time.get_ticks_msec()) / 1000.0, 2.0) / 2.0)

func haldir_aktif() -> bool:
	return seviye == "haldir" and _olay.is_empty() and not isler.is_empty()

func haldir_metni() -> String:
	return Dil.t("haldır huldur: %d iş aynı anda") % maxi(eszaman, 1)

# ---------------------------------------------------------------- veri
## Araç adı -> sade fiil (TASARIM_V5 §2).
static func arac_fiil(t: String, tip := "") -> String:
	if t == "":
		return ""
	if t.begins_with("mcp__"):
		if "blender" in t:
			return Dil.t("Blender'da çalışıyor")
		if "figma" in t:
			return Dil.t("Figma'da çalışıyor")
		if "godot" in t:
			return Dil.t("Godot'yu kullanıyor")
		if "browser" in t.to_lower() or "chrome" in t:
			return Dil.t("tarayıcıda geziyor")
		return Dil.t("bir araç kullanıyor")
	match OturumAdaptor.arac_norm(t):
		"Bash", "PowerShell":
			return Dil.t("test koşuyor") if tip == "test-kosucu" else Dil.t("komut çalıştırıyor")
		"Read", "Grep", "Glob":
			return Dil.t("dosya okuyor")
		"WebSearch", "WebFetch":
			return Dil.t("web'de arıyor")
		"Edit", "Write", "NotebookEdit":
			return Dil.t("kod yazıyor")
		"Skill":
			return Dil.t("skill kullanıyor")
		"Agent", "Task":
			return Dil.t("işleri dağıtıyor")
	return Dil.t("çalışıyor")

var _yerel_harita: Dictionary = {}   ## v10.2b: local_id -> müdür (tüm katlar; yol ★ kararı için)

## v10.2b: rütbeli (şerit) müdürde 1. satır yolu: segmentler (katta olan, direktör hariç halkalar; "A Oynanış") + ★ (zincirde direktör var mı).
## Rütbesiz ve direktör müdürde yol yok.
func _yol_bilgi(f: Dictionary, m: Dictionary) -> Dictionary:
	if String(m.get("rutbe", "")) != "serit":
		return {"yol": [], "yildiz": false}
	var segs: Array = []
	for x in Zincir.yol(f, m):
		if String(x.get("rutbe", "")) == "direktor":
			continue
		segs.append(String(x.get("ad", "")).replace(" · ", " "))
	var yildiz := false
	var u := String(m.get("ust", ""))
	for i in 8:
		if u == "" or not _yerel_harita.has(u):
			break
		var um: Dictionary = _yerel_harita[u]
		if String(um.get("rutbe", "")) == "direktor":
			yildiz = true
			break
		u = String(um.get("ust", ""))
	return {"yol": segs, "yildiz": yildiz}

func _is_kur(f: Dictionary, m: Dictionary, n: int, now: float) -> Dictionary:
	var st := String(m.get("state", ""))
	var ad := String(m.get("ad", Dil.t("Müdür")))
	var guncel := Yazi.duz(String(m.get("guncel_is", "")))
	if guncel == "":
		guncel = Yazi.duz(String(m.get("title", "")))
	var surum := String(m.get("surum", ""))
	var adim := Yazi.duz(String(m.get("current_step", "")))
	var ptot := int(m.get("plan_total", 0))
	var pdone := int(m.get("plan_done", 0))
	# 1. satır: çalışırken "v78 · <in_progress adımı>"; beklerken soru. KESİLMEZ (sığmazsa yatay kayar).
	var bir := guncel
	if st != "waiting":
		var govde := adim if adim != "" else guncel
		bir = govde
		if surum != "" and adim != "" and govde.find(surum) < 0:
			bir = "%s · %s" % [surum, govde]
		if adim == "" and surum != "" and (st == "working" or st == "delegating") and guncel == Yazi.duz(String(m.get("title", ""))):
			# yalnız (eskiyebilen) chat başlığı kaldıysa onu gösterme: sürüm + son araç fiili
			var fiil := arac_fiil(String(m.get("last_tool", "")))
			bir = "%s · %s" % [surum, fiil if fiil != "" else Dil.t("çalışıyor")]
	var satirlar: Array = []
	if st == "waiting":
		var serit_ek := ""   # v10.2b: rütbesiz halka bir şeridin altındaysa şerit adı sona eklenir (şerit müdürünün adı zaten şerit adıdır)
		if String(m.get("rutbe", "")) == "":
			var uu := String(m.get("ust", ""))
			for _i in 8:
				if uu == "" or not _yerel_harita.has(uu):
					break
				var um: Dictionary = _yerel_harita[uu]
				if String(um.get("rutbe", "")) == "serit":
					serit_ek = " · " + String(um.get("ad", "")).replace(" · ", " ")
					break
				uu = String(um.get("ust", ""))
		satirlar.append({"m": "%s · %s%s" % [Bekleme.bekliyor_metni(m), ad, serit_ek], "tur": "bekliyor"})   # v10a: "Seni bekliyor · 14 dk · Geronimo" (v10.2b: "… · Geronimo · A Oynanış")   # dil: yok
		var sec_s: Array = []
		for x in m.get("secenekler", []):
			sec_s.append(Detay.secenek_temiz(String(x)))
		if not sec_s.is_empty():   # v9.3: seçenekler 2. satırda
			satirlar.insert(0, {"m": Dil.t("Seçenekler: %s") % " / ".join(PackedStringArray(sec_s.slice(0, 3))), "tur": "bekliyor"})
	var arac := ""
	var isci_var := false
	for w in m.get("workers", []):
		if String(w.get("state", "")) != "working":
			continue
		isci_var = true
		var wd := Yazi.kisalt_sozcuk(Yazi.duz(String(w.get("desc", ""))), 64)
		satirlar.append({"m": ("› " if String(m.get("rutbe", "")) == "serit" else "") + "%s · %s — %s · %s" % [String(w.get("ad", "")), Sprites.unvan(String(w.get("type", ""))), wd, Detay.fmt_dur(now - float(w.get("started", now)))], "tur": ""})
		if arac == "" and String(w.get("last_tool", "")) != "":
			arac = arac_fiil(String(w.get("last_tool", "")), String(w.get("type", "")))
	if st == "working" or st == "delegating":
		if arac == "" and String(m.get("last_tool", "")) != "":
			arac = arac_fiil(String(m.get("last_tool", "")))
		var yas := Detay.fmt_dur(now - float(m.get("last_active", now)))
		var durum_satiri := ""
		if st == "working":
			if ptot > 0:
				durum_satiri = Dil.t("Adım %d/%d · %s çalışıyor") % [mini(pdone + 1, ptot), ptot, ad]
			elif arac != "":
				durum_satiri = "%s %s" % [ad, arac]
			else:
				durum_satiri = Dil.t("%s çalışıyor · son hareket %s önce") % [ad, yas]
		elif not isci_var:
			durum_satiri = Dil.t("%s işçileri izliyor · son hareket %s önce") % [ad, yas]
		if durum_satiri != "":
			satirlar.insert(0, {"m": durum_satiri, "tur": ""})
		var ad_t := String(m.get("bekleyen_arac_ad", ""))
		if bool(m.get("bekleyen_arac", false)) and ad_t != "ArkaPlan":   # uzun komut: transcript'e satır yazılmaz ama çalışıyor
			var gecen := now - float(m.get("bekleyen_arac_ts", now))
			if ad_t in ["Bash", "PowerShell"]:   # v10.6: uzun komut + sürüyor + geçen süre
				satirlar.insert(0, {"m": Dil.t("uzun komut · %s") % Bekleme.suruyor_metni(gecen), "tur": ""})
			else:
				satirlar.insert(0, {"m": "%s · %s" % [arac_fiil(ad_t), Detay.fmt_dur(gecen)], "tur": ""})
	# v10.6: müdürün arka plan komutu HER durumda (bekliyor / işçileri izliyor dahil): "arka plan komutu · sürüyor · 14 dk" (yalnız geçen süre).
	# Bekliyorken soru satırından sonra gelir; başlangıç bilinmiyorsa eski süresiz metin.
	if bool(m.get("arka_plan", false)):
		var ats := Bekleme.arka_ts(m)
		var arka_s := {"m": (Dil.t("arka plan komutu · %s") % Bekleme.suruyor_metni(now - ats)) if ats > 0.0 else Dil.t("arka planda komut çalışıyor"), "tur": ""}
		if st == "waiting":
			satirlar.append(arka_s)
		else:
			satirlar.insert(0, arka_s)
	if arac != "":
		satirlar.append({"m": Dil.t("son: %s") % arac, "tur": ""})
	var bgl: Dictionary = m.get("baglam", {}) if m.get("baglam") is Dictionary else {}
	if String(bgl.get("seviye", "")) == "devir":   # v10a: devirde 2. satır dönüşüne bir kez
		satirlar.append({"m": Dil.t("Bağlam %s · yeni oturum öner") % Bekleme.token_metni(int(bgl.get("token", 0))), "tur": "baglam"})
	var ozet := Yazi.ilk_cumle(String(m.get("recap", "")))
	if ozet != "" and ozet != guncel:
		satirlar.append({"m": Yazi.kisalt_sozcuk(ozet, 90), "tur": ""})
	if satirlar.is_empty():
		satirlar.append({"m": Dil.t("%s · son hareket %s önce") % [ad, Detay.fmt_dur(now - float(m.get("last_active", now)))], "tur": ""})
	var yb := _yol_bilgi(f, m)
	return {
		"mid": String(m.get("id", "")), "sirket": String(f.get("name", "")), "is": bir, "durum": st,
		"plan_done": pdone, "plan_total": ptot, "n": n, "ad": ad, "satirlar": satirlar,
		"baglam": bgl, "bek_bas": (Bekleme.simdi() - Bekleme.yas_sn(m)) if st == "waiting" else 0.0,
		"direktor": bool(m.get("direktor", false)),   # v10.1: 1. satır başında ★
		"yol": yb["yol"], "yol_yildiz": yb["yildiz"],   # v10.2b: rütbeli zincirde 1. satır yolu
	}

func _isleri_cikar(d: Dictionary) -> void:
	isler = []
	bekleyen = 0
	_en_eski_bas = INF
	aktif_say = 0
	var now := float(d.get("now", 0.0))
	var bek: Array = []
	var bitti_ler: Array = []
	var simdi := OlayGorsel.simdi_ms()
	var floors: Array = d.get("floors", [])
	sirket_say = floors.size()
	_yerel_harita = {}
	for ff in floors:
		for mm in ff.get("managers", []):
			var lid := String(mm.get("local_id", ""))
			if lid != "" and not _yerel_harita.has(lid):
				_yerel_harita[lid] = mm
	for f in floors:
		var n := 0
		for m in f.get("managers", []):
			if String(m.get("state", "")) in ["working", "delegating"]:
				n += 1
		aktif_say += n
		for m in f.get("managers", []):
			var st := String(m.get("state", ""))
			if st == "waiting":
				bekleyen += 1
				var it_b := _is_kur(f, m, n, now)
				bek.append(it_b)
				_en_eski_bas = minf(_en_eski_bas, float(it_b["bek_bas"]))
			elif st in ["working", "delegating"]:
				isler.append(_is_kur(f, m, n, now))
			elif og != null:   # v8b: bitti rozeti (60 sn) olan boşta müdür de döngüde kalır
				var rz: Dictionary = og.kayit_of(String(m.get("id", "")))
				if not rz.is_empty() and String(rz["tur"]) == "bitti" and OlayGorsel.rozet_acik(rz, simdi):
					bitti_ler.append(_is_kur(f, m, n, now))
	bek.sort_custom(func(a, b): return float(a["bek_bas"]) < float(b["bek_bas"]) or (float(a["bek_bas"]) == float(b["bek_bas"]) and String(a["mid"]) < String(b["mid"])))   # v10a: en uzun bekleyen önce
	isler.append_array(bitti_ler)
	isler.append_array(bek)
	if bekleyen == 0:
		_en_eski_bas = INF

func _idx_of(mid: String) -> int:
	for i in isler.size():
		if String(isler[i]["mid"]) == mid:
			return i
	return -1

## Gösterilen oturum (olay sırasında, listede olmasa da olay oturumu).
func guncel_is() -> Dictionary:
	var i := _idx_of(_odak_mid)
	if i >= 0:
		return isler[i]
	if not _olay.is_empty():
		return _olay["item"]
	return {}

func _satir_metni(it: Dictionary, k: int) -> String:
	var s: Array = it.get("satirlar", [])
	if s.is_empty():
		return ""
	return String(s[k % s.size()]["m"])

## v10.1: 1. satırın mantıksal metni; direktör oturumunda "★ " önekli (çizimde vektör yıldız, fontta ★ yok).
func satir1_metni() -> String:
	var it := guncel_is()
	if it.is_empty():
		return ""
	var yol: Array = it.get("yol", [])
	if not yol.is_empty():
		return ("★ → " if bool(it.get("yol_yildiz", false)) else "") + " → ".join(PackedStringArray(yol)) + ": " + String(it["is"])
	return ("★ " if bool(it.get("direktor", false)) else "") + String(it["is"])

func satir2_metni() -> String:
	if not _olay.is_empty():
		return String(_olay["metin"])
	if haldir_aktif():
		return haldir_metni()
	return _satir_metni(guncel_is(), _sat2)

func veri_ver(d: Dictionary) -> void:
	_son_veri = d
	_isleri_cikar(d)
	var s := PackedStringArray()
	for i in isler:
		s.append("%s|%s|%s|%s|%d|%d|%s" % [i["mid"], i["sirket"], i["is"], "/".join(PackedStringArray(i.get("yol", []))), i["plan_done"], i["plan_total"], "~".join(PackedStringArray((i["satirlar"] as Array).map(func(x): return String(x["m"]))))])
	var imza := "%d|%d|%d|%s" % [bekleyen, aktif_say, sirket_say, "\n".join(s)]
	if _idx_of(_odak_mid) < 0 and _olay.is_empty():
		if isler.is_empty():
			_odak_mid = ""
		else:
			_odak_ata(isler[0])
	_boyut_duzelt()
	if imza != _imza:
		_imza = imza
		_yenile()

## Odağı başka oturuma al: şirket değişiyorsa renk silinir, metin kayar.
func _odak_ata(yeni: Dictionary) -> void:
	_m_t0 = Time.get_ticks_msec()
	var eski := guncel_is()
	_onc_item = eski.duplicate(true)
	_onc_satir = satir2_metni()
	var renk_y := Yazi.sirket_renk(String(yeni["sirket"]))
	if eski.is_empty():
		_renk_eski = renk_y
		_renk_yeni = renk_y
		_wipe = 1.0
		_kay1 = 1.0
		_kay2 = 1.0
	else:
		var renk_e := Yazi.sirket_renk(String(eski["sirket"]))
		_odak_mid = String(yeni["mid"])
		_sat2 = 0
		if String(eski["sirket"]) != String(yeni["sirket"]):
			_renk_eski = renk_e.lerp(_renk_yeni, _wipe) if _wipe < 1.0 else renk_e
			_renk_yeni = renk_y
			_wipe = 0.0
			_tween_wipe()
		_kay1 = 0.0
		_kay2 = 0.0
		_tween_kayma()
	_odak_mid = String(yeni["mid"])
	_t1 = 0.0
	_t2 = 0.0

var _hizli_yerel := 0
var _puls_kare := 0

func _exit_tree() -> void:
	while _hizli_yerel > 0:
		_hizli(false)

func _hizli(a: bool) -> void:
	if a:
		_hizli_yerel += 1
	elif _hizli_yerel > 0:
		_hizli_yerel -= 1
	else:
		return
	if app != null and app.has_method("hizli"):
		app.hizli(a)

func _kare_tik() -> void:
	if _marq_gerek and _a_s1 != null:
		_a_s1.queue_redraw()
	if konfeti_aktif():
		queue_redraw()
	elif _konfeti_bas > 0:
		_konfeti_bas = 0
		queue_redraw()
	elif nabiz_aktif() or (_tam_mod() and (bekleyen > 0 or Time.get_ticks_msec() < _parla_bitis)):
		_puls_kare = (_puls_kare + 1) % 2
		if _puls_kare == 0:
			queue_redraw()

func _tween_wipe() -> void:
	if not is_inside_tree():
		_wipe = 1.0
		return
	_hizli(true)
	var tw := create_tween()
	tw.tween_method(func(v: float): _wipe = v; _yenile(), 0.0, 1.0, WIPE_SN).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): _renk_eski = _renk_yeni; _hizli(false))

func _tween_kayma() -> void:
	if not is_inside_tree():
		_kay1 = 1.0
		_kay2 = 1.0
		return
	_hizli(true)
	var tw := create_tween()
	tw.tween_method(func(v: float): _kay1 = v; _kay2 = v; _yenile(), 0.0, 1.0, KAYMA_SN).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): _hizli(false))

func _tween_satir2() -> void:
	if not is_inside_tree():
		_kay2 = 1.0
		return
	_hizli(true)
	var tw := create_tween()
	tw.tween_method(func(v: float): _kay2 = v; _yenile(), 0.0, 1.0, KAYMA_SN).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): _hizli(false))

## Oturum döngüsü: bekleyen (waiting) oturum varsa her 2 dönüşün biri ona gider (öncelik), diğerleri kendi aralarında döner.
## Aday grubunda gösterilmekte olandan başkası seçilir; grupta başka yoksa öbür gruba geçilir (döngü asla yerinde saymaz).
func sonraki_oturum() -> void:
	if isler.size() < 2:
		return
	var bek: Array = []
	var dgr: Array = []
	for i in isler.size():
		if String(isler[i]["durum"]) == "waiting":
			bek.append(i)
		else:
			dgr.append(i)
	_don_say += 1
	var bek_once := not bek.is_empty() and (_don_say % 2 == 1 or dgr.is_empty())
	var hedef := -1
	if bek_once:
		hedef = _sec_baska(bek, _bek_sira)
		if hedef >= 0:
			_bek_sira += 1
	else:
		hedef = _sec_baska(dgr, _dgr_sira)
		if hedef >= 0:
			_dgr_sira += 1
	if hedef < 0:
		hedef = _sec_baska(dgr if bek_once else bek, 0)
	if hedef < 0:
		return
	_odak_ata(isler[hedef])

## grup (isler indeksleri) içinde, sıradan başlayarak gösterilmekte olandan farklı ilk oturum (yoksa -1).
func _sec_baska(grup: Array, sira: int) -> int:
	for j in grup.size():
		var i := int(grup[(sira + j) % grup.size()])
		if String(isler[i]["mid"]) != _odak_mid:
			return i
	return -1

func sonraki_satir() -> void:
	var it := guncel_is()
	if it.is_empty() or (it["satirlar"] as Array).size() < 2:
		return
	_onc_satir = satir2_metni()
	_sat2 = (_sat2 + 1) % (it["satirlar"] as Array).size()
	_kay2 = 0.0
	_tween_satir2()

## 0,25 sn'lik saat: 2. satır 6 sn'de, 1. satır 12 sn'de bir döner. Olay sırasında ve üstüne gelince durur.
func _tik() -> void:
	var simdi := Time.get_ticks_msec()
	if not _olay.is_empty() and simdi >= int(_olay["bitis"]):
		_olay = {}
		_t1 = 0.0
		_t2 = 0.0
		_boyut_duzelt()
		_yenile()
	if og != null:
		var simdi_og := OlayGorsel.simdi_ms()
		og.temizle(simdi_og)
		if og.degisim != _og_deg:   # rozet eklendi / süresi doldu / görüldü: döngü ve boyut güncellenir
			_og_deg = og.degisim
			if not _son_veri.is_empty():
				veri_ver(_son_veri)
		var im := og.imza(simdi_og)
		if im != _og_imza:   # yalnız görünür durum değişince (yanıp sönme geçişi, rozet, nabız atışı) yeniden çiz: boşta çizim yok
			_og_imza = im
			_yenile()
	if nabiz_aktif() or konfeti_aktif() or _konfeti_bas > 0:
		if not konfeti_aktif():
			_konfeti_bas = 0
		queue_redraw()   # ≤ 5 fps süs (nabız, konfeti); yalnız ana çizim
	if not _olay.is_empty() or _hover:
		return
	_t1 += 0.25
	_t2 += 0.25
	if _t1 >= SATIR1_SN:
		_t1 = 0.0
		_t2 = 0.0
		if isler.size() > 1:
			sonraki_oturum()
		else:
			sonraki_satir()
	elif _t2 >= SATIR2_SN:
		_t2 = 0.0
		sonraki_satir()

func fare_ustunde(b: bool) -> void:
	_hover = b

func olay(e: Dictionary) -> void:
	var tur := String(e.get("tur", ""))
	var ad := String(e.get("ad", ""))
	var metin := ""
	match tur:
		"izin":   # v10.4 E6: hook köprüsü
			metin = String(e.get("metin", ""))
		"bekliyor":
			metin = String(e.get("metin", "")) if String(e.get("metin", "")) != "" else Dil.t("%s seni bekliyor") % (ad if ad != "" else Dil.t("Müdür"))
		"bitti":
			metin = String(e.get("metin", "")) if String(e.get("metin", "")) != "" else Dil.t("İş tamam: %s") % (ad if ad != "" else Dil.t("Müdür"))
		"isci_bitti":
			metin = Dil.t("%s işini bitirdi · %s") % [ad if ad != "" else Sprites.unvan(String(e.get("tip", ""))), Detay.fmt_dur(float(e.get("sure", 0.0)))]
		"takildi":
			metin = Dil.t("%s takıldı · %s yanıt yok") % [ad if ad != "" else Sprites.unvan(String(e.get("tip", ""))), Detay.fmt_dur(float(e.get("sure", 0.0)))]
		"gun_sonu":   # v8: "Günün özeti: sen ≈1,8 sa, ekip ≈13,9 sa · 44 görev · en çalışkan: Max" # dil: yok (yorum)
			metin = String(e.get("metin", "")).trim_prefix(Olaylar.gun_sonu_onek())
		"rekor":
			metin = String(e.get("metin", Dil.t("Yeni rekor!")))
	if metin == "":
		return
	if og != null and not _son_veri.is_empty():
		_isleri_cikar(_son_veri)   # v8b: yeni bitti rozeti döngüye girsin
	var mid := String(e.get("mid", ""))
	var i := _idx_of(mid)
	var it: Dictionary
	if tur == "gun_sonu" or tur == "rekor":
		it = {"mid": "", "sirket": Dil.t("Mesai Defteri") if tur == "gun_sonu" else "Overtime", "is": Dil.t("Günün özeti") if tur == "gun_sonu" else Dil.t("Yeni rekor!"), "durum": "idle" if tur == "gun_sonu" else "working",
			"plan_done": 0, "plan_total": 0, "n": 0, "ad": "", "satirlar": []}
	elif i >= 0:
		it = isler[i].duplicate(true)
	else:
		it = {"mid": mid, "sirket": String(e.get("kat", "")), "is": Yazi.duz(String(e.get("guncel_is", e.get("baslik", "")))), "durum": String(e.get("durum", "")),
			"plan_done": 0, "plan_total": 0, "n": 0, "ad": ad, "satirlar": []}
	_odak_ata(it)       # ilgili oturum hemen öne gelir
	_olay = {"metin": metin, "tur": tur, "bitis": Time.get_ticks_msec() + int(OLAY_SN * 1000.0), "item": it}
	if tur == "bekliyor" or tur == "izin":
		_parla_bitis = Time.get_ticks_msec() + 4000
	_boyut_duzelt()
	if og != null and _fl_tm != null and is_inside_tree():
		_fl_son = false
		_fl_tm.start()
	_yenile()

## v8b: yanıp sönme zamanlayıcısı (yalnız ilk 3 sn). Yalnız açık/kapalı değişince yeniden çizer; pencere boyunca 16 ms uyku.
func _fl_tik() -> void:
	var simdi := OlayGorsel.simdi_ms()
	var on := _flash_renk().a > 0.0
	var hz := og != null and og.hizli_mi(simdi)
	if on != _fl_son:
		_fl_son = on
		_yenile()
	if hz != _fl_hz:
		_fl_hz = hz
		_hizli(hz)
	if not hz:
		_fl_tm.stop()
		_yenile()

## Şu an yanıp sönme açık fazındaysa olay rengi, değilse saydam.
func _flash_renk() -> Color:
	if og == null:
		return Color(0, 0, 0, 0)
	var simdi := OlayGorsel.simdi_ms()
	var r := og.en_yeni(simdi)
	if r.is_empty() or not OlayGorsel.flash_acik(r, simdi):
		return Color(0, 0, 0, 0)
	return OlayGorsel.renk(String(r["tur"]))

## Bu oturumun kalıcı rozeti (yoksa {}).
func _rozet_of(it: Dictionary) -> Dictionary:
	if og == null or it.is_empty() or String(it.get("mid", "")) == "":
		return {}
	var r: Dictionary = og.kayit_of(String(it["mid"]))
	if r.is_empty() or not OlayGorsel.rozet_acik(r, OlayGorsel.simdi_ms()):
		return {}
	return r

func bitti_say() -> int:
	return int(og.sayilar()["bitti"]) if og != null else 0

## Sayaç metni (mantıksal): "⏳ 2 bekliyor · 14 dk · ✓ 1 bitti". Çizim simgeyi vektörle yapar.
func sayac_metni() -> String:
	var p: Array = []
	if bekleyen > 0:
		p.append("⏳ " + _bek_cip_metni())
	if bitti_say() > 0:
		p.append("✓ " + _bitti_cip_metni())
	return " · ".join(p)

func olay_aktif() -> bool:
	return not _olay.is_empty()

func _animasyon() -> void:
	_kare += 1
	_anim.wait_time = 0.25 if en_eski_yas() >= 30.0 * 60.0 else 0.5   # v10a: 30 dk üstü nabız 2× hızlı -> daha sık kare (≤ 4 fps)
	if _tam_mod() and (bekleyen > 0 or Time.get_ticks_msec() < _parla_bitis):
		_yenile()

# ---------------------------------------------------------------- girdi (yalnız tutamak penceresi; uygulama.gd._input yönlendirir)
func giris(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			if (ev as InputEventMouseButton).position.x >= TUTAMAC:
				plaza_dugme_tikla()
			else:
				tutamac_bas(DisplayServer.mouse_get_position() if DisplayServer.get_name() != "headless" else Vector2i.ZERO)
		else:
			tutamac_birak()
	elif ev is InputEventMouseMotion:
		if _bas_basili:
			tutamac_surukle(DisplayServer.mouse_get_position() if DisplayServer.get_name() != "headless" else Vector2i.ZERO)
		else:
			plaza_hover((ev as InputEventMouseMotion).position.x >= TUTAMAC)

func plaza_hover(h: bool) -> void:
	if h != _plaza_hv:
		_plaza_hv = h
		queue_redraw()
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if h else Input.CURSOR_ARROW)

func plaza_dugme_tikla() -> void:
	if app != null:
		app.mod_uygula.call_deferred("plaza")

func tutamac_bas(ekran: Vector2i) -> void:
	if not _bas_basili:
		_hizli(true)
	_bas_basili = true
	_bas_ekran = ekran
	_bas_pencere = DisplayServer.window_get_position() if DisplayServer.get_name() != "headless" else Vector2i.ZERO

func tutamac_surukle(ekran: Vector2i) -> void:
	if not _bas_basili or DisplayServer.get_name() == "headless" or pencere == null:
		return
	var yeni := _bas_pencere + (ekran - _bas_ekran)
	if PlatformYol.mac():
		var ur := DisplayServer.screen_get_usable_rect()
		var safe := DisplayServer.get_display_safe_area()
		var top_y := maxi(ur.position.y, safe.position.y)
		yeni.x = clampi(yeni.x, ur.position.x, maxi(ur.position.x, ur.end.x - ALAN_W))
		yeni.y = clampi(yeni.y, top_y, maxi(top_y, ur.end.y - yuk))
	app.get_window().position = yeni
	pencere.position = yeni

func tutamac_birak() -> void:
	if not _bas_basili:
		return
	_bas_basili = false
	_hizli(false)
	if DisplayServer.get_name() == "headless" or pencere == null:
		return
	var p := pencere.position - _ofset
	_cx = p.x + genislik / 2
	_y = p.y
	if app != null:
		app.serit_konum_kaydet(_cx, _y)

# ---------------------------------------------------------------- çizim
static func _kutu_kose(c: CanvasItem, r: Rect2, bg: Color, sol: float, sag: float, kenar := Color(0, 0, 0, 0), kenar_kal := 0) -> void:
	var sb := StyleBoxFlat.new()
	sb.anti_aliasing = true
	sb.bg_color = bg
	sb.corner_radius_top_left = int(sol)
	sb.corner_radius_bottom_left = int(sol)
	sb.corner_radius_top_right = int(sag)
	sb.corner_radius_bottom_right = int(sag)
	if kenar.a > 0.0:
		sb.set_border_width_all(kenar_kal)
		sb.border_color = kenar
	c.draw_style_box(sb, r)

func _sol_renk() -> Color:
	return _renk_eski.lerp(_renk_yeni, _wipe) if _wipe >= 1.0 else _renk_eski

func _sag_zemin() -> Color:
	var fl := _flash_renk()
	if fl.a > 0.0:
		return fl
	var c := _renk_eski.lerp(_renk_yeni, _wipe)
	return HAP.lerp(c.darkened(0.55), 0.55)

func _draw() -> void:
	_ana_ciz()
	_konfeti_ciz()

func _konfeti_ciz() -> void:
	if not konfeti_aktif():
		return
	var t := float(Time.get_ticks_msec() - _konfeti_bas) / 1000.0
	var g := float(genislik)
	var h := float(yuk)
	for i in 46:
		var x0 := fposmod(float(i) * 97.3 + 31.0, g)
		var hiz := 36.0 + float((i * 37) % 50)
		var y := -6.0 + t * hiz * 1.3 + float((i * 13) % 8)
		if y > h + 4.0:
			continue
		var dx := sin(t * 3.0 + float(i)) * 6.0
		var r := Rect2(Vector2(x0 + dx, y), Vector2(4, 6) if i % 2 == 0 else Vector2(6, 4))
		draw_rect(r, KONFETI_RENK[i % KONFETI_RENK.size()])

func _ana_ciz() -> void:
	var g := float(genislik)
	var h := float(yuk)
	var sakin := not _tam_mod()
	if sakin:
		_kutu_kose(self, Rect2(0, 0, g, h), HAP, KOSE, KOSE)
		_kutu_kose(self, Rect2(0, 0, g, h), Color(0, 0, 0, 0), KOSE, KOSE, Color(1, 1, 1, 0.35), 2)
		_grip_ve_plaza(Color(1, 1, 1, 0.55), Color(0, 0, 0, 0.42))
		_sakin_ciz()
		return
	var zemin := _sag_zemin()
	var fl := _flash_renk()
	var flash := fl.a > 0.0
	# sağ bölge: şirket renginin koyu tonu (yanıp sönme açıkken olay rengi)
	_kutu_kose(self, Rect2(0, 0, g, h), zemin, KOSE, KOSE)
	# sol blok: eski renk + soldan sağa silinen yeni renk
	_kutu_kose(self, Rect2(0, 0, SOL_W, h), _renk_eski, KOSE, 0)
	if _wipe > 0.0:
		var wx := SOL_W * _wipe
		if wx > 1.0:
			_kutu_kose(self, Rect2(0, 0, wx, h), _renk_yeni, KOSE, 0 if wx >= SOL_W - 0.5 else 0)
			if _wipe < 1.0:
				draw_rect(Rect2(wx - 2.0, 3, 2, h - 6), Color(1, 1, 1, 0.35))
	if nabiz_aktif():   # v8: yoğun / haldır huldur: şirket rengi bloğu 2 sn'lik nabız atar
		var nb := nabiz() * (0.22 if seviye == "haldir" else 0.14)
		_kutu_kose(self, Rect2(0, 0, SOL_W, h), Color(1, 1, 1, nb), KOSE, 0)
	var rz_ana := _rozet_of(guncel_is())
	if flash:
		_kutu_kose(self, Rect2(0, 0, g, h), fl, KOSE, KOSE)
	elif not rz_ana.is_empty():   # v8b: kalıcı rozet: sol blok olay rengine geçer, 4 sn'de bir hafif nabız
		var rzr := OlayGorsel.renk(String(rz_ana["tur"]))
		_kutu_kose(self, Rect2(0, 0, SOL_W, h), rzr, KOSE, 0)
		var nbz := OlayGorsel.nabiz(rz_ana, OlayGorsel.simdi_ms())
		if nbz > 0.0:
			_kutu_kose(self, Rect2(0, 0, SOL_W, h), Color(1, 1, 1, 0.22 * nbz), KOSE, 0)
	var ink_bg := _renk_yeni if _wipe > 0.5 else _renk_eski
	if flash:
		ink_bg = fl
	elif not rz_ana.is_empty():
		ink_bg = OlayGorsel.renk(String(rz_ana["tur"]))
	var ink := Yazi.yazi_rengi(ink_bg)
	var tc := Color(ink.r, ink.g, ink.b, 0.6)
	var ptc := Color(0, 0, 0, 0.42) if ink == Yazi.MUREKKEP else Color(0, 0, 0, 0.42)
	_grip_ve_plaza(tc, ptc)
	if token_satiri != "":   # v10.3: satır-2 sağında küçük token satırı (yükseklik değişmez)
		var tkw := Yazi.olc(token_satiri, 11)
		Yazi.yaz(self, token_satiri, Vector2(_sag_kenar(guncel_is()) - 18.0 - tkw, 28), 11, Yazi.yazi_rengi(zemin) if flash else SOLUK, zemin)
	serit_saglik_r = Rect2()
	if Tanilama.uyari_var(_son_veri):   # v10.4 D2: tek satır kehribar çip (satır-2 sağı, token satırının solu); tıklanmaz
		var sx := _sag_kenar(guncel_is()) - 18.0 - (Yazi.olc(token_satiri, 11) + 12.0 if token_satiri != "" else 0.0)
		serit_saglik_r = Tanilama.serit_cipi_ciz(self, sx, 26.0)
	var it := guncel_is()
	# ilerleme (1. satır sağı) + bekleyen rozeti
	var rx := g - 14.0
	var bn := bitti_say()
	if bn > 0:   # v8b: "✓N" çipi (yeşil, simge + sayı); bekleyen pili ⏳ görevini görür
		var btx := _bitti_cip_metni()
		var bw2 := 34.0 + Yazi.olc(btx, 12)
		var br3 := Rect2(rx - bw2, h * 0.5 - 11.0, bw2, 22)
		Yazi.kutu(self, br3, OlayGorsel.RENK_BITTI, 11.0)
		Yazi.ikon(self, "tik", br3.position + Vector2(12, 11), 5.0, Yazi.MUREKKEP)
		Yazi.yaz(self, btx, br3.position + Vector2(24, (22.0 - Yazi.yuk(12)) * 0.5), 12, Yazi.MUREKKEP, OlayGorsel.RENK_BITTI)
		rx = br3.position.x - 10.0
	if bekleyen > 0:
		var parla := Time.get_ticks_msec() < _parla_bitis
		var t := _bek_cip_metni()
		var yas_e := en_eski_yas()
		var bk := Bekleme.renk(maxf(yas_e, 0.0))   # v10a: yaşa göre kehribar tonu (kırmızı yok)
		var bw := 34.0 + Yazi.olc(t, 12)
		var zip := -2.0 if (parla and (Time.get_ticks_msec() / 500) % 2 == 1) else 0.0
		var br := Rect2(rx - bw, h * 0.5 - 11.0 + zip, bw, 22)
		if parla:
			for i in 3:
				Yazi.kutu(self, br.grow(2.0 + i * 3.0), Color(bk.r, bk.g, bk.b, 0.14), 11.0 + i * 3.0)
		else:   # v10a: sakin nabız halesi; 30 dk üstünde 2× hızlı (Bekleme.nabiz_sn)
			var per := Bekleme.nabiz_sn(maxf(yas_e, 0.0))
			var nz := 0.5 - 0.5 * cos(TAU * fmod(float(Time.get_ticks_msec()) / 1000.0, per) / per)
			Yazi.kutu(self, br.grow(3.0), Color(bk.r, bk.g, bk.b, 0.28 * nz), 14.0)
		Yazi.kutu(self, br, bk, 11.0)   # v8b renk dili: kehribar + kum saati
		var ink_k := Yazi.yazi_rengi(bk)
		Yazi.ikon(self, "kum", br.position + Vector2(12, 11), 5.0, ink_k)
		Yazi.yaz(self, t, br.position + Vector2(24, (22.0 - Yazi.yuk(12)) * 0.5), 12, ink_k, bk)
		rx = br.position.x - 10.0
	if _baglam_goster(it):   # v10a: küçük halka + "≈312k" (yalnız uyarı / devir)
		var bgd: Dictionary = it["baglam"]
		var bt := Bekleme.token_metni(int(bgd["token"]))
		var btw := Yazi.olc(bt, 12)
		Yazi.yaz(self, bt, Vector2(rx - btw, 7), 12, Bekleme.baglam_renk(bgd), zemin)
		Bekleme.halka_ciz(self, Vector2(rx - btw - 9.0, 7.0 + Yazi.yuk(12) * 0.5), 5.0, bgd, 2.0)
		rx = rx - btw - 24.0
	if not it.is_empty() and int(it.get("plan_total", 0)) > 0:
		var pt := "%d/%d" % [int(it["plan_done"]), int(it["plan_total"])]
		var pw := Yazi.olc(pt, 12)
		var bx := rx - pw - 6.0 - 48.0
		var br2 := Rect2(bx, 13, 48, 7)
		Yazi.kutu(self, br2, Color(1, 1, 1, 0.2), 3.5)
		var oran := float(it["plan_done"]) / float(it["plan_total"])
		if oran > 0.0:
			Yazi.kutu(self, Rect2(br2.position, Vector2(maxf(7.0, 48.0 * oran), 7.0)), Color(0.27, 0.78, 0.47), 3.5)
		Yazi.yaz(self, pt, Vector2(rx - pw, 7), 12, SOLUK, zemin)
	# kenar çizgisi (en üstte)
	_kutu_kose(self, Rect2(0, 0, g, h), Color(0, 0, 0, 0), KOSE, KOSE, Color(1, 1, 1, 0.55), 2)

func _grip_ve_plaza(grip: Color, bg: Color) -> void:
	var h := float(yuk)
	for cx_ in [9.0, 15.0]:
		for dy in [-8.0, 0.0, 8.0]:
			draw_circle(Vector2(cx_, h * 0.5 + dy), 1.6, grip)
	var r := plaza_r()
	var b := bg if not _plaza_hv else Color(0.2, 0.26, 0.45, 1.0)
	Yazi.kutu(self, r, b, 10.0, Color(1, 1, 1, 0.75) if _plaza_hv else Color(1, 1, 1, 0.4), 1.0)
	Yazi.ikon(self, "ev", r.position + Vector2(11, 10.5), 4.6, Color.WHITE, b)
	Yazi.yaz(self, Dil.t("Plaza"), r.position + Vector2(21, 1), 12, Color.WHITE, Color(0.1, 0.12, 0.2))

func _sakin_ciz() -> void:
	var x := 100.0
	var y := 7.0
	var kr := Color("e8dcc0")
	draw_rect(Rect2(x, y + 2, 11, 9), kr)
	draw_rect(Rect2(x + 11, y + 4, 3, 4), kr)
	draw_rect(Rect2(x + 12, y + 5, 1, 2), HAP)
	draw_rect(Rect2(x - 1, y + 11, 13, 2), kr)
	draw_line(Vector2(x + 3, y - 1), Vector2(x + 3, y + 1), Color(1, 1, 1, 0.6), 1.0)
	draw_line(Vector2(x + 7, y - 2), Vector2(x + 7, y + 1), Color(1, 1, 1, 0.6), 1.0)
	var t := Dil.t("Overtime sakin — 1 şirket, bekleyen yok") if sirket_say == 1 else Dil.t("Overtime sakin — %d şirket, bekleyen yok") % sirket_say
	if ekip_sn >= 0.0:   # v8: Puantaj verisi varsa mesai özeti
		t = Dil.t("Ofis sakin · bugün ekip ≈%s mesai yaptı") % Olaylar.sure_metni(ekip_sn)
	if token_satiri != "":   # v10.3
		t += " · " + token_satiri
	Yazi.yaz(self, t, Vector2(x + 24, (yuk - Yazi.yuk(13)) * 0.5), 13, Color("c9d2ea"), HAP, float(genislik) - x - 40.0)

## Sol blok metni: ŞİRKET ADI + "▶ N" (o şirketin çalışan oturum sayısı).
func _blok_ciz(c: Control) -> void:
	if _tam_mod():
		var kay := _kay1
		var yy := float(yuk)
		if kay < 1.0 and not _onc_item.is_empty():
			_blok_metin(c, _onc_item, -yy * kay * 0.6, _renk_eski)
			_blok_metin(c, guncel_is(), yy * (1.0 - kay) * 0.6, _renk_yeni)
		else:
			_blok_metin(c, guncel_is(), 0.0, _renk_yeni)

func _blok_metin(c: Control, it: Dictionary, oy: float, _renk: Color) -> void:
	if it.is_empty():
		return
	var rk := Yazi.sirket_renk(String(it["sirket"]))
	var rz := _rozet_of(it)
	if not rz.is_empty():
		rk = OlayGorsel.renk(String(rz["tur"]))
	var fl := _flash_renk()
	if fl.a > 0.0:
		rk = fl
	var ink := Yazi.yazi_rengi(rk)
	var ad := String(it["sirket"]).to_upper()
	Yazi.yaz(c, ad, Vector2(0, 5 + oy), 14, ink, rk, c.size.x)
	var durum := String(it["durum"])
	var cy := 27.0 + oy
	if not rz.is_empty():   # v8b: simge + kısa etiket ("⏳ BEKLİYOR" / "✓ BİTTİ") # dil: yok (yorum)
		Yazi.ikon(c, OlayGorsel.simge(String(rz["tur"])), Vector2(6, cy + 8), 4.8, ink, rk)
		var et_s := OlayGorsel.etiket(String(rz["tur"]))
		if String(rz["tur"]) == "bekliyor" and _yas_it(it) >= 60.0:
			et_s += " · " + Bekleme.yas_metni(_yas_it(it))   # v10a: BEKLİYOR · 14 dk
		Yazi.yaz(c, et_s, Vector2(18, cy), 12, ink, rk, c.size.x - 18.0)
		return
	Yazi.ikon(c, "play" if durum != "waiting" else "unlem", Vector2(5, cy + 8), 4.4, ink, rk)
	var n_txt := "%d" % int(it["n"]) if int(it["n"]) > 0 else ""
	if durum == "waiting":   # v10a: "bekliyor · 14 dk"
		n_txt = Dil.t("bekliyor") + (" · " + Bekleme.yas_metni(_yas_it(it)) if _yas_it(it) >= 60.0 else "")
	if n_txt != "":
		Yazi.yaz(c, n_txt, Vector2(15, cy), 12, ink, rk)

func _s1_ciz(c: Control) -> void:
	_marq_gerek = false
	if not _tam_mod():
		return
	c.size.x = maxf(_sag_kenar(guncel_is()) - _plan_gen(guncel_is()) - YAZI_X - 10.0, 40.0)
	var hh := c.size.y
	var kay := _kay1
	if kay < 1.0 and not _onc_item.is_empty():
		_s1_metin(c, _onc_item, -hh * kay)
		_s1_metin(c, guncel_is(), hh * (1.0 - kay))
	else:
		_s1_metin(c, guncel_is(), 0.0)

func _s1_metin(c: Control, it: Dictionary, oy: float) -> void:
	if it.is_empty():
		return
	var w := c.size.x
	var t := String(it["is"])
	var yol: Array = it.get("yol", [])
	var yil := 16.0 if (bool(it.get("direktor", false)) or (not yol.is_empty() and bool(it.get("yol_yildiz", false)))) else 0.0   # v10.1: ★ vektör (fontta yok)
	var yol_w := 0.0
	var yol_t := ""
	if not yol.is_empty():   # v10.2b: "★ → A Oynanış: " (ok vektör; fontta → yok)   # dil: yok
		for sg in yol:
			yol_w += OK_W + Yazi.olc(String(sg), 14)
		yol_t = ": "
		yol_w += Yazi.olc(yol_t, 14)
	var tw := Yazi.olc(t, 14) + yil + yol_w
	var imza_t := "%s|%s" % ["/".join(PackedStringArray(yol)), t]
	if imza_t != _m_metin:
		_m_metin = imza_t
		_m_t0 = Time.get_ticks_msec()
	var x := 0.0
	if tw > w:
		# KESİLMEZ: sığmazsa yavaşça sola kayar (30 px/sn, başta ve sonda 1,5 sn bekler, sonra başa döner)
		x = -marquee_ofs(tw - w, float(Time.get_ticks_msec() - _m_t0) / 1000.0)
		_marq_gerek = true
		_m_tasma = tw - w
	var zm := _sag_zemin()
	var fg := Yazi.yazi_rengi(zm) if _flash_renk().a > 0.0 else Color.WHITE
	if yil > 0.0:
		Yazi.ikon(c, "yildiz", Vector2(x + 6.0, 1 + oy + Yazi.yuk(14) * 0.5), 6.0, Color("f2c14e"), zm)
	x += yil
	for sg in yol:
		var my := 1 + oy + Yazi.yuk(14) * 0.5
		c.draw_polyline(PackedVector2Array([Vector2(x + 1.0, my), Vector2(x + OK_W - 3.0, my)]), fg, 1.6, true)
		c.draw_polyline(PackedVector2Array([Vector2(x + OK_W - 7.0, my - 3.5), Vector2(x + OK_W - 3.0, my), Vector2(x + OK_W - 7.0, my + 3.5)]), fg, 1.6, true)
		x += OK_W
		x += Yazi.yaz(c, String(sg), Vector2(x, 1 + oy), 14, fg, zm)
	if yol_t != "":
		x += Yazi.yaz(c, yol_t, Vector2(x, 1 + oy), 14, fg, zm)
	Yazi.yaz(c, t, Vector2(x, 1 + oy), 14, fg, zm)

## Kayma ofseti: taşma (px) ve geçen süre (sn) -> sola kayma (px).
static func marquee_ofs(tasma: float, t: float) -> float:
	var kayma_sn := tasma / MARQ_HIZ
	var devir := MARQ_BEKLE + kayma_sn + MARQ_BEKLE
	var f := fmod(t, devir)
	if f < MARQ_BEKLE:
		return 0.0
	return minf((f - MARQ_BEKLE) * MARQ_HIZ, tasma)

func _s2_ciz(c: Control) -> void:
	if not _tam_mod():
		return
	c.size.x = maxf(_sag_kenar(guncel_is()) - YAZI_X - 10.0 - _tok_pay() - _saglik_pay(), 40.0)
	var hh := c.size.y
	var kay := _kay2
	var yeni := satir2_metni()
	if kay < 1.0 and _onc_satir != "":
		_s2_metin(c, _onc_satir, "", -hh * kay)
		_s2_metin(c, yeni, String(_olay["tur"]) if not _olay.is_empty() else _tur_satir(), hh * (1.0 - kay))
	else:
		_s2_metin(c, yeni, String(_olay["tur"]) if not _olay.is_empty() else _tur_satir(), 0.0)

func _tur_satir() -> String:
	if haldir_aktif():
		return "haldir"
	var it := guncel_is()
	if it.is_empty():
		return ""
	var s: Array = it.get("satirlar", [])
	if s.is_empty():
		return ""
	return String(s[_sat2 % s.size()].get("tur", ""))

func _s2_metin(c: Control, metin: String, tur: String, oy: float) -> void:
	if metin == "":
		return
	var renk := SOLUK
	var x := 0.0
	var zemin := _sag_zemin()
	var flash := _flash_renk().a > 0.0
	if flash:   # yanıp sönme açık fazı: zemin olay rengi, yazı koyu
		renk = Yazi.yazi_rengi(zemin)
		Yazi.ikon(c, OlayGorsel.simge(tur) if tur in OlayGorsel.TURLER else "unlem", Vector2(6, 9 + oy), 4.6, renk)
		x = 16.0
	elif tur == "bekliyor" or tur == "izin":   # v8b renk dili: kehribar + kum saati
		renk = OlayGorsel.RENK_BEKLIYOR
		Yazi.ikon(c, "kum", Vector2(6, 9 + oy), 4.4, renk)
		x = 16.0
	elif tur == "baglam":   # v10a: bağlam devri: turuncu + ünlem
		renk = Bekleme.BAGLAM_DEVIR.lightened(0.25)
		Yazi.ikon(c, "unlem", Vector2(6, 9 + oy), 4.6, renk)
		x = 16.0
	elif tur == "takildi":
		renk = ALTIN
		Yazi.ikon(c, "unlem", Vector2(6, 9 + oy), 4.6, ALTIN)
		x = 16.0
	elif tur == "bitti":
		renk = OlayGorsel.RENK_BITTI
		Yazi.ikon(c, "tik", Vector2(6, 9 + oy), 4.6, renk)
		x = 16.0
	elif tur == "isci_bitti":
		renk = Color("8ee6b0")
		Yazi.ikon(c, "tik", Vector2(6, 9 + oy), 4.6, renk)
		x = 16.0
	elif tur == "gun_sonu" or tur == "rekor":   # v8b: mor + yıldız
		renk = OlayGorsel.RENK_OZET
		Yazi.ikon(c, "yildiz", Vector2(6, 9 + oy), 4.8, renk)
		x = 16.0
	elif tur == "haldir":   # v8: 🔥 simgesi
		renk = Color("ffc58a")
		Yazi.ikon(c, "alev", Vector2(6, 9 + oy), 5.0, Color("ff7a3a"))
		x = 16.0
	Yazi.yaz(c, metin, Vector2(x, 1 + oy), 12, renk, zemin, c.size.x - x)
