extends Control
## Seviye 2 — Şirket ofisi (v3): yüzen diorama (3B, şeffaf zemin) + tam çözünürlüklü 2B yazı + diorama altında yüzen özet kartları.
## Arayüz: kur(f) · veri_guncelle(f) · aktif(b) · saat_ayarla(h) · kaydir(dir) · hedef_at(p) · vurgula(h) · dugme_konum()
##         arsiv_acik_mi() · arsiv_kapat() · arsiv_degistir()
## Diorama ölçeği sabit (kişiler küçülmez); ada sayısı arttıkça zemin genişler.
## v9.2: arka duvarda şirket logosu (8-bit), ön-sağda şirket maketi (ek zemin; masaları itmez) + çalışan işçilerin maketi ziyareti.
##       Test: maket_bilgi() · maket_tik(adet) · konum_ihlalleri() · maket_zorla(tema) · ziyaret_hizli

const W := 420
const H := 660
const SAHNE_H := 372
const SHRINK := 1
const PITCH := 27.0
const YAW := 20.0
const PPU := 40.0
const DUV_H := 2.0
const KART_Y := 396.0
const KART_H := 84.0   ## v10a: 4. satır (işçi sayısı · arka plan etiketi · bağlam halkası)

const DURUM_SIRA := {"waiting": 0, "working": 1, "delegating": 2, "idle": 3}
const SLOTLAR := [
	{"p": Vector3(-0.6, 0, 0.4)},
	{"p": Vector3(0.6, 0, 0.4)},
	{"p": Vector3(-0.6, 0, 1.4)},
	{"p": Vector3(0.6, 0, 1.4)},
]
const LAYOUT := {
	1: {"fx": 5.2, "fz": 4.8, "ad": [Vector3(-0.2, 0, -0.1)]},
	2: {"fx": 7.0, "fz": 4.8, "ad": [Vector3(-1.6, 0, -0.1), Vector3(1.6, 0, -0.1)]},
	3: {"fx": 8.5, "fz": 4.8, "ad": [Vector3(-2.6, 0, -0.1), Vector3(0.0, 0, -0.1), Vector3(2.6, 0, -0.1)]},
	4: {"fx": 10.8, "fz": 4.8, "ad": [Vector3(-3.9, 0, -0.1), Vector3(-1.3, 0, -0.1), Vector3(1.3, 0, -0.1), Vector3(3.9, 0, -0.1)]},   # v10.2: direktör + 3
}

var saat := 14.0
var animasyon := true
var floor_d: Dictionary = {}
var sv: SubViewport
var kok: Node3D
var kamera: Camera3D
var _ovr: Control
var _n := 0
var _t := 0.0
var _fx := 8.0
var _fz := 7.0
var _ist: Array = []
var _kisiler: Array = []    # {node, mid, wid, balon, poz}
var _ada_hl := {}           # müdür id -> ada dörtgeni (ekran)
var _done: Array = []
var _satirlar: Array = []   # {r: Rect2, m}
var _arsiv_r := Rect2()
var _arsiv_acik := false
var _hl_mid := ""
var _hedef := {}
var _ada_ekran := {}
var _kat_key := ""
var _kur_gec := false
var kay := Kaydirici.new()
var _liste: Control
var _konumlar := {}         ## kat anahtarı (+":a" arşiv) -> kaydırma konumu
var _sessiz := false
const LISTE_R := Rect2(0, KART_Y, W, H - KART_Y)

## v8 B3: ofis yoğunluğu (sakin: yavaş nefes · yoğun: yazma ×1,6 + masada kupalar · haldır huldur: Pip koşar, müdür ayakta · gece: masa lambası + "z")
var seviye := "normal"   # etkin seviye (bu kat için)
var bina_seviye := "normal"   # bina genelinden gelen ham seviye
var gece_modu := false
var _nefes: Array = []      ## kanepe/kahve başındakiler (yalnız sakin'de nefes alır)
var _oa := {}               ## v8b: müdür olay animasyonu {mid: {tur, t0}} (bekliyor: el sallar, bitti: zıplar)
const OA_SN := 3.0

## v9.2: maket + logo + ziyaret
const LOGO_X := {1: -1.7, 2: 0.0, 3: -1.3, 4: -2.6}   ## arka duvarda logo x (müdür masaları arasındaki boşluklar)
const ZIYARET_HIZ := 1.15                    ## yürüme hızı (birim/sn)
const ZIYARET_MAX := 2                       ## aynı anda en çok kişi
var maket_acik := OS.get_environment("OFIS_MAKET") != "0"   ## OFIS_MAKET=0: maket + ziyaret kapalı (performans karşılaştırması)
var ziyaret_sayac := 0                        ## test: başlayan ziyaret sayısı
var ziyaret_en_cok := 0                       ## test: aynı anda en çok ziyaretçi
var maket_tema := ""
var maket_boyut := Vector2.ZERO
var maket_kok: Node3D                         ## maket düğümü (yoksa null)
var maket_pos := Vector3.ZERO                 ## ayak izi merkezi (zemin, kok koordinatı)
var ziyaret_hizli := false                    ## test: ziyaret aralığı 2-3 sn (OFIS_MAKET_ZIYARET=1 ile aynı)
var _mk_nok: Array = []                       ## [{pos: dünya Vector3, yaw: rad, rol}]
var _mk_x := 0.0
var _mk_z := 0.0
var _serit_x := 0.0                           ## maketin sol yan şeridi (ziyaretçi yolu)
var _ax0 := 0.0
var _kor_z := 0.0                             ## masaların önündeki koridor z'si (gidiş -0,1, dönüş +0,18)
var _zf := 0.0                                ## maket önü yatay şerit z'si (gidiş; dönüş +0,28)
var _ek_zemin := Rect2()                      ## ek zemin (x, z)
var _ziyaret: Array = []                      ## aktif ziyaretçiler {e, faz, yol, i, pos, kal, bekle, nok}
var _engeller: Array = []                     ## [{ad, r: Rect2 (x,z)}] masa/bar/kanepe/maket kutuları
var _son_zy_n := -1
var _mk_script = null
var _mk_denendi := false
var _mk_adlar: Array = []
var _direktor_id := ""                        ## v10.1b: bu katta direktör masasını alan müdür (en küçük sira, görünen ilk 3 içinde); yoksa ""
var balon_kaydi: Array = []                  ## v10.1: test — çizilen balon merkezleri {wid, m}
var dir_rect_son := Rect2()                  ## v10.1: test — direktörün ekran dikdörtgeni
var dir_tepe_son := Vector2.ZERO             ## v10.1: test — direktör baş noktası
var _dg_yol: Array = []                       ## kapıdan masaya yolluk noktaları (kok koordinatı, y=0)
var _dg: Dictionary = {}                      ## aktif giriş yürüyüşü {k, ke, yol, i, t, sure, uzun, orj, par}
var _dg_sayac := 0                            ## test: başlayan giriş sayısı
var _dg_durum := "yok"                        ## test: yok | yuruyor | masada
const DG_SURE := 2.0                          ## giriş yürüyüşü süresi (sn)
var logo_bilgi := {}                          ## {tur, kaynak, rect: Rect2 (ekran)}
var _logo_node: MeshInstance3D
var _plaka_rect := Rect2()                    ## son çizilen başlık plakaları (ekran)
var og: OlayGorsel = null                    ## v10.7: olay anı durumu (uygulama verir); bekleyen kartın çerçevesi yanıp söner

func _init() -> void:
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _hazirla() -> void:
	if sv:
		return
	var c := SubViewportContainer.new()
	c.stretch = true
	c.stretch_shrink = SHRINK
	c.size = Vector2(W, SAHNE_H)
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	sv = SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.size = Vector2i(W / SHRINK, SAHNE_H / SHRINK)
	sv.msaa_3d = Viewport.MSAA_2X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	c.add_child(sv)
	kok = Node3D.new()
	sv.add_child(kok)
	kamera = Camera3D.new()
	kamera.projection = Camera3D.PROJECTION_ORTHOGONAL
	kamera.far = 300.0
	sv.add_child(kamera)
	_ovr = Control.new()
	_ovr.size = Vector2(W, H)
	_ovr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ovr.draw.connect(_ciz)
	add_child(_ovr)
	_liste = Control.new()
	_liste.position = LISTE_R.position
	_liste.size = LISTE_R.size
	_liste.clip_contents = true
	_liste.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_liste.draw.connect(_liste_ciz)
	add_child(_liste)
	kay.degisti = _kay_degisti

func kur(f: Dictionary) -> void:
	_hazirla()
	if String(f.get("key", "")) != _kat_key:
		_arsiv_acik = false
		_dg_sayac = 0   # v10.1b: giriş sayacı kat başına
		_kat_key = String(f.get("key", ""))
	_ayar_surum = AyarKaynak.surum
	floor_d = f
	seviye = _etkin_seviye() if not floor_d.is_empty() else seviye
	_hl_mid = ""
	_hedef = {}
	_konum_yukle()
	_kur_sahne()

func _konum_anahtari() -> String:
	return _kat_key + (":a" if _arsiv_acik else "")

func _kay_degisti() -> void:
	if _sessiz:
		return
	_konumlar[_konum_anahtari()] = kay.ofs
	if _liste:
		_liste.queue_redraw()

## Kaydırma konumu kat anahtarına bağlıdır (sıra değişse de aynı katın konumu korunur).
func _konum_yukle() -> void:
	_sessiz = true   # eski katın konumu yeni anahtara sızmasın
	kay.ofs = 0.0
	_satirlari_hesapla()
	_sessiz = false
	kay.ofs = float(_konumlar.get(_konum_anahtari(), 0.0))
	_satirlari_hesapla()

## Yapı değişmediyse: yalnız veriyi ve balonları tazeler (sahne yeniden kurulmaz).
func veri_guncelle(f: Dictionary) -> void:
	floor_d = f
	var yeni_sev := _etkin_seviye()
	if yeni_sev != seviye:
		seviye = yeni_sev
		if sv != null:
			_kur_sahne()
	for e in _kisiler:
		if String(e["wid"]) != "" and e["balon"] != "z":
			var w := _isci_bul(String(e["wid"]))
			if not w.is_empty():
				e["balon"] = Modeller.arac_ikonu(String(w.get("last_tool", "")))
		elif String(e["wid"]) == "" and e["balon"] in ["", "skill"]:
			var md_m := _mudur_bul(String(e["mid"]))
			if not md_m.is_empty() and String(md_m.get("state", "")) == "working":
				e["balon"] = "skill" if OturumAdaptor.arac_norm(String(md_m.get("last_tool", ""))) == "Skill" else ""
	if _ovr:
		_ovr.queue_redraw()

func saat_ayarla(h: float) -> void:
	saat = h

func kaydir(dir: int) -> void:
	kay.tekerlek(dir)

## v8: seviye ya da gece değişince diorama yeniden kurulur (poz, kupa, lamba, balon değişir).
## Katta working/delegating kişi (müdür ya da işçi) yoksa yoğun/haldır bu kat için "sakin" sayılır.
func _etkin_seviye() -> String:
	if bina_seviye == "yogun" or bina_seviye == "haldir":
		var s := Detay.kat_sayilari(floor_d)
		if int(s["calisan"]) == 0:
			return "sakin"
	return bina_seviye

func yogunluk_ver(sev: String, gece: bool) -> void:
	bina_seviye = sev
	var yeni := _etkin_seviye()
	var degisti := yeni != seviye or gece != gece_modu
	seviye = yeni
	gece_modu = gece
	if degisti and sv != null and not floor_d.is_empty():
		_kur_sahne()
	elif _ovr:
		_ovr.queue_redraw()

func kare_ciz() -> void:
	if sv and visible:
		sv.render_target_update_mode = SubViewport.UPDATE_ONCE

func aktif(b: bool) -> void:
	visible = b
	animasyon = b
	if sv:
		sv.render_target_update_mode = SubViewport.UPDATE_ONCE if b else SubViewport.UPDATE_DISABLED

## v9.6: ayar (renk/logo/tema) değişince diorama yeniden kurulur (eski düğümler _temizle ile serbest bırakılır).
var _ayar_surum := -1

func yeniden_kur() -> void:
	_ayar_surum = AyarKaynak.surum
	if sv != null and not floor_d.is_empty():
		_kur_sahne()

func _process(delta: float) -> void:
	if _ayar_surum != AyarKaynak.surum:
		if _ayar_surum >= 0:
			yeniden_kur()
		_ayar_surum = AyarKaynak.surum
	if not animasyon or sv == null:
		return
	if not _dg.is_empty():   # v10.1b: yalnız giriş yürüyüşü sırasında (≈2 sn) ek adım
		_dg["adim_t"] = float(_dg["adim_t"]) + delta
		if float(_dg["adim_t"]) >= 0.07:
			var dt := float(_dg["adim_t"])
			_dg["adim_t"] = 0.0
			_dg_adim(dt)
	_t += delta
	if _t >= 0.2:
		_t = 0.0
		ilerle(_n + 1)

func ilerle(n: int) -> void:
	_n = n
	var nn := n
	match seviye:
		"yogun": nn = int(n * 1.6)
		"haldir": nn = n * 2
		"sakin": nn = n / 3
	for s in _ist:
		Modeller.kare(s["k"], nn)
		if seviye == "sakin":
			Modeller.nefes(s["k"], n)
		if bool(s.get("kos", false)):
			_kos(s["k"], n)
		var d: String = s["durum"]
		if d == "calisiyor":
			Modeller.ekran_ayarla(s["masa"], true, n / 3)
		elif d == "bekle":
			Modeller.ekran_ayarla(s["masa"], true, 0)
		else:
			Modeller.ekran_ayarla(s["masa"], false)
	if seviye == "sakin":
		for k in _nefes:
			Modeller.nefes(k, n)
	_olay_animasyonu()
	if n != _son_zy_n:
		_son_zy_n = n
		_maket_tik(n)
	kare_ciz()
	if _ovr:
		_ovr.queue_redraw()

func dugme_konum() -> Vector2:
	return Vector2(W - 104.0, 10.0)

## Haldır huldur: Pip masalar arasında koşar (grup yerel koordinatı: masanın önündeki koridor, x ekseninde gidip gelir).
func _kos(k: Node3D, n: int) -> void:
	var f := float(n) * 0.3
	k.position = Vector3(1.3 * sin(f), 0.05 * absf(sin(f * 4.0)), 0.55)
	k.rotation_degrees.y = 90.0 if cos(f) >= 0.0 else -90.0

# ---------------------------------------------------------------- sahne
func _temizle() -> void:
	for c in kok.get_children():
		kok.remove_child(c)
		c.free()
	_ist.clear()
	_kisiler.clear()
	_nefes.clear()
	_ada_hl.clear()
	_ada_ekran.clear()
	_done.clear()
	_ziyaret.clear()
	_engeller.clear()
	_dg.clear()
	_dg_yol = []
	_direktor_id = ""
	_dg_durum = "yok"
	_mk_nok = []
	maket_kok = null
	_logo_node = null
	logo_bilgi = {}

## Durum sırası; bekleyenler arasında en uzun bekleyen önce (v10a).
static func _sira_kucuk(a: Dictionary, b: Dictionary) -> bool:
	var sa: int = DURUM_SIRA.get(a.get("state", ""), 9)
	var sb: int = DURUM_SIRA.get(b.get("state", ""), 9)
	if sa != sb:
		return sa < sb
	if sa == 0:
		return Bekleme.yas_sn(a) > Bekleme.yas_sn(b)
	return false

## v10.2: rütbe önce (direktör -> şeritler harf sırasıyla -> diğerleri), sonra durum sırası.
static func _rutbe_no(m: Dictionary) -> int:
	var r := String(m.get("rutbe", ""))
	if r == "direktor" or bool(m.get("direktor", false)):
		return 0
	return 1 if r == "serit" else 2

static func _rutbe_kucuk(a: Dictionary, b: Dictionary) -> bool:
	var ra := _rutbe_no(a)
	var rb := _rutbe_no(b)
	if ra != rb:
		return ra < rb
	if ra == 1:
		var ha := String(a.get("serit_harf", ""))
		var hb := String(b.get("serit_harf", ""))
		if ha != hb:
			return ha < hb
	return _sira_kucuk(a, b)

## Etkin = away değil ve zincirde arşive katlanmamış.
func _etkin() -> Array:
	var yon: Array = []
	var simdi := Bekleme.simdi()
	for m in floor_d.get("managers", []):
		if m.get("state", "") != "away" and not Zincir.arsivde_mi(m, simdi):
			yon.append(m)
	yon.sort_custom(_rutbe_kucuk)
	return yon

## Diorama ilk 3 etkin oturumu gösterir; katta direktör varsa 4 (direktör + 3); hepsi alttaki listede.
func _gorunen() -> Array:
	var e := _etkin()
	return e.slice(0, 4 if (not e.is_empty() and _rutbe_no(e[0]) == 0) else 3)

func _arsivdekiler() -> Array:
	var away: Array = []
	var simdi := Bekleme.simdi()
	for m in floor_d.get("managers", []):
		if m.get("state", "") == "away" or Zincir.arsivde_mi(m, simdi):
			away.append(m)
	return away

func _kur_sahne() -> void:
	_temizle()
	Modeller.gece_karart = 0.0
	var yon := _gorunen()
	var lay: Dictionary = LAYOUT[clampi(maxi(yon.size(), 1), 1, 4)]
	_fx = lay["fx"]
	_fz = lay["fz"]
	var sirket := Modeller.sirket_renk(floor_d.get("name", "?"), [])
	kamera.size = float(SAHNE_H) / PPU
	var bas := Basis.from_euler(Vector3(-deg_to_rad(PITCH), deg_to_rad(YAW), 0.0))
	kamera.transform = Transform3D(bas, Vector3(0, 0.55, 0.3) + bas.z * 60.0)
	_maket_plan()
	_zemin_ve_duvarlar(sirket)
	_dekor(sirket)
	_adalar(sirket, yon, lay)
	_kafeterya()
	_maket_kur(sirket)
	_logo_kur(yon.size())
	_engelleri_hesapla(yon)
	_hesapla()
	ilerle(_n)

func _zemin_ve_duvarlar(sirket: Color) -> void:
	var P := Modeller
	var fx := _fx
	var fz := _fz
	# yüzen diorama: beton kenar + alt kütle
	P.p(kok, "b", Vector3(fx - 1.2, 0.7, fz - 1.2), Vector3(0, -0.92, 0), Color("6b7280"))
	P.p(kok, "b", Vector3(fx + 0.5, 0.36, fz + 0.5), Vector3(0, -0.22, 0), Color("c9ced6"))
	P.p(kok, "b", Vector3(fx + 0.62, 0.06, fz + 0.62), Vector3(0, -0.02, 0), Color("e9ecf1"))
	P.p(kok, "b", Vector3(fx, 0.02, fz), Vector3(0, 0.01, 0), Color("e6dccb"), {"tile": 0.9})
	if maket_tema != "":   # v9.2: maket için ek zeminin altı + tabanı (ön-sağ)
		var ek := _ek_zemin
		var cx := ek.position.x + ek.size.x / 2.0
		var cz := ek.position.y + ek.size.y / 2.0
		P.p(kok, "b", Vector3(ek.size.x - 0.6, 0.7, ek.size.y - 0.6), Vector3(cx, -0.92, cz), Color("6b7280"))
		P.p(kok, "b", Vector3(ek.size.x + 0.25, 0.36, ek.size.y + 0.25), Vector3(cx + 0.125, -0.22, cz + 0.125), Color("c9ced6"))
		P.p(kok, "b", Vector3(ek.size.x + 0.31, 0.06, ek.size.y + 0.31), Vector3(cx + 0.155, -0.02, cz + 0.155), Color("e9ecf1"))
		P.p(kok, "b", Vector3(ek.size.x, 0.02, ek.size.y), Vector3(cx, 0.01, cz), Color("e6dccb"), {"tile": 0.9})
	var dh := DUV_H
	P.p(kok, "b", Vector3(0.14, dh, fz + 0.14), Vector3(-fx / 2.0 - 0.07, dh / 2.0, 0), Color("eceff4"))
	P.p(kok, "b", Vector3(0.16, 0.22, fz + 0.14), Vector3(-fx / 2.0 - 0.07, 1.25, 0), sirket)
	P.p(kok, "b", Vector3(0.18, 0.08, fz + 0.16), Vector3(-fx / 2.0 - 0.07, dh, 0), Color("b9c0cc"))
	var bz := -fz / 2.0 - 0.07
	P.p(kok, "b", Vector3(fx + 0.14, 0.4, 0.14), Vector3(0, 0.2, bz), Color("eceff4"))
	P.p(kok, "b", Vector3(fx + 0.14, dh - 0.4, 0.05), Vector3(0, 0.4 + (dh - 0.4) / 2.0, bz), Color(0.6, 0.88, 0.95, 0.14))
	P.p(kok, "b", Vector3(fx + 0.16, 0.08, 0.16), Vector3(0, dh, bz), Color("b9c0cc"))
	for i in 9:
		if i > 0 and i < 8 and fx < 6.0 and i % 2 == 1:
			continue
		P.p(kok, "b", Vector3(0.07, dh - 0.4, 0.07), Vector3(-fx / 2.0 + fx * i / 8.0, 0.4 + (dh - 0.4) / 2.0, bz), Color("b9c0cc"))

func _dekor(sirket: Color) -> void:
	var P := Modeller
	var fx := _fx
	var fz := _fz
	var a := P.asansor_kapisi()
	a.position = Vector3(-fx / 2.0 + 0.04, 0, fz * 0.3)
	a.rotation_degrees.y = 90
	kok.add_child(a)
	var pl := [Vector3(-fx / 2.0 + 0.5, 0, fz / 2.0 - 0.5), Vector3(fx / 2.0 - 0.5, 0, fz / 2.0 - 0.5), Vector3(-fx / 2.0 + 0.5, 0, -fz / 2.0 + 0.6)]
	for pos in pl:
		var b := P.bitki(0.72, Color("f0f1f4"))
		b.position = pos
		kok.add_child(b)

func _adalar(sirket: Color, yon: Array, lay: Dictionary) -> void:
	var P := Modeller
	_direktor_id = ""
	var en_kucuk := 1000000
	for dm in yon:   # v10.1b: yalnız ilk Fable müdür (en küçük sıra) direktör masasını alır
		if bool(dm.get("direktor", false)) and int(dm.get("sira", 999)) < en_kucuk:
			en_kucuk = int(dm.get("sira", 999))
			_direktor_id = String(dm.get("id", ""))
	for i in yon.size():
		var m: Dictionary = yon[i]
		var ap: Vector3 = lay["ad"][i]
		var isl := P.grup(kok, ap, 0.0)
		isl.scale = Vector3.ONE * 1.15
		var rg := P.hali(2.4, 3.3, sirket.lerp(Color("e6dccb"), 0.62).lightened(0.04 * i))
		rg.position = Vector3(0, 0, 0.25)
		isl.add_child(rg)
		_ada_hl[String(m.get("id", ""))] = isl
		var dir_mi := _direktor_id != "" and String(m.get("id", "")) == _direktor_id
		_masa_engeli(ap, Vector3(0, 0, -1.2), 1.32 * (1.4 if dir_mi else 1.0), "mudur")
		_yonetici(isl, m, dir_mi)
		if dir_mi:
			_direktor_hali(ap)
		var masalar := 0
		for w in m.get("workers", []):
			if w.get("state", "") == "done":
				_done.append({"w": w, "mid": String(m.get("id", ""))})
				continue
			if masalar >= 4:
				continue
			var s: Dictionary = SLOTLAR[masalar]
			masalar += 1
			_masa_engeli(ap, s["p"], 1.04, "isci")
			_isci(isl, m, w, s["p"])

func _istasyon(par: Node3D, rol: String, tohum: int, poz: String, model: String, pos: Vector3, yaw: float, direktor := false, provider: String = "") -> Dictionary:
	var g := Modeller.grup(par, pos, yaw)
	var masa: Node3D = Modeller.direktor_masasi(gece_modu) if direktor else Modeller.masa_takimi(rol, 1.15 if rol == "mudur" else 0.9, provider)
	g.add_child(masa)
	if seviye == "yogun" or seviye == "haldir":
		_kupalar(masa, 2 if seviye == "yogun" else 4)   # masada kupa birikir
	if gece_modu and not direktor:
		_lamba(masa)
	var k := Modeller.kisi(rol, tohum, poz, model, provider)
	k.position = Vector3(0, 0, -0.36)
	g.add_child(k)
	return {"g": g, "k": k, "masa": masa}

## Masada biriken kahve kupaları (yoğun 2, haldır huldur 4).
func _kupalar(masa: Node3D, adet: int) -> void:
	for i in adet:
		var x := -0.40 + 0.075 * float(i)
		var z := -0.17 + (0.05 if i % 2 == 1 else 0.0)
		Modeller.p(masa, "c", Vector3(0.036, 0.07, 0), Vector3(x, 0.355, z), Color("f4f6fa"))
		Modeller.p(masa, "c", Vector3(0.03, 0.01, 0), Vector3(x, 0.39, z), Color("5a3a28"))

## Gece: masa lambası (parlayan abajur).
func _lamba(masa: Node3D) -> void:
	Modeller.p(masa, "c", Vector3(0.012, 0.15, 0), Vector3(0.40, 0.395, 0.08), Color("2a2e38"))
	Modeller.p(masa, "s", Vector3(0.055, 0, 0), Vector3(0.40, 0.5, 0.08), Color("ffd27a"), {"glow": 1.0})

func _yonetici(isl: Node3D, m: Dictionary, direktor := false) -> void:
	var st: String = m.get("state", "idle")
	var tohum := Modeller.tohum_of(str(m.get("kisi_ad", m.get("ad", m.get("id", "")))))
	var poz := "otur_yaz"
	var durum := "calisiyor"
	var balon := ""
	if st == "waiting":
		poz = "yaslan"
		durum = "bekle"
		balon = "!"
	elif st == "idle":
		poz = "yaslan"
		durum = "bos"
		if gece_modu:
			balon = "z"
	elif st == "working":
		if seviye == "haldir":
			poz = "ayakta_izle"   # haldır huldur: müdür ayakta durur
		if OturumAdaptor.arac_norm(String(m.get("last_tool", ""))) == "Skill":
			balon = "skill"
	elif st == "delegating":
		poz = "ayakta_izle"
		durum = "bos"
		balon = "…"
	var s := _istasyon(isl, "mudur", tohum, poz, String(m.get("model", "")), Vector3(0, 0, -1.2), 0.0, direktor, String(m.get("provider", "claude")))
	var k: Node3D = s["k"]
	var ke := {"node": k, "mid": String(m.get("id", "")), "wid": "", "balon": balon, "poz": "ayakta" if poz == "ayakta_izle" else "otur"}
	_ist.append({"k": k, "masa": s["masa"], "durum": durum, "mid": String(m.get("id", "")), "mudur": true, "g": s["g"], "ke": ke, "direktor": direktor})
	_kisiler.append(ke)

## v10.1b: kapıdan (asansör) direktör masasına ince mor halı yolluk. Yol: kapı -> alt koridor (z fz/2-0,15) -> adanın orta koridoru -> masanın önü.
## _dg_yol: kapıdan masaya yürüyüş noktaları (kok koordinatı); son iki nokta masanın yanından dolanıp koltuğa oturur.
func _direktor_hali(ap: Vector3) -> void:
	var xs := -_fx / 2.0 + 0.2
	var zk := _fz / 2.0 - 0.15
	var ix := ap.x
	var masa_on := ap.z - 1.2 * 1.15 + 0.3 * 1.15 + 0.08   # masa ön kenarı (+ pay)
	var hali_nok: Array = [Vector3(xs, 0, _fz * 0.3), Vector3(xs, 0, zk), Vector3(ix, 0, zk), Vector3(ix, 0, masa_on)]
	var hl := Modeller.hali_yolu(hali_nok, 0.24, Color("7a4fd6"))
	kok.add_child(hl)
	var koltuk_z := ap.z + (-1.2 - 0.36) * 1.15
	var yan := ix + (-1.0 if ix > 1.0 else 1.0) * (0.85 * 1.15 + 0.2)   # masanın yarı genişliği + pay; bara değil boş yana dolanır
	_dg_yol = [hali_nok[0], hali_nok[1], hali_nok[2], hali_nok[3], Vector3(yan, 0, masa_on), Vector3(yan, 0, koltuk_z), Vector3(ix, 0, koltuk_z)]
	_dg_yol = _yol_temizle(_dg_yol)

## v10.1b: giriş anı. Bu müdür bu ofisin direktörüyse (ve ofis görünür/animasyon açıksa) kapıdan masasına ~2 sn yürür, sonra normal pozuna döner.
## Dönüş: yürüyüş başladı mı. Direktör değilse / yürüyüş sürüyorsa / ofis ekranda değilse false.
func direktor_giris(mid: String) -> bool:
	if _direktor_id == "" or mid != _direktor_id or not _dg.is_empty() or not animasyon or sv == null or _dg_yol.size() < 2:
		return false
	var e: Dictionary = {}
	for s in _ist:
		if String(s.get("mid", "")) == mid and bool(s.get("mudur", false)):
			e = s
	if e.is_empty():
		return false
	var k: Node3D = e["k"]
	var g: Node3D = e["g"]
	var uzun := 0.0
	for i in range(1, _dg_yol.size()):
		uzun += (_dg_yol[i] as Vector3).distance_to(_dg_yol[i - 1])
	var orj := {"pos": k.position, "rot": k.rotation, "scale": k.scale, "poz": String(k.get_meta("poz"))}
	k.reparent(kok, true)
	_ayakta(k)
	k.position = _dg_yol[0]
	k.rotation = Vector3.ZERO
	_dg = {"k": k, "ke": e["ke"], "yol": _dg_yol.duplicate(), "i": 1, "t": 0.0, "sure": DG_SURE, "uzun": uzun, "orj": orj, "par": g, "adim_t": 0.0}
	_dg_sayac += 1
	_dg_durum = "yuruyor"
	_kisi_rect(e["ke"])
	kare_ciz()
	return true

## Yürüme dışında çalışmaz (yalnız _dg doluyken _process'ten çağrılır).
func _dg_adim(delta: float) -> void:
	var k: Node3D = _dg["k"]
	if not is_instance_valid(k):
		_dg.clear()
		_dg_durum = "yok"
		return
	_dg["t"] = float(_dg["t"]) + delta
	var hiz := float(_dg["uzun"]) / float(_dg["sure"])
	var kalan := hiz * delta
	var yol: Array = _dg["yol"]
	var i: int = _dg["i"]
	while kalan > 0.0 and i < yol.size():
		var hedef: Vector3 = yol[i]
		var d := hedef - k.position
		d.y = 0.0
		var l := d.length()
		if l > 0.001:
			k.rotation.y = atan2(d.x, d.z)
		if l <= kalan:
			k.position = hedef
			kalan -= l
			i += 1
		else:
			k.position += d.normalized() * kalan
			kalan = 0.0
	_dg["i"] = i
	_yuru(k, int(float(_dg["t"]) * 9.0))
	_kisi_rect(_dg["ke"])
	if i >= yol.size():
		_dg_bitir()
	else:
		kare_ciz()
		if _ovr:
			_ovr.queue_redraw()

func _dg_bitir() -> void:
	var o: Dictionary = _dg["orj"]
	var k: Node3D = _dg["k"]
	k.reparent(_dg["par"] as Node, false)
	k.position = o["pos"]
	k.rotation = o["rot"]
	k.scale = o["scale"]
	var p: Dictionary = k.get_meta("p")
	for i in 2:
		(p["sh"][i] as Node3D).rotation_degrees = Vector3.ZERO
		(p["el"][i] as Node3D).rotation_degrees = Vector3.ZERO
	Modeller._poz(k, String(o["poz"]))
	k.set_meta("poz", String(o["poz"]))
	_kisi_rect(_dg["ke"])
	_dg.clear()
	_dg_durum = "masada"
	kare_ciz()
	if _ovr:
		_ovr.queue_redraw()

## Test kancası: son giriş durumu.
func direktor_giris_bilgi() -> Dictionary:
	var kp := Vector3.ZERO
	for s in _ist:
		if bool(s.get("direktor", false)) and is_instance_valid(s["k"]):
			kp = (s["k"] as Node3D).global_position
	var kok_pos := kp
	return {"direktor": _direktor_id, "durum": _dg_durum, "sayac": _dg_sayac, "yuruyor": not _dg.is_empty(),
		"yol": _dg_yol.duplicate(), "kisi": kok_pos, "gecen": float(_dg.get("t", 0.0)), "masa_var": kok.find_child("DirektorMasasi", true, false) != null,
		"hali_var": kok.find_child("DirektorHali", true, false) != null}

func _isci(isl: Node3D, m: Dictionary, w: Dictionary, pos: Vector3) -> void:
	var rol: String = Sprites.rol_of(w.get("type", ""))
	var tohum := Modeller.tohum_of(str(w.get("ad", w.get("id", ""))))
	var stale: bool = w.get("state", "") == "stale"
	var kos: bool = seviye == "haldir" and rol == "tarayici" and not stale   # Pip (tarayıcı) haldır huldurda koşar
	var s := _istasyon(isl, rol, tohum, "uyukla" if stale else ("ayakta" if kos else "otur_yaz"), w.get("model", ""), pos, 0.0, false, String(w.get("provider", m.get("provider", "claude"))))
	var ke := {"node": s["k"], "mid": String(m.get("id", "")), "wid": String(w.get("id", "")),
			"balon": "z" if stale else Modeller.arac_ikonu(String(w.get("last_tool", ""))), "poz": "otur"}
	_ist.append({"k": s["k"], "masa": s["masa"], "durum": "uyuyor" if stale else "calisiyor", "kos": kos,
			"isci": true, "wid": String(w.get("id", "")), "rol": rol, "isl": isl, "g": s["g"], "ke": ke, "stale": stale, "zy_t": _zy_aralik(true)})
	_kisiler.append(ke)

func _kafeterya() -> void:
	var P := Modeller
	var fx := _fx
	var fz := _fz
	var bl := 1.7
	var bx := fx / 2.0 - 0.3 - bl / 2.0
	var bar := P.kahve_bar(bl)
	bar.position = Vector3(bx, 0, -fz / 2.0 + 0.5)
	kok.add_child(bar)
	var sofa := P.kanepe(1.4, Color("4d7f8e"))
	sofa.position = Vector3(fx / 2.0 - 0.5, 0, fz / 2.0 - 1.4)
	sofa.rotation_degrees.y = -90
	kok.add_child(sofa)
	var bar_n := 0
	var kanepe_n := 0
	for i in mini(_done.size(), 4):
		var w: Dictionary = _done[i]["w"]
		var rol: String = Sprites.rol_of(w.get("type", ""))
		var tohum := Modeller.tohum_of(str(w.get("ad", w.get("id", ""))))
		var k: Node3D
		var wprov := String(w.get("provider", ""))
		if i % 2 == 1 and kanepe_n < 2:
			k = Modeller.kisi(rol, tohum, "kanepe_kupa", w.get("model", ""), wprov)
			k.position = Vector3(-0.4 + 0.8 * kanepe_n, 0.04, 0.02)
			sofa.add_child(k)
			kanepe_n += 1
		else:
			k = Modeller.kisi(rol, tohum, "ayakta_kupa", w.get("model", ""), wprov)
			k.position = Vector3(bx - 0.55 + 0.7 * bar_n, 0, -fz / 2.0 + 1.2)
			k.rotation_degrees.y = 12.0 + (8.0 if bar_n % 2 == 0 else -6.0)
			kok.add_child(k)
			bar_n += 1
		_nefes.append(k)
		_kisiler.append({"node": k, "mid": _done[i]["mid"], "wid": String(w.get("id", "")), "balon": "z" if (gece_modu and i == 0) else "", "poz": "ayakta"})   # gece: yalnız bir boştaki kişide "z"

func _ap(v: Vector3) -> Vector2:
	return kamera.unproject_position(v) * float(SHRINK)

func _hesapla() -> void:
	_ada_ekran.clear()
	for id in _ada_hl:
		var isl: Node3D = _ada_hl[id]
		var o := isl.position
		var pts := PackedVector2Array()
		for q in [Vector3(-1.25, 0.02, -1.6), Vector3(1.25, 0.02, -1.6), Vector3(1.25, 0.02, 2.0), Vector3(-1.25, 0.02, 2.0)]:
			pts.append(_ap(isl.to_global(q)))
		_ada_ekran[id] = pts
	for e in _kisiler:
		_kisi_rect(e)

func _kisi_rect(e: Dictionary) -> void:
	var k: Node3D = e["node"]
	var sc := k.global_transform.basis.get_scale().x
	var ayak := _ap(k.global_position)
	var tepe := _ap(k.global_position + Vector3(0, 1.2 * sc, 0))
	e["rect"] = Rect2(ayak.x - 14.0 * sc, tepe.y - 3.0, 28.0 * sc, maxf(ayak.y - tepe.y + 8.0, 32.0))
	e["tepe"] = _ap(k.global_position + Vector3(0, (1.25 if e["poz"] == "otur" else 1.35) * sc, 0))

# ---------------------------------------------------------------- fare
func _isci_bul(wid: String) -> Dictionary:
	for m in floor_d.get("managers", []):
		for w in m.get("workers", []):
			if String(w.get("id", "")) == wid:
				return w
	return {}

func _mudur_bul(mid: String) -> Dictionary:
	for m in floor_d.get("managers", []):
		if String(m.get("id", "")) == mid:
			return m
	return {}

func hedef_at(p: Vector2) -> Dictionary:
	if _arsiv_r.has_point(p):
		return {"tip": "arsiv", "kimlik": "arsiv"}
	_satirlari_hesapla()
	if LISTE_R.has_point(p):
		for s in _satirlar:
			if (s["r"] as Rect2).has_point(p):
				return {"tip": "kart", "mid": String(s["m"].get("id", "")), "kimlik": "kart:" + String(s["m"].get("id", "")), "nokta": (s["r"] as Rect2).position}
		return {}
	if p.y > SAHNE_H or kamera == null:
		return {}
	var best := {}
	var best_y := -1e9
	for e in _kisiler:
		var r: Rect2 = e["rect"]
		if r.has_point(p) and r.end.y > best_y:
			best_y = r.end.y
			best = {"tip": "kisi", "mid": e["mid"], "wid": e["wid"], "kimlik": "k:%s:%s" % [e["mid"], e["wid"]], "nokta": Vector2(r.get_center().x, r.position.y), "rect": r}
	return best

func vurgula(h: Dictionary) -> void:
	_hedef = h
	var mid := ""
	if String(h.get("tip", "")) in ["kisi", "kart"]:
		mid = String(h.get("mid", ""))
	_hl_mid = mid
	if _ovr:
		_ovr.queue_redraw()


func arsiv_degistir() -> void:
	_konumlar[_konum_anahtari()] = kay.ofs
	_arsiv_acik = not _arsiv_acik
	_konum_yukle()
	_ovr.queue_redraw()

func arsiv_kapat() -> void:
	if _arsiv_acik:
		_konumlar[_konum_anahtari()] = kay.ofs
		_arsiv_acik = false
		_konum_yukle()
		_ovr.queue_redraw()

func arsiv_acik_mi() -> bool:
	return _arsiv_acik

# ---------------------------------------------------------------- 2B katman
func _balon(c: CanvasItem, tip: String, m: Vector2) -> void:
	var zip := -3.0 if (_n / 2) % 2 == 0 else 0.0
	m.y += zip if tip == "!" else 0.0
	if tip == "!" or tip == "…" or tip == "z":
		var d := "waiting" if tip == "!" else ("delegating" if tip == "…" else "stale")
		var dd := Yazi.durum(d)
		var bg: Color = dd["renk"]
		Yazi.kutu(c, Rect2(m - Vector2(11, 11), Vector2(22, 22)), bg, 7.0, Color(0.1, 0.1, 0.15, 0.9), 1.5)
		Yazi.ikon(c, String(dd["ikon"]), m, 6.0, Yazi.yazi_rengi(bg), bg)
	else:
		var tex: Texture2D = Modeller._balon_tex(tip)
		var s := tex.get_size() * 2.0
		Yazi.kutu(c, Rect2(m - Vector2(13, 13), Vector2(26, 26)), Color("f4f6fa"), 7.0, Color(0.1, 0.1, 0.15, 0.9), 1.5)
		c.draw_texture_rect(tex, Rect2(m - s * 0.5, s), false)

## v10.1: direktörün başını örten işçi balonu için yer: önce sağ, sonra sol, sonra yukarı; kimsenin baş bölgesine binmeyen ilk aday.
func _balon_yer(e: Dictionary, t: Vector2, dir_r: Rect2) -> Vector2:
	var adaylar := [Vector2(dir_r.end.x + 14.0, t.y + 2.0), Vector2(dir_r.position.x - 14.0, t.y + 2.0), Vector2(t.x, dir_r.position.y - 16.0)]
	if t.x < dir_r.get_center().x:
		adaylar = [adaylar[1], adaylar[0], adaylar[2]]
	for a in adaylar:
		var br := Rect2(a - Vector2(13, 13), Vector2(26, 26))
		var temiz := true
		for o in _kisiler:
			if o == e or not o.has("rect"):
				continue
			var r: Rect2 = o["rect"]
			if br.intersects(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.7))):
				temiz = false
				break
		if temiz:
			return a
	return adaylar[adaylar.size() - 1]

func _ciz() -> void:
	var c := _ovr
	var f := floor_d
	if f.is_empty():
		return
	# ada vurgusu
	if _hl_mid != "" and _ada_ekran.has(_hl_mid):
		var pts: PackedVector2Array = _ada_ekran[_hl_mid]
		c.draw_colored_polygon(pts, Color(1.0, 0.97, 0.7, 0.16))
		c.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("ffe58a"), 2.0, true)
	# balonlar (v10.1: işçi balonu direktörün başını örtüyorsa yana kayar)
	var dir_tepe := Vector2(-9999, -9999)
	var dir_r := Rect2()
	for e in _kisiler:
		if _direktor_id != "" and String(e["mid"]) == _direktor_id and String(e["wid"]) == "" and e.has("tepe"):
			dir_tepe = e["tepe"]
			if e.has("rect"):
				dir_r = e["rect"]
			dir_tepe_son = dir_tepe
			dir_rect_son = dir_r
	balon_kaydi.clear()
	for e in _kisiler:
		if String(e["balon"]) != "" and e.has("tepe"):
			var t: Vector2 = e["tepe"]
			var bm := t + Vector2(0, -16)
			if String(e["wid"]) != "" and dir_r.size.x > 0.0 and Rect2(bm - Vector2(13, 13), Vector2(26, 26)).intersects(Rect2(dir_r.position, Vector2(dir_r.size.x, dir_r.size.y * 0.7))):
				bm = _balon_yer(e, t, dir_r)   # işçinin başının yanına, direktörün ve başkalarının başının dışına
			balon_kaydi.append({"wid": String(e["wid"]), "m": bm})
			_balon(c, String(e["balon"]), bm)
	# kişi hover konturu
	if String(_hedef.get("tip", "")) == "kisi":
		var r: Rect2 = _hedef["rect"]
		c.draw_rect(r.grow(1.0), Color(0, 0, 0, 0.5), false, 1.0)
		c.draw_rect(r, Color(1, 1, 1, 0.95), false, 1.0)
	# başlık plakası (geri düğmesinin sağı)
	var s := Detay.kat_sayilari(f)
	var ad := String(f.get("name", ""))
	var sr := Yazi.sirket_renk(ad)
	var pl := Yazi.plaka(c, ad, Vector2(96, 10), 15, Yazi.yazi_rengi(sr), sr, Vector2(8, 3), 8.0, 190.0, Color(1, 1, 1, 0.5))
	var pl2 := Yazi.plaka(c, Detay.isci_ozet(int(s["calisan"]), int(s["isci"])), Vector2(96, pl.end.y + 4), 12, Color("c9d2ea"), Yazi.KOYU, Vector2(8, 1), 6.0, 250.0)
	_seviye_plakasi(c, Vector2(96, pl2.end.y + 4))
	_plaka_rect = pl.merge(pl2)
	if seviye != "normal":
		_plaka_rect = _plaka_rect.merge(Rect2(Vector2(96, pl2.end.y + 4), Vector2(130, 20)))
	_kartlar(c)
	if _liste:
		_liste.queue_redraw()

func _liste_oturumlari() -> Array:
	return _arsivdekiler() if _arsiv_acik else _etkin()

## Kart dikdörtgenleri (uygulama koordinatı, kaydırma uygulanmış) + Kaydirici düzeni.
func _satirlari_hesapla() -> void:
	_satirlar.clear()
	var yon := _liste_oturumlari()
	var toplam := maxf(float(yon.size()) * (KART_H + 6.0) - 6.0 + 8.0, 0.0)
	kay.adim = KART_H + 6.0
	kay.duzen(LISTE_R, Rect2(W - 14.0, KART_Y + 2.0, Kaydirici.BAR_W, LISTE_R.size.y - 6.0), toplam, LISTE_R.size.y)
	for i in yon.size():
		var r := Rect2(16, KART_Y + 2.0 + i * (KART_H + 6.0) - kay.ofs, W - 32, KART_H)
		_satirlar.append({"r": r, "m": yon[i]})

func _kartlar(c: CanvasItem) -> void:
	var away := _arsivdekiler()
	var yon := _liste_oturumlari()
	var etiket := Dil.t("Arşivdeki oturumlar") if _arsiv_acik else Dil.t("Oturumlar · %d") % yon.size()
	Yazi.plaka(c, etiket, Vector2(16, KART_Y - 30), 13, Color.WHITE, Yazi.KOYU, Vector2(8, 2), 6.0)
	_arsiv_r = Rect2()
	if away.size() > 0 or _arsiv_acik:
		var t := Dil.t("Aktiflere dön") if _arsiv_acik else Dil.t("Arşiv · %d") % away.size()
		var w := Yazi.olc(t, 12) + 40.0
		var r := Rect2(W - 16 - w, KART_Y - 31, w, 24)
		var hv := String(_hedef.get("tip", "")) == "arsiv"
		Yazi.kutu(c, r, Color("34406a") if hv else Yazi.KOYU, 8.0, Color("9fb4ff"), 1.5)
		Yazi.ikon(c, "ay", r.position + Vector2(15, 12), 5.0, Color("cdc8e0"), Color("34406a") if hv else Yazi.KOYU)
		Yazi.yaz(c, t, r.position + Vector2(28, 3), 12, Color.WHITE, Yazi.KOYU)
		_arsiv_r = r

## Kaydırılabilir oturum listesi (kırpılmış alt kontrol; koordinatlar uygulama - LISTE_R.position).
func _liste_ciz() -> void:
	var c := _liste
	_satirlari_hesapla()
	var org := LISTE_R.position
	if _satirlar.is_empty():
		Yazi.plaka(c, Dil.t("Burada gösterilecek oturum yok"), Vector2(16, 8), 13, Color("c9d2ea"), Yazi.KOYU, Vector2(10, 4), 8.0)
		return
	var sirket_renk := Yazi.sirket_renk(String(floor_d.get("name", "")))
	for s in _satirlar:
		var m: Dictionary = s["m"]
		var r: Rect2 = Rect2((s["r"] as Rect2).position - org, (s["r"] as Rect2).size)
		if r.end.y < 0.0 or r.position.y > LISTE_R.size.y:
			continue
		var hv := String(_hedef.get("tip", "")) == "kart" and String(_hedef.get("mid", "")) == String(m.get("id", ""))
		var bg := Color("2a3358") if hv else Yazi.KOYU
		Yazi.kutu(c, r, bg, 10.0, Color("ffe58a") if hv else Color(sirket_renk.r, sirket_renk.g, sirket_renk.b, 0.85), 2.0)
		var st: String = m.get("state", "idle")
		var okay: Dictionary = og.kayit_of(String(m.get("id", ""))) if (st == "waiting" and og != null) else {}
		if not okay.is_empty() and OlayGorsel.rozet_acik(okay, OlayGorsel.simdi_ms()) and (OlayGorsel.simdi_ms() / 500) % 2 == 0:
			Yazi.kutu(c, r.grow(-1.0), Color(0, 0, 0, 0), 10.0, OlayGorsel.RENK_BEKLIYOR, 3.0)   # v10.7: yeni bekleyen: kehribar çerçeve 1 Hz yanıp söner (olay kaydı durdukça)
		var dc: Color = Yazi.durum(st)["renk"]
		c.draw_rect(Rect2(r.position.x + 1, r.position.y + 10, 4, r.size.y - 20), dc)
		var yas := Bekleme.yas_sn(m)
		var chip: Rect2
		if st == "waiting" and yas >= 0.0:   # v10a: "Seni bekliyor · 14 dk", yaşa göre kehribar tonu
			chip = Yazi.cip_metin(c, st, Bekleme.bekliyor_metni(m), r.position + Vector2(14, 8), 12, Bekleme.renk(yas), 190.0)
		else:
			chip = Yazi.cip(c, st, r.position + Vector2(14, 8), 12)
		var nw: int = (m.get("workers", []) as Array).size()
		var ncal := 0
		for w in m.get("workers", []):
			if w.get("state", "") == "working":
				ncal += 1
		var sayi := Detay.isci_ozet(ncal + (1 if st == "working" or st == "delegating" else 0), nw)
		var tot: int = m.get("plan_total", 0)
		var done: int = m.get("plan_done", 0)
		var sag := r.end.x - 12.0
		if tot > 0:
			var tx := "%d/%d" % [done, tot]
			var tw := Yazi.olc(tx, 12)
			Yazi.yaz(c, tx, Vector2(sag - tw, r.position.y + 9), 12, Color("dde3f4"), bg)
			var bw := 64.0
			var bx := sag - tw - 8.0 - bw
			Yazi.kutu(c, Rect2(bx, r.position.y + 14, bw, 8), Color("46507a"), 4.0)
			if done > 0:
				Yazi.kutu(c, Rect2(bx, r.position.y + 14, bw * float(done) / float(tot), 8), Color("46c878"), 4.0)
			sag = bx - 8.0
		var tx0 := r.position.x + 14.0
		var mad := String(m.get("ad", ""))
		if mad != "":
			var dir_k := bool(m.get("direktor", false))
			if dir_k:
				mad = "★ " + mad   # v10.1b: direktörün adı "★ " ile (yalnız simge: çeviri yok)
			var nw0 := Yazi.yaz(c, mad, Vector2(tx0, r.position.y + 31), 14, Color("ffd24a"), bg, 120.0)
			tx0 += nw0 + 8.0
		var ana := String(m.get("guncel_is", ""))
		if ana == "":
			ana = Yazi.duz(String(m.get("title", "")))
		Yazi.yaz(c, ana, Vector2(tx0, r.position.y + 31), 14, Color.WHITE, bg, r.end.x - 14.0 - tx0)
		var alt: String = m.get("current_step", "")
		if alt == "" or alt == ana:
			alt = Yazi.ilk_cumle(String(m.get("recap", "")))
		if alt == "" or alt == ana:
			alt = Yazi.ilk_cumle(String(m.get("last_text", "")))
		if alt != "" and alt != ana:
			Yazi.yaz(c, alt, Vector2(r.position.x + 14, r.position.y + 51), 12, Color("b8c2dc"), bg, r.size.x - 28.0)
		# 4. satır: işçi sayısı · arka plan etiketi · (sağda) bağlam halkası + "≈312k"
		var y4 := r.position.y + r.size.y - Yazi.yuk(11) - 6.0
		var bgl: Dictionary = m.get("baglam", {})
		var bg_r := Yazi.baglam_rozeti(c, bgl, r.end.x - 12.0, y4, 11, bg, Color("e6ebfa"))
		var sag4 := (bg_r.position.x - 10.0) if bg_r.size.x > 0.0 else (r.end.x - 12.0)
		var sx := r.position.x + 14.0
		var sr_r := Yazi.saglayici_rozeti(c, String(m.get("provider", "claude")), Vector2(sx, y4 - 1.0), 11, false)
		if sr_r.size.x > 0.0:
			sx = sr_r.end.x + 8.0
		if bool(m.get("direktor", false)) and sx < sag4 - 60.0:   # v10.1b: rol çipi "Studio Director" (mor zemin, altın yazı)
			var rp := Yazi.plaka(c, Dil.t("Stüdyo Direktörü"), Vector2(sx, y4 - 1.0), 11, Modeller.DIREKTOR_ALTIN, Modeller.DIREKTOR_MOR_KOYU, Vector2(6, 0), 6.0, maxf(sag4 - sx, 0.0))
			sx += rp.size.x + 8.0
		sx += Yazi.yaz(c, sayi, Vector2(sx, y4), 11, Color("c9d2ea"), bg, maxf(sag4 - sx, 0.0)) + 10.0
		if bool(m.get("arka_plan", false)) and sx < sag4 - 40.0:
			Yazi.plaka(c, Yazi.arka_plan(), Vector2(sx, y4 - 1.0), 11, Color("dfe6ff"), Color("2e3a5e"), Vector2(6, 0), 6.0, sag4 - sx, Color("6f86c8"))
	kay.ciz(c, org, Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.9))

## v8: ofis yoğunluk etiketi (sakin / yoğun / haldır huldur; normal'de yok).
func _seviye_plakasi(c: CanvasItem, pos: Vector2) -> void:
	var ad := ""
	var ic := ""
	var fg := Color.WHITE
	match seviye:
		"sakin":
			ad = Dil.t("ofis sakin")
			ic = "ay"
			fg = Color("cfe0ff")
		"yogun":
			ad = Dil.t("ofis yoğun")
			ic = "play"
			fg = Color("ffe27a")
		"haldir":
			ad = Dil.t("haldır huldur")
			ic = "alev"
			fg = Color("ffc58a")
		_:
			return
	var w := Yazi.olc(ad, 12) + 30.0
	var r := Rect2(pos, Vector2(w, Yazi.yuk(12) + 4.0))
	Yazi.kutu(c, r, Yazi.KOYU, 6.0, fg, 1.5)
	Yazi.ikon(c, ic, r.position + Vector2(12, r.size.y * 0.5), 4.6, fg, Yazi.KOYU)
	Yazi.yaz(c, ad, r.position + Vector2(24, 2), 12, fg, Yazi.KOYU)

# ---------------------------------------------------------------- v8b: olay anında müdür figürü
## bekliyor: müdür sağ elini sallar; bitti: kısa zıplama. Yalnız ofis görünümü açıkken (animasyon çalışırken) görünür; süre OlayGorsel saatiyle ölçülür.
func olay_anim(mid: String, tur: String) -> void:
	if tur != "bekliyor" and tur != "bitti":
		return
	_oa[mid] = {"tur": tur, "t0": OlayGorsel.simdi_ms()}

func olay_anim_aktif(mid: String) -> bool:
	return _oa.has(mid) and float(OlayGorsel.simdi_ms() - int((_oa[mid] as Dictionary)["t0"])) / 1000.0 < OA_SN

func _olay_animasyonu() -> void:
	if _oa.is_empty():
		return
	var now := OlayGorsel.simdi_ms()
	for mid in _oa.keys():   # bu katta olmayan müdürün kaydı sonsuza kalmasın (ilerleme hızı 10 fps'de takılı kalırdı)
		var yas := float(now - int((_oa[mid] as Dictionary)["t0"])) / 1000.0
		var var_mi := false
		for s0 in _ist:
			if String(s0.get("mid", "")) == String(mid):
				var_mi = true
		if not var_mi and yas >= OA_SN:
			_oa.erase(mid)
	for s in _ist:
		if not s.has("mid") or not _oa.has(String(s["mid"])):
			continue
		var a: Dictionary = _oa[String(s["mid"])]
		var t := float(now - int(a["t0"])) / 1000.0
		var k: Node3D = s["k"]
		if not k.has_meta("p"):
			continue
		var pr: Dictionary = k.get_meta("p")
		if not s.has("orj_y"):
			s["orj_y"] = k.position.y
			s["orj_sh"] = (pr["sh"][1] as Node3D).rotation_degrees
			s["orj_sh0"] = (pr["sh"][0] as Node3D).rotation_degrees
			s["orj_el"] = (pr["el"][1] as Node3D).rotation_degrees
		if t >= (OA_SN if String(a["tur"]) == "bekliyor" else 1.2):
			k.position.y = float(s["orj_y"])
			(pr["sh"][0] as Node3D).rotation_degrees = s["orj_sh0"]
			(pr["sh"][1] as Node3D).rotation_degrees = s["orj_sh"]
			(pr["el"][1] as Node3D).rotation_degrees = s["orj_el"]
			s.erase("orj_y")
			_oa.erase(String(s["mid"]))
			continue
		if String(a["tur"]) == "bekliyor":
			(pr["sh"][1] as Node3D).rotation_degrees = Vector3(-165.0, 0.0, 12.0 * sin(t * 7.0))
			(pr["el"][1] as Node3D).rotation_degrees = Vector3(-20.0 + 18.0 * sin(t * 7.0), 0.0, 0.0)
		elif t < 1.2:
			k.position.y = float(s["orj_y"]) + 0.22 * absf(sin(t * PI / 0.6))
			(pr["sh"][1] as Node3D).rotation_degrees = Vector3(-150.0, 0.0, 0.0)
			(pr["sh"][0] as Node3D).rotation_degrees = Vector3(-150.0, 0.0, 0.0)


# ================================================================ v9.2: maket, logo, ziyaret
## Maketler (B işçisi) varsa onu, yoksa kutu yer tutucuyu kullanır. Yalnız statik fonksiyonlar: temalar/boyut/kur/noktalar/etkilesim/sus.
func _mk_yukle():
	if _mk_denendi:
		return _mk_script
	_mk_denendi = true
	if ResourceLoader.exists("res://scripts/maketler.gd"):
		var sc = load("res://scripts/maketler.gd")
		if sc is GDScript:
			var adlar: Array = []
			for md in (sc as GDScript).get_script_method_list():
				adlar.append(String(md["name"]))
			var tam := true
			for a in ["kur", "boyut", "noktalar", "etkilesim", "sus"]:
				if not (a in adlar):
					tam = false
			if tam:
				_mk_script = sc
				_mk_adlar = adlar
	return _mk_script

func maket_gercek_mi() -> bool:
	return _mk_yukle() != null

func _mk_boyut(tema: String) -> Vector2:
	var mk = _mk_yukle()
	if mk != null:
		return mk.boyut(tema)
	return Vector2(1.5, 1.0)

func _mk_noktalar_al(tema: String) -> Array:
	var mk = _mk_yukle()
	if mk != null:
		return mk.noktalar(tema)
	return [{"pos": Vector3(-0.35, 0, 0.75), "yaw": 180.0, "rol": "*"}, {"pos": Vector3(0.35, 0, 0.75), "yaw": 180.0, "rol": "*"},
		{"pos": Vector3(-1.0, 0, 0.1), "yaw": 90.0, "rol": "*"}]

func _mk_olustur(tema: String, renk: Color) -> Node3D:
	var mk = _mk_yukle()
	if mk != null:
		return mk.kur(tema, renk)
	var g := Node3D.new()
	g.name = "YerTutucuMaket"
	Modeller.p(g, "b", Vector3(1.5, 0.5, 1.0), Vector3(0, 0.25, 0), renk.lerp(Color("c9ced6"), 0.4))
	Modeller.p(g, "b", Vector3(1.56, 0.06, 1.06), Vector3(0, 0.53, 0), renk.darkened(0.2))
	Modeller.p(g, "b", Vector3(0.5, 0.35, 0.4), Vector3(-0.35, 0.74, 0), renk.lightened(0.3))
	return g

func _mk_etkilesim(kisi: Node3D, rol: String, n: int) -> void:
	var mk = _mk_yukle()
	if mk != null:
		mk.etkilesim(maket_kok, kisi, rol, n)
		return
	var p: Dictionary = kisi.get_meta("p")
	(p["sh"][1] as Node3D).rotation_degrees = Vector3(-70.0 + 25.0 * sin(float(n) * 1.2), 0, 0)
	(p["el"][1] as Node3D).rotation_degrees = Vector3(-40.0, 0, 0)

func _mk_birak(kisi: Node3D) -> void:
	var mk = _mk_yukle()
	if mk != null and ("birak" in _mk_adlar):
		mk.birak(kisi)

func _mk_sus(n: int) -> void:
	var mk = _mk_yukle()
	if mk != null and maket_kok != null:
		mk.sus(maket_kok, n, seviye)

## yaw: derece (|yaw| > 6,6) ya da radyan olarak gelebilir -> radyan.
static func _yaw_rad(y: float) -> float:
	return deg_to_rad(y) if absf(y) > 6.6 else y

# ---------------------------------------------------------------- yerleşim (masaları itmeden ön-sağ ek zemin)
func _maket_plan() -> void:
	maket_tema = ""
	_mk_nok = []
	maket_boyut = Vector2.ZERO
	_ek_zemin = Rect2()
	if not maket_acik or floor_d.is_empty():
		return
	var ad := String(floor_d.get("name", ""))
	var t := MaketTema.sec(ad, String(floor_d.get("path", "")))
	maket_tema = t
	var b := _mk_boyut(t)
	maket_boyut = b
	_mk_x = _fx / 2.0 - 0.25 - b.x / 2.0
	_serit_x = _mk_x - b.x / 2.0 - 0.55   # gidiş şeridi x-0,15, dönüş şeridi x+0,15
	var mz0 := _fz / 2.0 + 0.2
	_mk_z = mz0 + b.y / 2.0
	_kor_z = _fz / 2.0 - 0.3
	maket_pos = Vector3(_mk_x, 0, _mk_z)
	var fp := Rect2(_mk_x - b.x / 2.0 - 0.12, _mk_z - b.y / 2.0 - 0.12, b.x + 0.24, b.y + 0.24)
	var zmax := fp.end.y + 0.35
	var xmin := _serit_x - 0.5
	var zn := fp.end.y
	for n in _mk_nok_ham(t):
		var yerel: Vector3 = n["pos"]
		var w := Vector3(maket_pos.x + yerel.x, 0, maket_pos.z + yerel.z)
		w.x = clampf(w.x, _serit_x - 0.5, _fx / 2.0 - 0.3)
		# ayak izinin içinde / sağında-arkasında kalan nokta öne alınır (kimse maketin içinde durmaz)
		if fp.has_point(Vector2(w.x, w.z)) or (w.x > fp.position.x and w.z < fp.end.y):
			w.z = fp.end.y + 0.12
		_mk_nok.append({"pos": w, "yaw": _yaw_rad(float(n.get("yaw", 180.0))), "rol": String(n.get("rol", "*")), "dolu": false})
		zn = maxf(zn, w.z)
		xmin = minf(xmin, w.x - 0.35)
	_zf = zn + 0.45
	zmax = maxf(zmax, _zf + 0.28 + 0.35)
	_ax0 = xmin
	_ek_zemin = Rect2(_ax0, _fz / 2.0, _fx / 2.0 - _ax0, zmax - _fz / 2.0)

func _mk_nok_ham(t: String) -> Array:
	var ham: Array = _mk_noktalar_al(t)
	var cikti: Array = []
	for n in ham:
		if n is Dictionary and n.has("pos"):
			cikti.append(n)
	if cikti.is_empty():
		cikti.append({"pos": Vector3(0, 0, maket_boyut.y / 2.0 + 0.4), "yaw": 180.0, "rol": "*"})
	return cikti

func _maket_kur(sirket: Color) -> void:
	if maket_tema == "":
		return
	var mk := _mk_olustur(maket_tema, sirket)
	mk.name = "Maket"
	mk.position = maket_pos
	kok.add_child(mk)
	maket_kok = mk

func _logo_kur(n_yon: int) -> void:
	var ad := String(floor_d.get("name", ""))
	if ad == "":
		return
	var klasor := String(floor_d["klasor"]) if floor_d.has("klasor") else String(floor_d.get("path", ""))
	var r: Dictionary = Logo.sirket_logo(ad, klasor, Yazi.sirket_renk(ad))
	if r.is_empty() or not r.has("tex") or r["tex"] == null:
		return
	var qm := QuadMesh.new()
	qm.size = Vector2(1.2, 1.2)   # 32 px x1,5 (QA: 0,8 duvarda zor okunuyordu)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = r["tex"]
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Logo"
	mi.mesh = qm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bz := -_fz / 2.0 - 0.07
	var lx: float = LOGO_X[clampi(maxi(n_yon, 1), 1, 4)]
	mi.transform = Transform3D(kamera.basis, Vector3(lx, 1.15, bz + 0.3))
	kok.add_child(mi)
	_logo_node = mi
	logo_bilgi = {"tur": r["tur"], "kaynak": r["kaynak"], "rect": Rect2()}

func _masa_engeli(ap: Vector3, slot: Vector3, genis: float, tip: String) -> void:
	var c := ap + slot * 1.15
	var hx := genis / 2.0
	_engeller.append({"ad": tip, "r": Rect2(c.x - hx, c.z - 0.30, genis, 0.6)})

func _engelleri_hesapla(_yon: Array) -> void:
	var bl := 1.7
	var bx := _fx / 2.0 - 0.3 - bl / 2.0
	_engeller.append({"ad": "bar", "r": Rect2(bx - bl / 2.0, -_fz / 2.0 + 0.2, bl, 0.6)})
	_engeller.append({"ad": "kanepe", "r": Rect2(_fx / 2.0 - 0.85, _fz / 2.0 - 2.1, 0.7, 1.4)})
	for pos in [Vector3(-_fx / 2.0 + 0.5, 0, _fz / 2.0 - 0.5), Vector3(_fx / 2.0 - 0.5, 0, _fz / 2.0 - 0.5), Vector3(-_fx / 2.0 + 0.5, 0, -_fz / 2.0 + 0.6)]:
		_engeller.append({"ad": "bitki", "r": Rect2(pos.x - 0.22, pos.z - 0.22, 0.44, 0.44)})
	if maket_tema != "":
		_engeller.append({"ad": "maket", "r": Rect2(_mk_x - maket_boyut.x / 2.0, _mk_z - maket_boyut.y / 2.0, maket_boyut.x, maket_boyut.y)})
	# logo ekran dikdörtgeni
	if _logo_node != null:
		var c := _ap(_logo_node.global_position)
		logo_bilgi["rect"] = Rect2(c - Vector2(16, 16), Vector2(32, 32))

# ---------------------------------------------------------------- ziyaret
func _ziyaret_carpani() -> float:
	match seviye:
		"sakin": return 0.0
		"yogun": return 1.5
		"haldir": return 2.0
	return 1.0

func _zy_aralik(ilk := false) -> float:
	var hizli := ziyaret_hizli or OS.get_environment("OFIS_MAKET_ZIYARET") == "1"
	var t := randf_range(2.0, 3.0) if hizli else randf_range(20.0, 40.0)
	if ilk:
		t *= randf_range(0.3, 1.0)
	var c := _ziyaret_carpani()
	return t / c if c > 0.0 else 1.0e9

## 5 fps: maket süsü + ziyaretçi yürütme + yeni ziyaret.
func _maket_tik(n: int) -> void:
	if maket_kok == null:
		return
	_mk_sus(n)
	for v in _ziyaret.duplicate():
		_ziyaret_yuru(v, n)
	_ziyaret_denetle()
	if _ziyaret_carpani() <= 0.0:
		return
	for e in _ist:
		if not bool(e.get("isci", false)):
			continue
		if _ziyaret_var_mi(e):
			continue
		if not _calisan_mi(e):
			continue
		e["zy_t"] = float(e.get("zy_t", 30.0)) - 0.2
		if float(e["zy_t"]) <= 0.0 and _ziyaret.size() < ZIYARET_MAX:
			e["zy_t"] = _zy_aralik() if _ziyaret_baslat(e) else 3.0
			break

func _calisan_mi(e: Dictionary) -> bool:
	if bool(e.get("kos", false)) or bool(e.get("stale", false)):
		return false
	var w := _isci_bul(String(e.get("wid", "")))
	return not w.is_empty() and String(w.get("state", "")) == "working"

func _ziyaret_var_mi(e: Dictionary) -> bool:
	for v in _ziyaret:
		if v["e"] == e:
			return true
	return false

func _nokta_sec(rol: String) -> int:
	for pass_ in 2:
		for i in _mk_nok.size():
			var nk: Dictionary = _mk_nok[i]
			if bool(nk["dolu"]):
				continue
			var uygun: bool = (String(nk["rol"]) == rol) if pass_ == 0 else (String(nk["rol"]) == "*")
			if not uygun:
				continue
			var yakin := false
			for j in _mk_nok.size():
				if j != i and bool(_mk_nok[j]["dolu"]):
					var a: Vector3 = nk["pos"]
					var b: Vector3 = _mk_nok[j]["pos"]
					if Vector2(a.x - b.x, a.z - b.z).length() < 0.5:
						yakin = true
			if not yakin:
				return i
	return -1

func _ziyaret_baslat(e: Dictionary) -> bool:
	var ni := _nokta_sec(String(e.get("rol", "")))
	if ni < 0:
		return false
	var k: Node3D = e["k"]
	var g: Node3D = e["g"]
	var isl: Node3D = e["isl"]
	var seat := Vector3(k.global_position.x, 0, k.global_position.z)
	var hedef: Vector3 = _mk_nok[ni]["pos"]
	for o in _ziyaret:   # aynı adadan aynı anda tek kişi (dar orta koridor)
		if o["e"]["isl"] == isl:
			return false
	var ix := isl.position.x
	var kg := _kor_z - 0.1
	var kd := _kor_z + 0.18
	var yol: Array = [seat, Vector3(ix, 0, seat.z), Vector3(ix, 0, kg), Vector3(_serit_x - 0.15, 0, kg), Vector3(_serit_x - 0.15, 0, _zf),
		Vector3(hedef.x, 0, _zf), hedef]
	var don: Array = [hedef, Vector3(hedef.x, 0, _zf + 0.28), Vector3(_serit_x + 0.15, 0, _zf + 0.28), Vector3(_serit_x + 0.15, 0, kd),
		Vector3(ix, 0, kd), Vector3(ix, 0, seat.z), seat]
	var temiz := _yol_temizle(yol)
	var orj := {"pos": k.position, "rot": k.rotation, "scale": k.scale, "poz": String(k.get_meta("poz")), "par": g}
	k.reparent(kok, true)
	_ayakta(k)
	k.position = seat
	_mk_nok[ni]["dolu"] = true
	ziyaret_sayac += 1
	_ziyaret.append({"e": e, "faz": "git", "yol": temiz, "don_yol": _yol_temizle(don), "i": 1, "kal": randf_range(4.0, 8.0), "bekle": 0, "nok": ni, "orj": orj, "id": ziyaret_sayac})
	ziyaret_en_cok = maxi(ziyaret_en_cok, _ziyaret.size())
	return true

func _yol_temizle(yol: Array) -> Array:
	var temiz: Array = [yol[0]]
	for i in range(1, yol.size()):
		if (yol[i] as Vector3).distance_to(temiz[temiz.size() - 1]) > 0.02:
			temiz.append(yol[i])
	return temiz

func _ziyaret_yuru(v: Dictionary, n: int) -> void:
	var e: Dictionary = v["e"]
	var k: Node3D = e["k"]
	var faz := String(v["faz"])
	if faz != "don" and not _calisan_mi(e):
		v["kesildi"] = true   # işçi işini bitirdi: erken dönüş doğru davranış (test kalış süresine saymaz)
		_ziyaret_don(v)
		faz = "don"
	if faz == "kal":
		v["kal"] = float(v["kal"]) - 0.2
		k.rotation.y = float(_mk_nok[int(v["nok"])]["yaw"])
		_mk_etkilesim(k, String(e.get("rol", "")), n)
		if float(v["kal"]) <= 0.0:
			_ayakta(k)
			_ziyaret_don(v)
		_kisi_rect(e["ke"])
		return
	var yol: Array = v["yol"]
	var i: int = v["i"]
	if i >= yol.size():
		if faz == "git":
			v["faz"] = "kal"
			_ayakta(k)
		else:
			_ziyaret_bitir(v)
		return
	var pos := k.position
	var hedef: Vector3 = yol[i]
	var d := hedef - pos
	d.y = 0.0
	var adim := ZIYARET_HIZ * 0.2
	var yeni := hedef
	var ilerledi := true
	if d.length() > adim:
		yeni = pos + d.normalized() * adim
		ilerledi = false
	if _ziyaretci_cakisir(v, pos, yeni) and int(v["bekle"]) < 40:
		v["bekle"] = int(v["bekle"]) + 1
		return
	v["bekle"] = 0
	if d.length() > 0.001:
		k.rotation.y = atan2(d.x, d.z)
	k.position = yeni
	if ilerledi:
		v["i"] = i + 1
	_yuru(k, n)
	_kisi_rect(e["ke"])

func _ziyaretci_cakisir(v: Dictionary, eski: Vector3, yeni: Vector3) -> bool:
	for o in _ziyaret:
		if o == v:
			continue
		var op: Vector3 = (o["e"]["k"] as Node3D).position
		var dn := Vector2(yeni.x - op.x, yeni.z - op.z).length()
		var de := Vector2(eski.x - op.x, eski.z - op.z).length()
		if dn < 0.42 and dn < de and (String(o["faz"]) == "kal" or int(v["id"]) > int(o["id"])):
			return true
	return false

## Dönüşe geç: şimdiye kadar geçilen noktalar tersten.
func _ziyaret_don(v: Dictionary) -> void:
	if String(v["faz"]) == "don":
		return
	var k: Node3D = v["e"]["k"]
	var yol: Array = v["yol"]
	var i: int = v["i"]
	var ters: Array = []
	if String(v["faz"]) == "kal":
		ters = v["don_yol"]   # normal dönüş: ayrı dönüş şeridi
	else:   # yarıda kesildi (işçi artık çalışmıyor): geçilen noktalar tersten
		ters = [k.position]
		for j in range(mini(i, yol.size()) - 1, -1, -1):
			var p: Vector3 = yol[j]
			if p.distance_to(ters[ters.size() - 1]) > 0.02:
				ters.append(p)
	v["yol"] = ters
	v["i"] = 1
	v["faz"] = "don"
	_mk_nok[int(v["nok"])]["dolu"] = false
	_ayakta(k)
	_mk_birak(k)

func _ziyaret_bitir(v: Dictionary) -> void:
	var e: Dictionary = v["e"]
	var k: Node3D = e["k"]
	var o: Dictionary = v["orj"]
	if is_instance_valid(k):
		k.reparent(o["par"] as Node, false)
		k.position = o["pos"]
		k.rotation = o["rot"]
		k.scale = o["scale"]
		var p: Dictionary = k.get_meta("p")
		for i in 2:
			(p["sh"][i] as Node3D).rotation_degrees = Vector3.ZERO
			(p["el"][i] as Node3D).rotation_degrees = Vector3.ZERO
		Modeller._poz(k, String(o["poz"]))
		k.set_meta("poz", String(o["poz"]))
		_kisi_rect(e["ke"])
	if int(v["nok"]) >= 0 and int(v["nok"]) < _mk_nok.size():
		_mk_nok[int(v["nok"])]["dolu"] = false
	e["zy_t"] = _zy_aralik()
	_ziyaret.erase(v)

## Ayakta, nötr poz (oturma izleri sıfırlanır).
func _ayakta(k: Node3D) -> void:
	var p: Dictionary = k.get_meta("p")
	for h in p["hip"]:
		(h as Node3D).position.y = 0.30
		(h as Node3D).rotation_degrees = Vector3.ZERO
	for kn in p["knee"]:
		(kn as Node3D).rotation_degrees = Vector3.ZERO
	(p["ust"] as Node3D).position.y = 0.30
	(p["ust"] as Node3D).rotation_degrees = Vector3.ZERO
	(p["bas"] as Node3D).rotation_degrees = Vector3.ZERO
	for i in 2:
		(p["sh"][i] as Node3D).rotation_degrees = Vector3(0, 0, -4.0 if i == 0 else 4.0)
		(p["el"][i] as Node3D).rotation_degrees = Vector3.ZERO
	k.set_meta("poz", "ayakta")

func _yuru(k: Node3D, n: int) -> void:
	var p: Dictionary = k.get_meta("p")
	var f := sin(float(n) * 1.5)
	(p["hip"][0] as Node3D).rotation_degrees.x = 28.0 * f
	(p["hip"][1] as Node3D).rotation_degrees.x = -28.0 * f
	(p["knee"][0] as Node3D).rotation_degrees.x = 30.0 * maxf(0.0, f)
	(p["knee"][1] as Node3D).rotation_degrees.x = 30.0 * maxf(0.0, -f)
	(p["sh"][0] as Node3D).rotation_degrees.x = -20.0 * f
	(p["sh"][1] as Node3D).rotation_degrees.x = 20.0 * f

# ---------------------------------------------------------------- denetim (test)
var ihlaller: Array = []   ## ziyaretçi bir masa/bar/kanepe/bitki/maket kutusunun içine ya da başka kişiye <0,25 yaklaştıysa kayıt
func _ziyaret_denetle() -> void:
	for v in _ziyaret:
		var p: Vector3 = (v["e"]["k"] as Node3D).position
		var nok := Vector2(p.x, p.z)
		for en in _engeller:
			if (en["r"] as Rect2).grow(-0.02).has_point(nok):
				ihlaller.append("%s kutusu içinde (%.2f, %.2f)" % [en["ad"], p.x, p.z])   # dil: yok
		for o in _ziyaret:
			if o != v and int(o["id"]) < int(v["id"]):
				var q: Vector3 = (o["e"]["k"] as Node3D).position
				if Vector2(p.x - q.x, p.z - q.z).length() < 0.25:
					ihlaller.append("kişi çakışması (%.2f, %.2f)" % [p.x, p.z])   # dil: yok

## Test: n tık (5 fps adım) ilerletir.
func maket_tik(adet: int) -> void:
	for i in adet:
		ilerle(_n + 1)

func maket_zorla(tema: String) -> void:
	MaketTema.zorla = tema
	if sv != null and not floor_d.is_empty():
		_kur_sahne()

## Test: belirli (ya da ilk çalışan) işçinin ziyaretini hemen başlatır. Dönüş: başladı mı.
func ziyaret_zorla(wid := "") -> bool:
	if maket_kok == null or _ziyaret.size() >= ZIYARET_MAX:
		return false
	for e in _ist:
		if not bool(e.get("isci", false)) or _ziyaret_var_mi(e):
			continue
		if wid != "" and String(e["wid"]) != wid:
			continue
		if _calisan_mi(e) and _ziyaret_baslat(e):
			return true
	return false

func maket_bilgi() -> Dictionary:
	var nl: Array = []
	for nk in _mk_nok:
		nl.append({"pos": nk["pos"], "yaw": nk["yaw"], "rol": nk["rol"]})
	var kisi_konumlari: Array = []
	for v in _ziyaret:
		kisi_konumlari.append((v["e"]["k"] as Node3D).position)
	return {"tema": maket_tema, "boyut": maket_boyut, "pos": maket_pos, "ek_zemin": _ek_zemin, "noktalar": nl, "gercek": maket_gercek_mi(),
		"ziyaretci": _ziyaret.size(), "konumlar": kisi_konumlari, "engeller": _engeller, "logo": logo_bilgi, "plaka": _plaka_rect, "ihlal": ihlaller.size()}
