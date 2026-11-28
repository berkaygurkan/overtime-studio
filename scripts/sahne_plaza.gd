extends Control
## Seviye 1 — Plaza (v3): taban adası + ön cephe kesit gökdelen. 3B (şeffaf SubViewport) + tam çözünürlüklü 2B yazı katmanı.
## Arayüz: kur(d) · veri_guncelle(d) · aktif(b) · saat_ayarla(h) · kaydir(dir) · hedef_at(p) · vurgula(h) · dugme_konum()
## Koordinatlar: pencere mantıksal pikseli (420x660). 3B, SHRINK kat düşük çözünürlükte çizilir, yazılar tam çözünürlük.

const W := 420
const H := 660
const SHRINK := 1
const PITCH := 20.0
const YAW := 26.0
const PPU := 28.0
const MAXK := 5

var saat := 14.0
var animasyon := true
var model: Dictionary = {}
var sv: SubViewport
var kok: Node3D
var kamera: Camera3D
var hata_metni := ""
var _ovr: Control
var _n := 0
var _t := 0.0
var _tick := 0
var _off := 0
var _gece := 0.0
var kur_say := 0   ## test: sahne kaç kez kuruldu (v10.7.1)
var _katlar: Array = []
var _ist: Array = []
var _led = null
var _cati: Node3D
var _lobi: Node3D
var _hedef := {}
var _ok_ust := Rect2()
var _ok_alt := Rect2()
var _ok_ust_n := 0
var _ok_alt_n := 0
var _ok_ust_bekle := false
var _ok_alt_bekle := false
var _ok_ust_ozet: Dictionary = {}   ## v10a: gizli üst katların bekleme özeti (Bekleme.katlar_ozet)
var _ok_alt_ozet: Dictionary = {}
var plaka_kayit: Array = []        ## test: son çizimde kat başına plaka/rozet/çip dikdörtgenleri {key, rects, ad, bekle, arka}
var ok_kayit: Array = []           ## test: gizli kat çipleri {yon, rect, metin, bekle}
var _z_rect := Rect2()             ## test: son çizilen gece "z" dikdörtgeni (boş = çizilmedi)
var _bekleyen_var := false
var _calisan_var := false
var _dugme := Vector2(310, 30)
var _tabela_r := Rect2()
var kay := Kaydirici.new()
var _alt_key := ""          ## en alttaki görünen katın anahtarı (kaydırma konumu kat anahtarına bağlı)
var _kay_esle_say := 0
var _kat_px := 60.0
var _gizli_son := 0
var og: OlayGorsel = null           ## v8b: olay anı durumu (uygulama verir)
var app: Node = null
var _og_tm: Timer
var _og_hizli := false
var _og_imza := ""
var balon_kayit: Array = []        ## test: son çizimdeki balonlar {mid, kat_key, rect, metin}
var rozet_kayit := {}              ## test: son çizimdeki rozetler {mid: Rect2}
var _dir_giris: Dictionary = {}       ## v10.1: Direktör giriş anı kayıtları {mid: {tur, mid, ad, t0, metin, direktor}} (3x0,35 sn rozet parlaması + 10 sn balon)
var dir_rozet_kayit := {}          ## test: son çizimde direktör ★ rozetleri {kat_key: Rect2}
var dir_rozet_parla := {}          ## test: son çizimde parlayan (giriş anı) rozetler {kat_key: true}
var _dir_calisan := false          ## v10.1: binada çalışan direktör var (çatı lambası + köşe pencere)
var _dir_lamba: Node3D = null
const DIR_MOR := Color("6b3fc4")
const DIR_ALTIN := Color("f2c14e")
const DIR_LILA := Color("b48cff")
const MAX_MASA := 4

## v9d: plaza görünümü. kesit (kat önü açık) | kapali (cam/beton cephe, buzlu cam gölgeleri; fare üstündeki kat 0,25 sn'de açılır). "karma" eski ayar değeri = kapali.
var gorunum_tipi := "kapali"
const ACIK_SN := 0.22
var _acik := {}                  ## kapalı: kat anahtarı -> açıklık 0..1
var _acik_hedef := ""            ## kapalı: açılması istenen (fare üstündeki) kat
var _acik_tm: Timer
var _acik_hizli := false
var _acik_son_usec := 0
var _mon: Array = []             ## kapalı cephe monitör parıltıları [{mi, faz}]
var _golge: Array = []           ## v9d: cephe gölge kayıtları (golge_tik)
var _lobi_blok := Rect2()        ## LOBİ / Puantaj / Ayın çalışanı plakalarının birleşik dikdörtgeni (balon örtmesin)

## v8 B3: ofis yoğunluğu görselleri (2B katmanda, ≤ 5 fps; 3B yalnız pencere ışığı ve anten ledi)
var seviye := "normal"          ## sakin | normal | yogun | haldir
var gece_modu := false          ## 22:00–08:00 ve ofis çalışıyor: masa lambaları + "z"
var saglik_plaka_r := Rect2()    ## v10.4 D2: test: son çizimdeki veri uyarısı plakası (boş: yok)
var ayin_ad := ""               ## lobi plakası: Ayın çalışanı (boşsa plaka yok)
var eszaman := 0
var _puantaj_r := Rect2()       ## lobi "Puantaj" tabelası (tıklanır)
const KUS_RENK := Color("2b2f45")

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
	c.size = Vector2(W, H)
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	sv = SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.size = Vector2i(W / SHRINK, H / SHRINK)
	sv.msaa_3d = Viewport.MSAA_2X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	c.add_child(sv)
	kok = Node3D.new()
	sv.add_child(kok)
	kamera = Camera3D.new()
	kamera.projection = Camera3D.PROJECTION_ORTHOGONAL
	kamera.near = 0.1
	kamera.far = 300.0
	sv.add_child(kamera)
	_ovr = Control.new()
	_ovr.size = Vector2(W, H)
	_ovr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ovr.draw.connect(_ciz)
	kay.yuvarla = true
	kay.adim = 1.0
	kay.degisti = _kay_degisti
	add_child(_ovr)

## v10.7.1: sahne yalnız 10 dk'lık saat dilimi ya da yuvarlanmış gece oranı değişince yeniden kurulur (eskiden her dakika; şafakta her
## kurulum yeni karartılmış malzeme üretip önbellekte biriktiriyordu: 8 saatte +41 MB).
func saat_ayarla(h: float) -> void:
	var eski := saat_anahtari(saat)
	saat = h
	if sv and saat_anahtari(h) != eski:
		_kur_sahne()

static func saat_anahtari(h: float) -> String:
	return "%d|%.2f" % [int(fposmod(h, 24.0) * 6.0), Modeller.gece_adimli(h)]

func kur(m: Dictionary) -> void:
	_hazirla()
	model = m
	_zincir_onb.clear()
	var floors: Array = m.get("floors", [])
	var mx := maxi(0, floors.size() - MAXK)
	if _off > 0 and _alt_key != "":
		for i in floors.size():
			if String(floors[i].get("key", "")) == _alt_key:
				_off = i
				break
	_off = clampi(_off, 0, mx)
	_alt_key = String(floors[_off].get("key", "")) if _off < floors.size() else ""
	_kur_sahne()

## Kaydirici ile _off eşitle (kat birimi; ofs 0 = en üst kat grubu).
func _kay_esle() -> void:
	var nk: int = (model.get("floors", []) as Array).size()
	var mx := maxi(0, nk - MAXK)
	var tr := Rect2(W - 14.0, 96.0, Kaydirici.BAR_W, H - 96.0 - 30.0)
	_kay_esle_say += 1
	kay.px_birim = maxf(_kat_px, 20.0)
	kay.duzen(Rect2(0, 0, W - 18.0, H), tr, float(nk), float(MAXK))
	kay.ofs = float(mx - _off)
	_kay_esle_say -= 1

func _kay_degisti() -> void:
	if _kay_esle_say > 0:
		return
	var nk: int = (model.get("floors", []) as Array).size()
	var yeni := clampi(maxi(0, nk - MAXK) - int(kay.ofs), 0, maxi(0, nk - MAXK))
	if yeni != _off:
		_off = yeni
		var fl: Array = model.get("floors", [])
		_alt_key = String(fl[_off].get("key", "")) if _off < fl.size() else ""
		_kur_sahne()

func kaydir(dir: int) -> void:
	_kay_esle()
	kay.tekerlek(dir)

func kaydirilabilir() -> bool:
	return (model.get("floors", []) as Array).size() > MAXK

## v9d: plaza görünümü (kesit | kapali; "karma" = kapali). Değişince 3B sahne yeniden kurulur.
func gorunum_tipi_ayarla(g: String) -> void:
	if g == "karma":
		g = "kapali"
	if not g in ["kesit", "kapali"]:
		g = "kesit"
	if g == gorunum_tipi:
		return
	gorunum_tipi = g
	_acik.clear()
	_acik_hedef = ""
	if sv != null and not model.is_empty():
		_kur_sahne()

## Kararlı, iyi dağılan tamsayı karması (tohum, sıra): poz / faz / yürüyüş ofsetleri birbirine bağlı olmasın.
static func _karis(a: int, b: int) -> int:
	var x: int = (a * 73856093) ^ (b * 19349663) ^ 0x1E3779B1
	x = ((x ^ (x >> 15)) * 0x2C1B3C6D) & 0x7FFFFFFF
	x = ((x ^ (x >> 12)) * 0x297A2D39) & 0x7FFFFFFF
	return x ^ (x >> 15)

## Bir katın pencere durumları (6 pencere): c çalışan · b bekliyor · l loş · k karanlık; sil: gölge var, mon: monitör parıltısı,
## kisiler: [{d, poz, mon, h}] (pencere başına en çok 2 gölge). Seviye: sakin tek tük (≤2), haldır huldur kalabalık (+2).
func _pencere_durumlari(kd: Array, lit: bool, tohum: int, dir_cal := false) -> Array:
	var kisiler: Array = []
	var c_var := false
	var b_var := false
	for e in kd:
		var st := String(e.get("durum", ""))
		var h := _karis(tohum, kisiler.size())
		if bool(e.get("bekle", false)):
			kisiler.append({"d": "b", "poz": "ayakta_kasi" if h % 3 == 0 else "otur_kasi", "mon": false, "h": h})
			b_var = true
		elif st == "working" or st == "delegating":
			var r := h % 8
			var poz := "egilmis" if (r == 4 or r == 5) else ("ayakta" if r == 6 else "oturan")
			kisiler.append({"d": "c", "poz": poz, "mon": poz != "ayakta", "h": h})
			c_var = true
		elif bool(e.get("done", false)):
			kisiler.append({"d": "l", "poz": "ayakta" if h % 3 != 0 else "oturan", "mon": false, "h": h})   # v9.5: biten işçi pencereyi sarı yapmaz (loş silüet)
	if seviye == "sakin" and kisiler.size() > 2:
		kisiler.resize(2)
	elif seviye == "haldir" and c_var:   # v9.5: sahte silüet yalnız katta gerçekten çalışan varken
		for x in 2:
			var hx := _karis(tohum, 100 + x)
			kisiler.append({"d": "c", "poz": "oturan" if x == 0 else "egilmis", "mon": true, "h": hx})
			c_var = true
	var taban := "c" if c_var else ("b" if b_var else ("l" if (lit and not kd.is_empty()) else "k"))
	var out: Array = []
	for i in PlazaP.PEN_N:
		out.append({"d": taban, "sil": false, "mon": false, "kisiler": []})
	var m1 := mini(kisiler.size(), PlazaP.PEN_N)
	var ek := mini(kisiler.size(), PlazaP.PEN_N * 2) - PlazaP.PEN_N
	for j in mini(kisiler.size(), PlazaP.PEN_N * 2):
		var idx: int
		if j < PlazaP.PEN_N:
			idx = clampi(int(floor((j + 0.5) * float(PlazaP.PEN_N) / float(m1))), 0, PlazaP.PEN_N - 1)
		else:
			idx = clampi(int(floor((j - PlazaP.PEN_N + 0.5) * float(PlazaP.PEN_N) / float(ek))), 0, PlazaP.PEN_N - 1)
		var p: Dictionary = kisiler[j]
		var pw: Dictionary = out[idx]
		if not bool(pw["sil"]):
			pw["d"] = p["d"]
		elif String(p["d"]) == "c":
			pw["d"] = "c"
		pw["sil"] = true
		pw["mon"] = bool(pw["mon"]) or bool(p["mon"])
		(pw["kisiler"] as Array).append(p)
	if dir_cal:   # v10.1: köşe ofis (en sağ pencere) lila: Stüdyo Direktörü çalışıyor
		(out[PlazaP.PEN_N - 1] as Dictionary)["d"] = "d"
	return out

## Cephe grubunu açıklığa göre kaldırır (pivot üst kenar: alttan yukarı sarılan kepenk). 1 = tamamen açık (cephe gizli).
func _cephe_uygula(ceph: Node3D, a: float) -> void:
	if ceph == null:
		return
	var t := clampf(a, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - t, 3.0)
	ceph.scale.y = maxf(1.0 - e, 0.001)
	ceph.visible = t < 0.995

## Kapalı kat: içindeki 3B kişiler yalnız cephe kalkmaya başlayınca görünür (kapalıyken çizim maliyeti yok).
func _kisi_gorunur_ayarla(k: Dictionary, a: float) -> void:
	if k["cephe"] == null:
		return
	for e in k["kisiler"]:
		if e["node"] != null:
			(e["node"] as Node3D).visible = a > 0.001

## Kapalı: fare üstündeki katı bildir (boş: hepsi kapanır).
func _karma_hedef(key: String) -> void:
	if gorunum_tipi != "kapali" or key == _acik_hedef:
		return
	_acik_hedef = key
	if _acik_tm == null:
		_acik_tm = Timer.new()
		_acik_tm.wait_time = 0.016
		_acik_tm.timeout.connect(_acik_tik)
		add_child(_acik_tm)
	if _acik_tm.is_stopped():
		_acik_son_usec = Time.get_ticks_usec()
		_acik_tm.start()
		_acik_hizli_ayarla(true)

func _acik_hizli_ayarla(h: bool) -> void:
	if h == _acik_hizli:
		return
	_acik_hizli = h
	if app != null and app.has_method("hizli"):
		app.hizli(h)

func _acik_tik() -> void:
	var simdi_usec := Time.get_ticks_usec()
	var dt := clampf(float(simdi_usec - _acik_son_usec) / 1000000.0, 0.004, 0.05) if _acik_son_usec > 0 else _acik_tm.wait_time
	_acik_son_usec = simdi_usec
	var adim := dt / ACIK_SN
	var bitti := true
	for k in _katlar:
		var key := String(k["key"])
		var hedef := 1.0 if key == _acik_hedef else 0.0
		var a := float(_acik.get(key, 0.0))
		if absf(a - hedef) > 0.0005:
			a = move_toward(a, hedef, adim)
			_acik[key] = a
			_cephe_uygula(k["cephe"], a)
			_kisi_gorunur_ayarla(k, a)
			if absf(a - hedef) > 0.0005:
				bitti = false
	if _ovr:
		_ovr.queue_redraw()
	kare_ciz()
	if bitti:
		_acik_tm.stop()
		_acik_hizli_ayarla(false)
		if app != null and app.has_method("_poli_iste"):
			app._poli_iste()

## Test: kat açıklığı (0..1) ve animasyon sürüyor mu.
func aciklik(key: String) -> float:
	return float(_acik.get(key, 0.0))

func acik_anim_surer() -> bool:
	return _acik_tm != null and not _acik_tm.is_stopped()

## v8: yoğunluk seviyesi / gece / ayın çalışanı. Sakin'e geçiş ya da çıkışta pencere ışıkları değiştiği için 3B sahne yeniden kurulur.
func yogunluk_ver(sev: String, gece: bool, ayin: String, esz: int) -> void:
	var yeniden := (sev == "sakin") != (seviye == "sakin") or (sev == "haldir") != (seviye == "haldir")   # v9d: gölge sayısı seviyeye bağlı
	seviye = sev
	gece_modu = gece
	ayin_ad = ayin
	eszaman = esz
	if yeniden and sv != null and not model.is_empty():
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

func veri_guncelle(m: Dictionary) -> void:
	model = m
	_zincir_onb.clear()

func kat_sayisi() -> int:
	return _katlar.size()

func _process(delta: float) -> void:
	if not animasyon or sv == null:
		return
	_t += delta
	if _t >= 0.2:
		_t = 0.0
		ilerle(_n + 1)

func ilerle(n: int) -> void:
	_n = n
	_tick = n
	var degisti := false
	if _calisan_var or _gece > 0.3 or seviye == "haldir":
		for s in _ist:
			if gorunum_tipi == "kapali" and float(_acik.get(String(s["key"]), 0.0)) < 0.01:
				continue   # kapalı katın içindekiler görünmez: animasyon yok
			Modeller.kare(s["k"], n)
			if s["masa"] != null:
				Modeller.ekran_ayarla(s["masa"], s["calisiyor"], n / 3)
		if _calisan_var:
			for mm in _mon:   # kapalı cephe: monitör mavisi ≤ 5 fps titrer
				(mm["mi"] as MeshInstance3D).material_override = PlazaP.mon_mat(n / 3 + int(mm["faz"]))
		if _led:
			var ac := (seviye == "haldir" and n % 2 == 0) or (_gece > 0.3 and (n / 5) % 2 == 0)   # haldır huldur: hızlı yanıp sönen çatı anteni
			_led.material_override = Modeller.mat(Color("ff4040") if ac else Color("6a2030"), 1.0 if ac else 0.0)
		degisti = true
	if not _golge.is_empty() and PlazaP.golge_tik(_golge, n, seviye):   # v9d: buzlu cam gölgeleri (≤ 5 fps)
		degisti = true
	if degisti:
		kare_ciz()
	if _bekleyen_var or seviye != "normal" or gece_modu:
		_ovr.queue_redraw()

# ---------------------------------------------------------------- veri → kişiler
func _kisiler(f: Dictionary) -> Array:
	var bek: Array = []
	var cal: Array = []
	var diger: Array = []
	var bitmis: Array = []
	var ical: Array = []
	var idig: Array = []
	for m in f.get("managers", []):
		var st: String = m.get("state", "idle")
		if st == "away":
			continue
		var mid := str(m.get("id", ""))
		var mprov := String(m.get("provider", "claude"))
		var kd := {"rol": "mudur", "tohum": Modeller.tohum_of(str(m.get("kisi_ad", m.get("ad", mid)))), "poz": "otur_yaz", "model": "", "provider": mprov, "mid": mid, "wid": "", "durum": st}
		if st == "delegating":
			kd["poz"] = "ayakta_izle"
			cal.append(kd)
		elif st == "working":
			cal.append(kd)
		elif st == "waiting":
			kd["poz"] = "yaslan"
			kd["bekle"] = true
			bek.append(kd)
		else:
			kd["poz"] = "yaslan"
			diger.append(kd)
		for w in m.get("workers", []):
			var ws: String = w.get("state", "done")
			var wprov := String(w.get("provider", mprov))
			var wd := {"rol": Sprites.rol_of(w.get("type", "")), "tohum": Modeller.tohum_of(str(w.get("ad", w.get("id", "")))), "poz": "otur_yaz",
					"model": w.get("model", ""), "provider": wprov, "mid": mid, "wid": str(w.get("id", "")), "durum": ws}
			if ws == "working":
				ical.append(wd)
			elif ws == "stale":
				wd["poz"] = "uyukla"
				idig.append(wd)
			elif bitmis.size() < 2:
				wd["done"] = true
				bitmis.append(wd)
	var tum: Array = bek + cal + diger + ical + idig
	var out: Array = tum.slice(0, MAX_MASA)
	out.append_array(bitmis)
	_gizli_son = maxi(0, tum.size() - MAX_MASA)
	return out

func _temizle() -> void:
	for c in kok.get_children():
		kok.remove_child(c)
		c.free()
	_ist.clear()
	_katlar.clear()
	_mon.clear()
	_golge.clear()
	_led = null

func _ap(v: Vector3) -> Vector2:
	return kamera.unproject_position(v) * float(SHRINK)

func _kur_sahne() -> void:
	_temizle()
	var floors: Array = model.get("floors", [])
	_gece = Modeller.gece_adimli(saat)   # v10.7.1: yuvarlanmış
	Modeller.gece_karart = _gece
	kur_say += 1
	kamera.size = float(H) / PPU
	var bas := Basis.from_euler(Vector3(-deg_to_rad(PITCH), deg_to_rad(YAW), 0.0))
	var alt := 1e9
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			alt = minf(alt, Vector3(cx * (PlazaP.PW + 2.2) * 0.5, -2.45, 0.9 + cz * (PlazaP.PD + 3.0) * 0.5).dot(bas.y))
	var ty := (alt + (float(H) * 0.5 - 16.0) / PPU) / bas.y.y
	kamera.transform = Transform3D(bas, Vector3(0, ty, 0) + bas.z * 80.0)
	var bina := Node3D.new()
	kok.add_child(bina)
	bina.add_child(PlazaP.ada(_gece))
	_lobi = PlazaP.lobi(_gece)
	bina.add_child(_lobi)
	var kullanilan: Array = []
	var renkler: Array = []
	var tohumlar: Array = []
	for f in floors:
		var ad: String = f.get("name", "?")
		renkler.append(Modeller.sirket_renk(ad, kullanilan))
		tohumlar.append(Modeller.tohum_of(ad))
	_bekleyen_var = false
	_calisan_var = false
	_dir_calisan = false
	for df in floors:   # v10.1: bina genelinde (gizli katlar dahil) çalışan direktör var mı
		for dm0 in df.get("managers", []):
			if bool(dm0.get("direktor", false)) and String(dm0.get("state", "")) in ["working", "delegating"]:
				_dir_calisan = true
				break
	var gorunen := mini(MAXK, floors.size() - _off)
	for j in gorunen:
		var i := _off + j
		var f: Dictionary = floors[i]
		var kd := _kisiler(f)
		var gizli := _gizli_son
		var kat_lit: bool = bool(f.get("lit", false)) and seviye != "sakin"   # sakin: pencereler loş
		var dir_mid := ""   # v10.1: katın direktörü (ilk Fable müdür)
		var dir_cal := false
		for dm in f.get("managers", []):
			if bool(dm.get("direktor", false)):
				dir_mid = str(dm.get("id", ""))
				dir_cal = String(dm.get("state", "")) in ["working", "delegating"]
				break
		var node := PlazaP.kat(renkler[i], kat_lit, kd, _gece, tohumlar[i], true)
		node.position.y = PlazaP.LH + j * PlazaP.KH
		bina.add_child(node)
		var sayi := Detay.kat_sayilari(f)
		var kaydi := {"key": f.get("key", ""), "ad": f.get("name", "?"), "renk": renkler[i], "node": node, "tohum": tohumlar[i],
				"sayi": sayi, "kisiler": [], "j": j, "idx": i, "gizli": gizli, "cephe": null, "pen_d": [], "direktor": dir_mid, "dir_cal": dir_cal}
		if gorunum_tipi != "kesit":
			var pdl := _pencere_durumlari(kd, kat_lit, int(tohumlar[i]), dir_cal)
			var ceph := PlazaP.cephe(renkler[i], pdl, _gece)
			node.add_child(ceph)
			var key_s := String(f.get("key", ""))
			if gorunum_tipi == "kapali" and key_s != _acik_hedef:
				_acik.erase(key_s)
			_cephe_uygula(ceph, float(_acik.get(key_s, 0.0)) if gorunum_tipi == "kapali" else 0.0)
			kaydi["cephe"] = ceph
			kaydi["pen_d"] = pdl
			for go in ceph.get_meta("golgeler"):
				_golge.append(go)
			for mo in ceph.get_meta("monitorler"):
				_mon.append(mo)
		for e in node.get_meta("kisiler"):
			var calisiyor := String(e["kd"].get("durum", "")) == "working" and String(e["kd"].get("poz", "")) == "otur_yaz"
			if e["node"] != null:
				_ist.append({"k": e["node"], "masa": e["masa"], "calisiyor": calisiyor, "key": String(f.get("key", ""))})
			if calisiyor:
				_calisan_var = true
			if e["kd"].get("bekle", false):
				_bekleyen_var = true
			kaydi["kisiler"].append({"node": e["node"], "kd": e["kd"], "rect": Rect2()})
		_kisi_gorunur_ayarla(kaydi, float(_acik.get(String(f.get("key", "")), 0.0)))
		_katlar.append(kaydi)
	var cati := PlazaP.cati()
	cati.position.y = PlazaP.LH + gorunen * PlazaP.KH
	bina.add_child(cati)
	_cati = cati
	_led = cati.get_meta("led")
	_dir_lamba = cati.get_meta("dir_lamba") if cati.has_meta("dir_lamba") else null
	if _dir_lamba != null:
		_dir_lamba.visible = _dir_calisan
	Modeller.gece_karart = 0.0
	_hesapla()
	_kay_esle()
	ilerle(_n)
	kare_ciz()
	if _ovr:
		_ovr.queue_redraw()

## Ekran koordinatlarını (çokgenler, kişi dikdörtgenleri, tuşlar) hesaplar.
func _hesapla() -> void:
	var D := PlazaP.PD
	var Wd := PlazaP.PW
	var KH := PlazaP.KH
	for k in _katlar:
		var y0: float = (k["node"] as Node3D).position.y
		k["front"] = PackedVector2Array([_ap(Vector3(-Wd / 2, y0, D / 2)), _ap(Vector3(Wd / 2, y0, D / 2)), _ap(Vector3(Wd / 2, y0 + KH, D / 2)), _ap(Vector3(-Wd / 2, y0 + KH, D / 2))])
		k["side"] = PackedVector2Array([_ap(Vector3(Wd / 2, y0, D / 2)), _ap(Vector3(Wd / 2, y0, -D / 2)), _ap(Vector3(Wd / 2, y0 + KH, -D / 2)), _ap(Vector3(Wd / 2, y0 + KH, D / 2))])
		k["bant_sol"] = _ap(Vector3(-Wd / 2 + 0.1, y0 + KH - PlazaP.FASCIA / 2.0, D / 2 + 0.1))
		k["bant_sag"] = _ap(Vector3(Wd / 2 - 0.1, y0 + KH - PlazaP.FASCIA / 2.0, D / 2 + 0.1))
		var pen_q: Array = []
		var pen_h: Array = []
		if k["cephe"] != null:
			var tb: Vector3 = (k["node"] as Node3D).position
			var hw := PlazaP.PEN_W * 0.5
			for pi in PlazaP.PEN_N:
				var cx := PlazaP.pen_x(pi)
				var z := PlazaP.CEPHE_Z + 0.03
				var q := PackedVector2Array([_ap(tb + Vector3(cx - hw, PlazaP.PEN_Y0, z)), _ap(tb + Vector3(cx + hw, PlazaP.PEN_Y0, z)), _ap(tb + Vector3(cx + hw, PlazaP.PEN_Y1, z)), _ap(tb + Vector3(cx - hw, PlazaP.PEN_Y1, z))])
				pen_q.append(q)
				var go := Geometry2D.offset_polygon(q, 5.0)
				pen_h.append(go[0] if not go.is_empty() else q)
		k["pen"] = pen_q
		k["pen_halo"] = pen_h
		for e in k["kisiler"]:
			if e["node"] == null:
				e["rect"] = Rect2()
				continue
			var nd: Node3D = e["node"]
			var sc := nd.global_transform.basis.get_scale().x
			var ayak := _ap(nd.global_position)
			var tepe := _ap(nd.global_position + Vector3(0, 1.2 * sc, 0))
			var cw := 12.0
			e["rect"] = Rect2(ayak.x - cw, tepe.y - 4.0, cw * 2.0, maxf(ayak.y - tepe.y + 6.0, 30.0))
	var nk: int = (model.get("floors", []) as Array).size()
	_ok_ust_n = maxi(0, nk - _off - _katlar.size())
	_ok_alt_n = _off
	_ok_ust_bekle = false
	_ok_alt_bekle = false
	var floors: Array = model.get("floors", [])
	var ust_gizli: Array = []
	var alt_gizli: Array = []
	for i in nk:
		if i >= _off + _katlar.size():
			ust_gizli.append(floors[i])
		elif i < _off:
			alt_gizli.append(floors[i])
	_ok_ust_ozet = Bekleme.katlar_ozet(ust_gizli)
	_ok_alt_ozet = Bekleme.katlar_ozet(alt_gizli)
	_ok_ust_bekle = int(_ok_ust_ozet["bekleyen"]) > 0
	_ok_alt_bekle = int(_ok_alt_ozet["bekleyen"]) > 0
	var top_y: float = _ap(Vector3(0, PlazaP.LH + maxi(_katlar.size(), 1) * KH + 1.0, 0)).y
	ok_ust_yenile()
	_ok_alt = Rect2(6, H - 44, 150, 30) if _ok_alt_n > 0 else Rect2()
	var sag: Vector2 = _ap(_cati.to_global(_cati.get_meta("sag_ust")))
	_dugme = Vector2(minf(sag.x + 4.0, W - 104.0), maxf(sag.y - 44.0, 4.0))
	if not _katlar.is_empty():
		var k0: Dictionary = _katlar[0]
		_kat_px = absf((k0["front"] as PackedVector2Array)[0].y - (k0["front"] as PackedVector2Array)[3].y)

func dugme_konum() -> Vector2:
	return _dugme

# ---------------------------------------------------------------- fare
func hedef_at(p: Vector2) -> Dictionary:
	if _puantaj_r.has_point(p):
		return {"tip": "puantaj", "kimlik": "tabela_puantaj", "nokta": _puantaj_r.position}
	if _ok_ust.has_point(p):
		return {"tip": "ok", "yon": -1, "kimlik": "ok-", "nokta": p}
	if _ok_alt.has_point(p):
		return {"tip": "ok", "yon": 1, "kimlik": "ok+", "nokta": p}
	var en_iyi := {}
	var en_y := -1e9
	for k in _katlar:
		if not _kisiler_gorunur(k):
			continue   # kapalı cephe arkasındaki kişiler tıklanamaz: kata tıklanır
		for e in k["kisiler"]:
			var r: Rect2 = e["rect"]
			if r.has_point(p) and r.end.y > en_y:
				en_y = r.end.y
				en_iyi = {"tip": "kisi", "kat_key": k["key"], "mid": e["kd"]["mid"], "wid": e["kd"]["wid"],
						"kimlik": "k:%s:%s" % [e["kd"]["mid"], e["kd"]["wid"]], "nokta": Vector2(r.get_center().x, r.position.y), "rect": r}
	if not en_iyi.is_empty():
		return en_iyi
	for k in _katlar:
		if Geometry2D.is_point_in_polygon(p, k["front"]) or Geometry2D.is_point_in_polygon(p, k["side"]):
			return {"tip": "kat", "kat_key": k["key"], "kimlik": "kat:" + String(k["key"]), "nokta": (k["front"][1] as Vector2) + Vector2(0, -8)}
	return {}

## Kat içindeki kişiler şu an görünür mü (kesit: evet; kapalı: kat açıksa).
func _kisiler_gorunur(k: Dictionary) -> bool:
	match gorunum_tipi:
		"kapali": return float(_acik.get(String(k["key"]), 0.0)) > 0.9
	return true

## Kat cephesi kapalı mı (flaş pencerelerde, kişi çizimi yok).
func _cephe_kapali(k: Dictionary) -> bool:
	if gorunum_tipi == "kesit" or k["cephe"] == null:
		return false
	return float(_acik.get(String(k["key"]), 0.0)) < 0.5

func vurgula(h: Dictionary) -> void:
	_hedef = h
	var tp := String(h.get("tip", ""))
	_karma_hedef(String(h.get("kat_key", "")) if (tp == "kat" or tp == "kisi") else "")
	if og != null and not og.bos() and (String(h.get("tip", "")) == "kat" or String(h.get("tip", "")) == "kisi"):
		for k in _katlar:   # üstüne gelinen katın bitti rozeti "görüldü" sayılır   # dil: yok
			if String(k["key"]) == String(h.get("kat_key", "")):
				if og.goruldu(_kat_mid(k).keys()):
					_og_zamanla()
	if _ovr:
		_ovr.queue_redraw()

# ---------------------------------------------------------------- 2B yazı katmanı
func _pill(c: CanvasItem, d: String, sayi: int, sag_x: float, y: float, zipla: bool) -> float:
	var dd := Yazi.durum(d)
	var bg: Color = dd["renk"]
	var fg := Yazi.yazi_rengi(bg)
	var t := str(sayi)
	var w := 17.0 + Yazi.olc(t, 12) + 9.0
	var h := 20.0
	var yy := y - h * 0.5 - (3.0 if zipla and (_tick / 2) % 2 == 0 else 0.0)
	var r := Rect2(sag_x - w, yy, w, h)
	Yazi.kutu(c, r, bg, h * 0.5, Color(0.1, 0.1, 0.15, 0.85), 1.0)
	Yazi.ikon(c, String(dd["ikon"]), r.position + Vector2(11, h * 0.5), 5.0, fg, bg)
	Yazi.yaz(c, t, r.position + Vector2(20, (h - Yazi.yuk(12)) * 0.5), 12, fg, bg)
	return w

func _ciz() -> void:
	var c := _ovr
	var floors: Array = model.get("floors", [])
	plaka_kayit = []
	dir_rozet_kayit = {}
	dir_rozet_parla = {}
	var dir_now := OlayGorsel.simdi_ms()
	# kat başına: logo + şirket adı plakası + durum rozetleri
	for k in _katlar:
		var sol: Vector2 = k["bant_sol"]
		var sag: Vector2 = k["bant_sag"]
		var sayi: Dictionary = k["sayi"]
		var hover_kat := String(_hedef.get("kat_key", "")) == String(k["key"]) and String(_hedef.get("tip", "")) == "kat"
		if k["cephe"] != null and _gece > 0.3 and _cephe_kapali(k):   # v9a gece: yanan pencereler çevreye ışık saçar
			var pdg: Array = k["pen_d"]
			var phg: Array = k["pen_halo"]
			for pgi in phg.size():
				var dg := String(pdg[pgi]["d"]) if pgi < pdg.size() else "k"
				if dg == "c" or dg == "b":
					c.draw_colored_polygon(phg[pgi], Color(1.0, 0.86, 0.46, 0.17) if dg == "c" else Color(1.0, 0.62, 0.16, 0.17))
		if hover_kat:
			var fp: PackedVector2Array = k["front"]
			c.draw_colored_polygon(fp, Color(1, 1, 1, 0.1))
			c.draw_polyline(PackedVector2Array([fp[0], fp[1], fp[2], fp[3], fp[0]]), Color("ffd24a"), 2.5, true)
		var x := sol.x + 4.0
		var egim := (sag.y - sol.y) / maxf(sag.x - sol.x, 1.0)
		PlazaP.logo_ciz(c, int(k["tohum"]), Vector2(x + 9, sol.y + egim * (x + 9 - sol.x)), 7.5, k["renk"])
		var rx := sag.x - 4.0
		var kr: Array = []   # bu katın plaka/rozet/çip dikdörtgenleri (z çakışma kontrolü + test)
		var oz := _kat_ozet_key(String(k["key"]))
		var calisan_r := Rect2()
		if sayi["calisan"] > 0:
			var wv2 := _pill(c, "working", int(sayi["calisan"]), rx, sag.y, false)
			calisan_r = Rect2(rx - wv2, sag.y - 10.0, wv2, 20.0)
			kr.append(calisan_r)
			rx -= wv2 + 4.0
		var skr: Color = k["renk"]
		var py := sol.y + egim * (x + 40.0 - sol.x) - 11.0
		var gizli_w := (Yazi.olc("+%d" % int(k["gizli"]), 12) + 10.0 + 4.0) if int(k["gizli"]) > 0 else 0.0
		var dmid := String(k.get("direktor", ""))   # v10.1: direktörlü kat: plakanın solunda ★ rozeti (adın yanındaki alanı daraltır; rozetlerden önce yer ayrılır)
		var dir_w := (DIR_ROZET_X + DIR_ROZET_W + 2.0 - 24.0) if dmid != "" else 0.0   # plaka x+24 yerine rozetin sağına (x+37) başlar
		var dir_disarda := false
		# v10a: bekleyen + arka plan rozetleri adın yanında; sığmazsa önce arka plan kısalır, sonra ad kısalır (min 56 px)
		var bt := ""
		var bsn := float(oz["en_eski_sn"])
		if int(oz["bekleyen"]) > 0:
			bt = Bekleme.yas_metni(bsn) if int(oz["bekleyen"]) == 1 else "%d · %s" % [int(oz["bekleyen"]), Bekleme.yas_metni(bsn)]
		var bek_harf := _bekleyen_etiketi(String(k["key"])) if bt != "" else ""   # v10.2: kimde bekliyor
		if bek_harf != "":
			bt += " · " + bek_harf
		var bt_tam := bt
		var bt_kisa := (Bekleme.yas_metni(bsn) + (" · " + bek_harf if bek_harf != "" else "")) if bt != "" else ""
		var arka_n := int(oz["arka"])
		var at_tam := Dil.t("arka plan") if arka_n <= 1 else Dil.t("arka plan %d") % arka_n
		var ad_w := Yazi.olc(String(k["ad"]), 12) + 12.0
		if dmid != "" and ad_w > rx - (x + 24.0 + dir_w) - 8.0 - gizli_w:   # ad rozetle sığmıyorsa: ad ASLA kesilmez, ★ rozeti sağ yan duvara çıkar
			dir_disarda = true
			dir_w = 0.0
		var zo := _kat_zincir(String(k["key"]))   # v10.2: zincir çipi {} ya da {d,s,w}
		var z_w := _zincir_w(zo) if not zo.is_empty() else 0.0
		var z_disarda := false
		if z_w > 0.0:
			if ad_w + z_w + 4.0 > rx - (x + 24.0 + dir_w) - 8.0 - gizli_w:   # sığmazsa çip önce sağ yan duvara çıkar, ad mevcut kuralla
				z_disarda = true
			else:
				z_w += 4.0
		var avail := rx - (x + 24.0 + dir_w) - 8.0 - gizli_w - (z_w if not z_disarda else 0.0)
		var arka_ikon_w := _kucuk_rozet_w("") + 4.0
		# küçülme sırası (ad ASLA rozet yüzünden kesilmez): tam → arka yalnız dişli → bekleyen yalnız süre → rozetler satırdan çıkar (sağ yan duvara)
		var at := at_tam
		var bk := bt_tam
		var bw := (_kucuk_rozet_w(bk) + 4.0) if bk != "" else 0.0
		var aw := (_kucuk_rozet_w(at) + 4.0) if arka_n > 0 else 0.0
		var disarda := false
		if ad_w + bw + aw > avail and arka_n > 0:
			at = ""
			aw = arka_ikon_w
		if ad_w + bw + aw > avail and bk != bt_kisa:
			bk = bt_kisa
			bw = (_kucuk_rozet_w(bk) + 4.0) if bk != "" else 0.0
		if ad_w + bw + aw > avail and (bk != "" or arka_n > 0):
			disarda = true
			bw = 0.0
			aw = 0.0
		var ad_gen := minf(ad_w, avail - bw - aw)
		ad_gen = maxf(ad_gen, minf(ad_w, 56.0))
		if dmid != "":
			var dpos := Vector2(x + DIR_ROZET_X, py + (Yazi.yuk(12) + 4.0 - (Yazi.yuk(ROZET_PX) + 4.0)) * 0.5)
			if dir_disarda:
				dpos = Vector2(minf(sag.x + 6.0, W - 2.0 - DIR_ROZET_W), sag.y - 10.0 - (Yazi.yuk(ROZET_PX) + 4.0) - 3.0)
			var dkr := _dir_rozeti(c, dpos, _dir_giris.get(dmid, {}), dir_now)
			kr.append(dkr)
			dir_rozet_kayit[String(k["key"])] = dkr
			if not (_dir_giris.get(dmid, {}) as Dictionary).is_empty() and OlayGorsel.flash_acik(_dir_giris[dmid], dir_now):
				dir_rozet_parla[String(k["key"])] = true
		var pl := Yazi.plaka(c, String(k["ad"]), Vector2(x + 24.0 + dir_w, py), 12, Yazi.yazi_rengi(skr), skr, Vector2(6, 2), 5.0, ad_gen - 12.0 + 0.5, Color(1, 1, 1, 0.55))
		kr.append(pl)
		var px2 := pl.end.x + 4.0
		var zincir_r := Rect2()
		var yan_y := 0.0
		if not zo.is_empty():
			if z_disarda:
				zincir_r = _zincir_cipi(c, Vector2(minf(sag.x + 6.0, W - 2.0 - z_w), sag.y - 10.0), zo)
				yan_y = zincir_r.size.y + 3.0
			else:
				zincir_r = _zincir_cipi(c, Vector2(px2, pl.position.y), zo)
				px2 = zincir_r.end.x + 4.0
			kr.append(zincir_r)
		if int(k["gizli"]) > 0:
			var gp := Yazi.plaka(c, "+%d" % int(k["gizli"]), Vector2(px2, pl.position.y), 12, Color.WHITE, Yazi.KOYU, Vector2(5, 2), 5.0, 0.0, Color(1, 1, 1, 0.5))
			kr.append(gp)
			px2 = gp.end.x + 4.0
		var bek_r := Rect2()
		var arka_r := Rect2()
		var rpos := Vector2(px2, pl.position.y)
		if disarda:
			# binanın sağ yan duvarına (▶N çipinin yanına), aynı kat hizasında; dikey dizilir
			rpos = Vector2(minf(sag.x + 6.0, W - 4.0), sag.y - 10.0) + Vector2(0.0, yan_y)
			var tw := maxf(_kucuk_rozet_w(bk) if bk != "" else 0.0, (_kucuk_rozet_w("") if arka_n > 0 else 0.0))
			rpos.x = minf(rpos.x, W - 2.0 - tw)
			if bk != "":
				bek_r = _bekle_rozeti(c, rpos, bk, bsn)
				kr.append(bek_r)
				rpos.y += bek_r.size.y + 3.0
			if arka_n > 0:
				arka_r = _arka_rozeti(c, rpos, "")
				kr.append(arka_r)
				at = ""
		else:
			if bk != "":
				bek_r = _bekle_rozeti(c, rpos, bk, bsn)
				kr.append(bek_r)
				rpos.x = bek_r.end.x + 4.0
			if arka_n > 0:
				arka_r = _arka_rozeti(c, rpos, at)
				kr.append(arka_r)
		bt = bk
		plaka_kayit.append({"key": String(k["key"]), "ad": String(k["ad"]), "rects": kr, "plaka": pl, "bekle": bek_r, "bekle_metin": bt, "arka": arka_r, "arka_metin": (at if at != "" else "simge") if arka_r.size.x > 0.0 else "", "disarda": disarda, "ad_kesik": pl.size.x < ad_w - 0.5, "ad_sigar": ad_w <= avail, "calisan": calisan_r, "zincir": zincir_r, "zincir_metin": (_zincir_metin(zo) if not zo.is_empty() else ""), "zincir_disarda": z_disarda})
		# bekleyen müdürlerin başında "!" (kapalı cephede kişi görünmez: pencere kehribar + rozet)
		for e in k["kisiler"]:
			if _kisiler_gorunur(k) and e["kd"].get("bekle", false):
				var r: Rect2 = e["rect"]
				var zy := -3.0 if (_tick / 2) % 2 == 0 else 0.0
				var m := Vector2(r.get_center().x, r.position.y - 11.0 + zy)
				Yazi.kutu(c, Rect2(m - Vector2(9, 9), Vector2(18, 18)), Color("ffd23f"), 5.0, Color(0.1, 0.1, 0.15, 0.9), 1.0)
				Yazi.ikon(c, "unlem", m, 5.0, Yazi.MUREKKEP)
	# kişi hover konturu (1 px açık)
	if String(_hedef.get("tip", "")) == "kisi":
		var r2: Rect2 = _hedef["rect"]
		c.draw_rect(r2.grow(1.0), Color(0, 0, 0, 0.55), false, 1.0)
		c.draw_rect(r2, Color(1, 1, 1, 0.95), false, 1.0)
	# lobi tabelası + v8: tıklanır "Puantaj" tabelası + "Ayın çalışanı" plakası
	_puantaj_r = Rect2()
	_lobi_blok = Rect2()
	if _lobi != null:
		var lp := _ap(_lobi.to_global(Vector3(0, PlazaP.LH - 0.3, PlazaP.PD / 2.0 + 0.2)))
		var ls := Dil.t("LOBİ")
		var lw := Yazi.olc(ls, 13) + 16.0
		var pt := Dil.t("Puantaj ›")
		var pw := Yazi.olc(pt, 12) + 34.0
		var x0 := lp.x - (lw + 6.0 + pw) * 0.5
		Yazi.plaka(c, ls, Vector2(x0, lp.y - 10), 13, Color.WHITE, Yazi.KOYU, Vector2(8, 2), 4.0, 0.0, Color(1, 1, 1, 0.35))
		var pr := Rect2(Vector2(x0 + lw + 6.0, lp.y - 10), Vector2(pw, Yazi.yuk(13) + 4.0))
		var phv := String(_hedef.get("kimlik", "")) == "tabela_puantaj"
		var pbg := Color("34406a") if phv else Yazi.KOYU
		Yazi.kutu(c, pr, pbg, 4.0, Color("ffd24a"), 1.5)
		Yazi.ikon(c, "cubuk", pr.position + Vector2(13, pr.size.y * 0.5), 5.0, Color("ffd24a"))
		Yazi.yaz(c, pt, pr.position + Vector2(24, 2), 12, Color.WHITE, pbg)
		_puantaj_r = pr
		_lobi_blok = Rect2(Vector2(x0, lp.y - 10), Vector2(lw + 6.0 + pw, Yazi.yuk(13) + 4.0))
		if ayin_ad != "":
			var at := Dil.t("Ayın çalışanı: %s") % ayin_ad
			var aw := Yazi.olc(at, 11) + 26.0
			var ar := Rect2(Vector2(lp.x - aw * 0.5, pr.end.y + 4.0), Vector2(aw, Yazi.yuk(11) + 4.0))
			Yazi.kutu(c, ar, Yazi.KOYU, 4.0, Color("e0a21a"), 1.5)
			Yazi.ikon(c, "yildiz", ar.position + Vector2(12, ar.size.y * 0.5), 4.6, Color("ffd24a"))
			Yazi.yaz(c, at, ar.position + Vector2(22, 2), 11, Color("ffe9a8"), Yazi.KOYU)
			_lobi_blok = _lobi_blok.merge(ar)
		if Tanilama.uyari_var(model):   # v10.4 D2: veri biçimi uyarısı (kehribar plaka; tıklanmaz, odak değiştirmez)
			var sr := Tanilama.plaka_ciz(c, lp.x, _lobi_blok.end.y + 4.0, Tanilama.cc_surum(model), W)
			saglik_plaka_r = sr
			_lobi_blok = _lobi_blok.merge(sr)
		else:
			saglik_plaka_r = Rect2()
	_olay_ciz(c)   # v8b: yanıp sönme / balon / rozet (lobi tabelasının da üstünde)
	# çatı: neon tabela
	if _cati != null:
		var tp := _ap(_cati.to_global(_cati.get_meta("tabela")))
		_neon(c, tp)
	_yogunluk_ciz(c)
	# kaydırma göstergeleri + çubuk
	kay.ciz(c, Vector2.ZERO, Color(0, 0, 0, 0.35), Color(1, 1, 1, 0.8), Color(1, 0.9, 0.45, 1.0))
	ok_kayit = []
	if _ok_ust_n > 0:
		var uw := _ok_genislik(_ok_ust_n, _ok_ust_ozet)
		_ok_ust = Rect2(_ok_ust_konum(uw), Vector2(uw, 30.0))
		_ok_plaka(c, _ok_ust, "yukari", _ok_ust_n, _ok_ust_ozet, String(_hedef.get("kimlik", "")) == "ok-", -1)
	if _ok_alt_n > 0:
		_ok_alt.size.x = _ok_genislik(_ok_alt_n, _ok_alt_ozet)
		_ok_plaka(c, _ok_alt, "asagi", _ok_alt_n, _ok_alt_ozet, String(_hedef.get("kimlik", "")) == "ok+", 1)
	# boş durum
	if floors.is_empty():
		var cx := W * 0.5
		var cy := _ap(Vector3(0, 4.0, 0)).y - 110.0   # v9.6: bina üstündeki boşlukta; hover düğme sırası ve neon tabela örtülmez
		# v9.6: dost boş durum ("klasör yok" hatası da aynı metni gösterir; başka hata altına eklenir)
		var hata_goster := hata_metni != "" and not hata_metni.begins_with("klasör yok")   # dil: yok (okuyucu iç hata anahtarı)
		Yazi.kutu(c, Rect2(cx - 160, cy - 40, 320, 92 if hata_goster else 66), Yazi.KOYU, 10.0, Color(1, 1, 1, 0.4), 1.5)
		Yazi.yaz_orta(c, Dil.t("Henüz kodlama oturumu yok"), Vector2(cx, cy - 18), 16, Color.WHITE, Yazi.KOYU)
		Yazi.yaz_orta(c, Dil.t("Bir oturum açınca katın burada belirir."), Vector2(cx, cy + 10), 12, Color("c3cbe3"), Yazi.KOYU)
		if hata_goster:
			Yazi.yaz_orta(c, Yazi.kisalt(hata_metni, 11, 296.0), Vector2(cx, cy + 34), 11, Color("ffb067"), Yazi.KOYU)

## v10a: kat anahtarına göre bekleme özeti (Bekleme.kat_ozet).
func _kat_ozet_key(key: String) -> Dictionary:
	for f in model.get("floors", []):
		if String(f.get("key", "")) == key:
			return Bekleme.kat_ozet(f)
	return {"bekleyen": 0, "en_eski_sn": -1.0, "en_eski_ad": "", "arka": 0}

## Müdürün bekleme yaşı (sn); bekliyorsa >= 0 değilse -1.
func _mudur_yas(mid: String) -> float:
	for f in model.get("floors", []):
		for m in f.get("managers", []):
			if String(m.get("id", "")) == mid:
				return Bekleme.yas_sn(m)
	return -1.0

const ROZET_PX := 11
const DIR_ROZET_W := 17.0
const DIR_ROZET_X := 18.0   # logo (x+9, r 7,5) bitişinin hemen sağı

## v10.1: Stüdyo Direktörü ★ rozeti (mor zemin, altın yıldız; yalnız simge, metin yok). Giriş anında 3x0,35 sn parlar (altın zemin, mor yıldız + halka).
func _dir_rozeti(c: CanvasItem, pos: Vector2, giris: Dictionary, now: int) -> Rect2:
	var r := Rect2(pos, Vector2(DIR_ROZET_W, Yazi.yuk(ROZET_PX) + 4.0))
	var parla := not giris.is_empty() and OlayGorsel.flash_acik(giris, now)
	if parla:
		Yazi.kutu(c, r.grow(3.0), Color(DIR_ALTIN.r, DIR_ALTIN.g, DIR_ALTIN.b, 0.45), 8.0)
	Yazi.kutu(c, r, DIR_ALTIN if parla else DIR_MOR, 5.0, Color(0.1, 0.1, 0.15, 0.9), 1.0)
	Yazi.ikon(c, "yildiz", r.get_center(), 5.2, DIR_MOR if parla else DIR_ALTIN, DIR_ALTIN if parla else DIR_MOR)
	return r

func _kucuk_rozet_w(metin: String) -> float:
	return 6.0 + 12.0 + (3.0 + Yazi.olc(metin, ROZET_PX) if metin != "" else 0.0) + 6.0

## Küçük rozet: [simge] metin. Zemin bg, yazı/simge okunur renkte. Dikdörtgeni döner.
func _kucuk_rozet(c: CanvasItem, pos: Vector2, ikon: String, metin: String, bg: Color, kenar := Color(0.1, 0.1, 0.15, 0.9)) -> Rect2:
	var ink := Yazi.yazi_rengi(bg)
	var h := Yazi.yuk(ROZET_PX) + 4.0
	var r := Rect2(pos, Vector2(_kucuk_rozet_w(metin), h))
	Yazi.kutu(c, r, bg, 5.0, kenar, 1.0)
	var im := r.position + Vector2(12.0, h * 0.5)
	if ikon == "cark":
		_cark_ciz(c, im, 5.0, ink)
	else:
		Yazi.ikon(c, ikon, im, 4.4, ink, bg)
	if metin != "":
		Yazi.yaz(c, metin, r.position + Vector2(21.0, 2.0), ROZET_PX, ink, bg)
	return r

## Kat plakası: bekleyen rozeti (kum saati + en eski bekleme yaşı); yaşlı bekleyen 2× hızlı nabız atar (≤ 5 fps çizim içinde).
func _bekle_rozeti(c: CanvasItem, pos: Vector2, metin: String, sn: float) -> Rect2:
	var bg := Bekleme.renk(sn)
	var per := Bekleme.nabiz_sn(sn)
	var faz := fmod(float(_tick) * 0.2, per) / per
	var r := Rect2(pos, Vector2(_kucuk_rozet_w(metin), Yazi.yuk(ROZET_PX) + 4.0))
	if faz < 0.5:   # nabız: yalnız rozet dışında ince halka (metnin üstüne çizilmez)
		Yazi.kutu(c, r.grow(3.0), Color(0, 0, 0, 0), 8.0, Color(bg.r, bg.g, bg.b, 0.55), 2.0)
	return _kucuk_rozet(c, pos, "kum", metin, bg)

## Arka plan komutu rozeti: dişli + "arka plan" (soluk mavi-gri; kehribar bekleme rengiyle karışmaz).
func _arka_rozeti(c: CanvasItem, pos: Vector2, metin: String) -> Rect2:
	return _kucuk_rozet(c, pos, "cark", metin, Color("9fb0d0"))

## Dişli: halka + 4 diş (yalnız çizgi/daire; Yazi.ikon'a dokunmadan).
func _cark_ciz(c: CanvasItem, m: Vector2, s: float, renk: Color) -> void:
	c.draw_arc(m, s * 0.62, 0.0, TAU, 16, renk, 2.0, true)
	for i in 8:
		var a := float(i) * TAU / 8.0
		c.draw_line(m + Vector2(cos(a), sin(a)) * s * 0.7, m + Vector2(cos(a), sin(a)) * s * 1.05, renk, 2.0)

## Gizli kat çipi: "N kat daha" (+ bekleyen varsa "· [kum] 14 dk" en yaşlı bekleme, kehribar).
func _ok_genislik(n: int, oz: Dictionary) -> float:
	var w := 30.0 + Yazi.olc(Dil.t("%d kat daha") % n, 13) + 12.0
	if int(oz["bekleyen"]) > 0:
		w += 14.0 + 16.0 + Yazi.olc(Bekleme.yas_metni(float(oz["en_eski_sn"])), 12) + 2.0
	return maxf(104.0, minf(w, W - 12.0))

func _ok_ust_konum(w: float) -> Vector2:
	var varsayilan := Vector2(6.0, 8.0)
	if app == null or not ("_dugme_goster" in app) or float(app.get("_dugme_goster")) <= 0.0:
		return varsayilan
	if not app.has_method("_dugme_satir_rect"):
		return varsayilan
	var dr: Rect2 = app.call("_dugme_satir_rect")
	if dr.size.x <= 0.0:
		return varsayilan
	var dr_g := dr.grow(4.0)
	if not Rect2(varsayilan, Vector2(w, 30.0)).intersects(dr_g):
		return varsayilan
	var nr := tabela_rect().grow(6.0)
	var sag := Vector2(W - w - 6.0, maxf(dr.end.y + 4.0, 48.0))
	if not Rect2(sag, Vector2(w, 30.0)).intersects(nr) and not Rect2(sag, Vector2(w, 30.0)).intersects(dr_g):
		return sag
	var sol := Vector2(6.0, maxf(dr.end.y + 4.0, 48.0))
	if not Rect2(sol, Vector2(w, 30.0)).intersects(nr) and not Rect2(sol, Vector2(w, 30.0)).intersects(dr_g):
		return sol
	return Vector2(W - w - 6.0, nr.end.y + 4.0)

func ok_ust_yenile() -> void:
	if _ok_ust_n > 0:
		var uw := _ok_genislik(_ok_ust_n, _ok_ust_ozet)
		_ok_ust = Rect2(_ok_ust_konum(uw), Vector2(uw, 30.0))
	else:
		_ok_ust = Rect2()
	if _ovr != null:
		_ovr.queue_redraw()

func _ok_plaka(c: CanvasItem, r: Rect2, ik: String, n: int, oz: Dictionary, hv: bool, yon: int) -> void:
	var bekle := int(oz["bekleyen"]) > 0
	var sn := float(oz["en_eski_sn"])
	var amber := Bekleme.renk(sn) if bekle else Color("ffd23f")
	var kenar := amber if bekle else Color(1, 1, 1, 0.45)
	Yazi.kutu(c, r, Color("2a3358") if hv else Yazi.KOYU, 8.0, kenar, 2.0 if bekle else 1.5)
	Yazi.ikon(c, ik, r.position + Vector2(16, 15), 6.0, Color("cfe0ff"))
	var t1 := Dil.t("%d kat daha") % n
	var w1 := Yazi.yaz(c, t1, r.position + Vector2(30, 5), 13, Color.WHITE, Yazi.KOYU, r.size.x - 40.0)
	var metin := t1
	if bekle:
		var yas := Bekleme.yas_metni(sn)
		var kx := r.position.x + 30.0 + w1 + 8.0
		Yazi.ikon(c, "kum", Vector2(kx + 5.0, r.position.y + 15.0), 5.0, amber, Yazi.KOYU)
		Yazi.yaz(c, yas, Vector2(kx + 14.0, r.position.y + 6.0), 12, amber, Yazi.KOYU)
		metin = "%s · %s" % [t1, yas]
	ok_kayit.append({"yon": yon, "rect": r, "metin": metin, "bekle": bekle})

## Neon tabelanın ekran dikdörtgeni (çizimden bağımsız; düğme sırası ve ipucu plakası bunu örtmez). Boşsa çatı yok.
func tabela_rect() -> Rect2:
	if _cati == null or kamera == null:
		return Rect2()
	return _neon_rect(_ap(_cati.to_global(_cati.get_meta("tabela"))))

func _neon_rect(m: Vector2) -> Rect2:
	var hh := int(saat)
	var mm := int((saat - hh) * 60.0)
	var w := Yazi.olc("OVERTIME", 17) + Yazi.olc("%02d:%02d" % [hh, mm], 12) + 38.0
	return Rect2(m - Vector2(w * 0.5, 17), Vector2(w, 34))

func _neon(c: CanvasItem, m: Vector2) -> void:
	var gece := _gece > 0.5
	var t1 := "OVERTIME"
	var hh := int(saat)
	var mm := int((saat - hh) * 60.0)
	var t2 := "%02d:%02d" % [hh, mm]
	var w1 := Yazi.olc(t1, 17)
	var r := _neon_rect(m)
	_tabela_r = r
	var bg := Color("12142a")
	var neon := Color("ff7ee0") if gece else Color("d6dcf5")
	if gece:
		for i in 4:
			Yazi.kutu(c, r.grow(2.0 + i * 3.0), Color(1.0, 0.35, 0.85, 0.07), 10.0 + i * 3.0)
	Yazi.kutu(c, r, bg, 8.0, neon if gece else Color("6b7597"), 2.0)
	var tp := r.position + Vector2(12, (r.size.y - Yazi.yuk(17)) * 0.5)
	Yazi.yaz(c, t1, tp, 17, neon, bg)
	Yazi.yaz(c, t2, r.position + Vector2(24.0 + w1, (r.size.y - Yazi.yuk(12)) * 0.5 + 1), 12, Color("ffe08a") if gece else Color("b9c2e0"), bg)

# ---------------------------------------------------------------- v8 B3: yoğunluk görselleri
func _yogunluk_ciz(c: CanvasItem) -> void:
	if _cati == null or _katlar.is_empty():
		return
	match seviye:
		"sakin":
			if gorunum_tipi == "kesit":
				_los_pencereler(c)   # kapalı/karma: cephe pencereleri zaten loş
			_kuslar(c)
		"yogun":
			_tik_parcaciklari(c, 4)
		"haldir":
			_tik_parcaciklari(c, 8)
			_busy_neon(c)
			_anten_isik(c)
	if gece_modu:
		_gece_lambalari(c)

## Sakin: cephe pencereleri loş (yarı saydam koyu perde).
func _los_pencereler(c: CanvasItem) -> void:
	for k in _katlar:
		c.draw_colored_polygon(k["front"], Color(0.04, 0.06, 0.16, 0.26))
		c.draw_colored_polygon(k["side"], Color(0.04, 0.06, 0.16, 0.30))

## Sakin: çatıda iki kuş (biri ara sıra sekiyor).
func _kuslar(c: CanvasItem) -> void:
	# neon tabelanın üst kenarına tüner (tabela yoksa çatı)
	var taban := _ap(_cati.to_global(Vector3(PlazaP.PW * 0.43, 0.12, PlazaP.PD * 0.1)))
	if _tabela_r.size.x > 0.0:
		taban = Vector2(_tabela_r.position.x + 34.0, _tabela_r.position.y + 1.0)
	for i in 2:
		var b := taban + Vector2(i * 52.0, 0.0)
		if i == 0 and (_tick / 6) % 3 == 0:
			b.y -= 2.0
		c.draw_rect(Rect2(b + Vector2(-5, -6), Vector2(11, 7)), Color(1, 1, 1, 0.7))   # açık kenar (koyu gökyüzünde de görünsün)
		c.draw_rect(Rect2(b + Vector2(-4, -5), Vector2(9, 5)), KUS_RENK)
		c.draw_rect(Rect2(b + Vector2(3, -8), Vector2(4, 4)), KUS_RENK)
		c.draw_rect(Rect2(b + Vector2(7, -7), Vector2(2, 1)), Color("ff9a3a"))
		c.draw_rect(Rect2(b + Vector2(-7, -5), Vector2(3, 2)), KUS_RENK)
		c.draw_rect(Rect2(b + Vector2(-1, 0), Vector2(1, 3)), Color("ff9a3a"))
		c.draw_rect(Rect2(b + Vector2(2, 0), Vector2(1, 3)), Color("ff9a3a"))

## v9.5: nokta herhangi bir kat plakası/rozet dikdörtgeninde mi (parçacıklar yazının üstüne binmesin).
func _plakada(p: Vector2) -> bool:
	for pk in plaka_kayit:
		for r in pk["rects"]:
			if (r as Rect2).grow(4.0).has_point(p):
				return true
	return false

## Yoğun: her katın cephesinden yukarı çıkan piksel "tık" parçacıkları.
func _tik_parcaciklari(c: CanvasItem, adet: int) -> void:
	for ki in _katlar.size():
		var f: PackedVector2Array = _katlar[ki]["front"]
		for i in adet:
			var u := fposmod(float(i * 53 + ki * 29) * 0.0191 + 0.07, 0.86) + 0.07
			var v := fposmod(float(_tick + i * 3 + ki) * 0.2, 1.0)
			var alt := f[0].lerp(f[1], u)
			var ust := f[3].lerp(f[2], u)
			var p := alt.lerp(ust, 0.12 + 0.7 * v)
			if _plakada(p):
				continue
			var a := 1.0 - v * 0.8
			c.draw_rect(Rect2(p + Vector2(-2, -2), Vector2(7, 7)), Color(0.1, 0.1, 0.15, 0.75 * a))
			c.draw_rect(Rect2(p, Vector2(3, 3)), Color(1.0, 0.89, 0.48, a) if i % 2 == 0 else Color(0.7, 0.95, 1.0, a))

## Haldır huldur: binanın yanında yanıp sönen "BUSY!" neonu.
func _busy_neon(c: CanvasItem) -> void:
	var ap := _ap(Vector3(PlazaP.PW * 0.5 + 1.4, PlazaP.LH + maxi(_katlar.size(), 1) * PlazaP.KH * 0.55, 0.0))
	var t := "BUSY!"
	var w := Yazi.olc(t, 17) + 22.0
	var h := Yazi.yuk(17) + 10.0
	var r := Rect2(Vector2(clampf(ap.x - w * 0.5, 4.0, W - w - 4.0), ap.y - h * 0.5), Vector2(w, h))
	var acik := (_tick / 2) % 2 == 0
	var bg := Color("2a0f1c")
	if acik:
		for i in 4:
			Yazi.kutu(c, r.grow(2.0 + i * 3.0), Color(1.0, 0.2, 0.45, 0.08), 9.0 + i * 3.0)
	Yazi.kutu(c, r, bg, 8.0, Color("ff4d7d") if acik else Color("6b2a40"), 2.5)
	if acik:
		Yazi.yaz(c, t, r.position + Vector2(11, 5), 17, Color("ffd0dc"), bg)

func _anten_isik(c: CanvasItem) -> void:
	if _led == null:
		return
	var p := _ap((_led as Node3D).global_position)
	if _tick % 2 == 0:
		c.draw_circle(p, 9.0, Color(1.0, 0.2, 0.2, 0.28))
		c.draw_circle(p, 4.5, Color(1.0, 0.35, 0.3, 0.8))

## Gece mesaisi: çalışanın masasında sıcak lamba ışığı; "z" yalnız TEK boştaki kişide, ara sıra (çalışanda asla; en çok 1).
var z_cizilen := 0   ## son çizimde "z" sayısı (test)
func _gece_lambalari(c: CanvasItem) -> void:
	z_cizilen = 0
	_z_rect = Rect2()
	var z_rect := Rect2()
	var z_en := -1
	for k in _katlar:
		if not _kisiler_gorunur(k):
			continue
		var kj := 0
		for e in k["kisiler"]:
			var r: Rect2 = e["rect"]
			var kd: Dictionary = e["kd"]
			kj += 1
			if String(kd.get("durum", "")) == "working":
				var lp := Vector2(r.end.x + 3.0, r.position.y + r.size.y * 0.5)
				c.draw_circle(lp, 11.0, Color(1.0, 0.82, 0.4, 0.16))
				c.draw_circle(lp, 6.0, Color(1.0, 0.85, 0.45, 0.35))
				c.draw_circle(lp, 2.5, Color(1.0, 0.95, 0.7, 0.95))
			elif not bool(kd.get("bekle", false)) and String(kd.get("durum", "")) != "delegating":
				var pri := _karis(int(k["tohum"]), kj)   # kararlı seçim: aday arasından tek kişi
				if z_en < 0 or pri < z_en:
					z_en = pri
					z_rect = r
	if z_en >= 0 and (_tick / 12) % 3 != 0:   # ara sıra görünür (~%66, yavaş)
		var zp := Vector2(z_rect.get_center().x + 10.0, z_rect.position.y - 4.0 - float((_tick / 3) % 3) * 2.0)
		# v9.5: "z" hiçbir kat plakası / rozeti / olay rozeti / neonla kesişmesin: aday konumlar denenir (yukarı, aşağı, yana), hiçbiri uymazsa çizilmez.
		var engel: Array = []
		for pk in plaka_kayit:
			for pr in pk["rects"]:
				engel.append((pr as Rect2).grow(2.0))
		for rk in rozet_kayit.values():
			engel.append((rk as Rect2).grow(2.0))
		if _tabela_r.size.x > 0.0:
			engel.append(_tabela_r.grow(2.0))
		var secilen := Vector2(-1e9, -1e9)
		for off in [Vector2(0, 0), Vector2(0, 16), Vector2(0, 30), Vector2(-24, 0), Vector2(18, 10), Vector2(-24, 22), Vector2(0, -14), Vector2(0, 44)]:
			var q: Vector2 = zp + off
			var zr := Rect2(q - Vector2(9, 9), Vector2(18, 18))
			if zr.position.x < 2.0 or zr.end.x > W - 2.0 or zr.position.y < 2.0 or zr.end.y > H - 2.0:
				continue
			var ok := true
			for e in engel:
				if zr.intersects(e):
					ok = false
					break
			if ok:
				secilen = q
				break
		if secilen.x > -1e8:
			Yazi.kutu(c, Rect2(secilen - Vector2(8, 8), Vector2(16, 16)), Yazi.KOYU, 5.0, Color(1, 1, 1, 0.5), 1.0)
			Yazi.ikon(c, "z", secilen, 3.8, Color("cfe0ff"))
			_z_rect = Rect2(secilen - Vector2(8, 8), Vector2(16, 16))
			z_cizilen = 1

# ---------------------------------------------------------------- v8b: olay anı (yanıp sönme, balon, rozet)
## Durum OlayGorsel'de (app.olay_gorsel); burada yalnız zamanlayıcı + çizim. Yanıp sönme penceresinde 20 fps, sonrasında ≤ 5 fps.
func olay_basla() -> void:
	_og_zamanla()

func _og_zamanla() -> void:
	if og == null:
		return
	if _og_tm == null:
		_og_tm = Timer.new()
		_og_tm.timeout.connect(_og_tik)
		add_child(_og_tm)
	var now := OlayGorsel.simdi_ms()
	var hz := og.hizli_mi(now) or _dir_hizli(now)
	_og_tm.wait_time = 0.05 if hz else 0.2
	if _og_tm.is_stopped() and not (og.bos() and _dir_giris.is_empty()):
		_og_tm.start()
	_og_hizli_ayarla(hz)
	if _ovr:
		_ovr.queue_redraw()

func _og_hizli_ayarla(h: bool) -> void:
	if h == _og_hizli:
		return
	_og_hizli = h
	if app != null and app.has_method("hizli"):
		app.hizli(h)

func _og_tik() -> void:
	if og == null:
		_og_tm.stop()
		_og_hizli_ayarla(false)
		return
	var now := OlayGorsel.simdi_ms()
	og.temizle(now)
	_dir_temizle(now)
	var hz := og.hizli_mi(now) or _dir_hizli(now)
	_og_tm.wait_time = 0.05 if hz else 0.2
	_og_hizli_ayarla(hz)
	var im := og.imza(now) + _dir_imza(now)
	if im != _og_imza and _ovr and is_visible_in_tree():   # yalnız görünür durum değişince (geçiş / nabız) yeniden çiz
		_og_imza = im
		if _og_hizli or not _bekleyen_var:   # bekleyen katta ilerle() zaten 5 fps çizer: nabız onunla birleşir
			_ovr.queue_redraw()
	if og.bos() and _dir_giris.is_empty():
		_og_tm.stop()
		_og_hizli_ayarla(false)

## Kat kaydının müdür kimlikleri.
func _kat_mid(k: Dictionary) -> Dictionary:
	var s := {}
	for e in k["kisiler"]:
		s[String(e["kd"]["mid"])] = true
	return s

## Bir katın olay kayıtları (müdür kimliğine göre).
func kat_olaylari(k: Dictionary) -> Array:
	var out: Array = []
	if og == null:
		return out
	var mids := _kat_mid(k)
	for a in og.kayitlar:
		var r: Dictionary = og.kayitlar[a]
		if not bool(r["global"]) and mids.has(String(r["mid"])):
			out.append(r)
	return out

## Katın ekran dikdörtgeni (ön yüz çokgeninin sınırı); test ve balon yerleşimi için.
func kat_rect(key: String) -> Rect2:
	for k in _katlar:
		if String(k["key"]) == key:
			var fp: PackedVector2Array = k["front"]
			var r := Rect2(fp[0], Vector2.ZERO)
			for p in fp:
				r = r.expand(p)
			return r
	return Rect2()

## Katın ön yüz çokgeni (ekran koordinatı; yanıp sönme bu çokgeni boyar). Test ölçümü bunun içinde yapılır.
func kat_on(key: String) -> PackedVector2Array:
	for k in _katlar:
		if String(k["key"]) == key:
			return k["front"]
	return PackedVector2Array()

func kat_key_of_mid(mid: String) -> String:
	for k in _katlar:
		if _kat_mid(k).has(mid):
			return String(k["key"])
	return ""

func _olay_ciz(c: CanvasItem) -> void:
	balon_kayit = []
	rozet_kayit = {}
	if (og == null or og.bos()) and _dir_giris.is_empty():
		return
	var now := OlayGorsel.simdi_ms()
	var balonlar: Array = []
	if og == null:
		return
	for k in _katlar:
		var fp: PackedVector2Array = k["front"]
		var sp: PackedVector2Array = k["side"]
		for r in kat_olaylari(k):
			var rk := OlayGorsel.renk(String(r["tur"]))
			if OlayGorsel.flash_acik(r, now):
				if _cephe_kapali(k):   # v9a: kapalı bina: yanıp sönme cephe pencerelerinde
					for pq in k["pen"]:
						c.draw_colored_polygon(pq, Color(rk.r, rk.g, rk.b, 0.92))
				else:
					c.draw_colored_polygon(fp, Color(rk.r, rk.g, rk.b, 0.86))
					c.draw_colored_polygon(sp, Color(rk.r, rk.g, rk.b, 0.86))
				c.draw_polyline(PackedVector2Array([fp[0], fp[1], fp[2], fp[3], fp[0]]), rk, 3.0, true)
			if OlayGorsel.balon_acik(r, now):
				balonlar.append([k, r])
			if OlayGorsel.rozet_acik(r, now) and OlayGorsel.yas_sn(r, now) >= OlayGorsel.FLASH_SN * 2.0 * float(OlayGorsel.FLASH_ADET):
				_rozet_ciz(c, fp, r, now)
	for a in og.kayitlar:
		var g: Dictionary = og.kayitlar[a]
		if bool(g["global"]) and OlayGorsel.balon_acik(g, now):
			balonlar.append([null, g])
	for dmid in _dir_giris:   # v10.1: direktör giriş balonu (10 sn; yanıp sönme rozette)
		var dr: Dictionary = _dir_giris[dmid]
		if OlayGorsel.balon_acik(dr, now):
			for k2 in _katlar:
				if String(k2.get("direktor", "")) == String(dmid):
					balonlar.append([k2, dr])
					break
	var kullanilan: Array = []
	for b in balonlar:
		_balon_ciz(c, b[0], b[1], kullanilan)

## Kalıcı rozet: katın sağ üst kenarında simge + metin; 4 sn'de bir hafif nabız.
func _rozet_ciz(c: CanvasItem, fp: PackedVector2Array, r: Dictionary, now: int) -> void:
	var tur := String(r["tur"])
	var rk := OlayGorsel.renk(tur)
	var ink := Yazi.yazi_rengi(rk)
	var et := OlayGorsel.etiket(tur)
	if tur == "bekliyor":   # v10a: rozet de yaşı gösterir ("BEKLİYOR · 14 dk")   # dil: yok
		var ys := _mudur_yas(String(r["mid"]))
		if ys >= 60.0:
			et += " · " + Bekleme.yas_metni(ys)
	var w := 8.0 + 12.0 + 4.0 + Yazi.olc(et, 11) + 8.0
	var h := Yazi.yuk(11) + 6.0
	var rr := Rect2(fp[2].x + 6.0, fp[2].y + 10.0, w, h)   # katın sağ üst kenarı: bina dışına, yan duvar üstüne taşar
	rr.position.x = clampf(rr.position.x, 2.0, W - w - 2.0)
	var nb := OlayGorsel.nabiz(r, now)
	if nb > 0.0:
		Yazi.kutu(c, rr.grow(2.0 + 4.0 * nb), Color(rk.r, rk.g, rk.b, 0.35 * nb), h * 0.5 + 4.0)
	Yazi.kutu(c, rr, rk, h * 0.5, Color(0.1, 0.1, 0.15, 0.9), 1.0)
	rozet_kayit[String(r["mid"])] = rr
	Yazi.ikon(c, OlayGorsel.simge(tur), rr.position + Vector2(14.0, h * 0.5), 4.6, ink, rk)
	Yazi.yaz(c, et, rr.position + Vector2(24.0, (h - Yazi.yuk(11)) * 0.5), 11, ink, rk)

## Balon (10 sn): katın yanında; binanın (pencerenin) dışına taşmaz, gerekirse yukarı/aşağı kayar.
func _balon_ciz(c: CanvasItem, k, r: Dictionary, kullanilan: Array) -> void:
	var tur := String(r["tur"])
	var rk := OlayGorsel.renk(tur)
	var ink := Yazi.yazi_rengi(rk)
	var metin := OlayGorsel.balon_metni(r)
	var dir_b := bool(r.get("direktor", false))
	var metin_kayit := ""
	if dir_b:   # v10.1: direktör giriş metni (★ önekli): fontta yıldız yok; metin yıldızsız çizilir, simge dairesi altın yıldız (mor zemin)
		metin_kayit = String(r["metin"])
		metin = metin_kayit.trim_prefix("★ ")
		rk = DIR_MOR
		ink = DIR_ALTIN
	if tur == "bekliyor":   # v10a: "Ada · Seni bekliyor · 14 dk: soru"
		var ys := _mudur_yas(String(r["mid"]))
		if ys >= 60.0 and metin.find(Dil.t("Seni bekliyor:")) >= 0:
			metin = metin.replace(Dil.t("Seni bekliyor:"), Dil.t("Seni bekliyor · %s:") % Bekleme.yas_metni(ys))
	var tw := 250.0
	var satir := Yazi.sar(metin, 12, tw, 3)
	var lh := Yazi.yuk(12) + 1.0
	var bw := tw + 44.0
	var bh := maxf(lh * satir.size() + 14.0, 34.0)
	var by := 8.0
	var kat_orta := Vector2(W * 0.5, 40.0)
	if k != null:
		var fp: PackedVector2Array = k["front"]
		var rc := Rect2(fp[0], Vector2.ZERO)
		for p in fp:
			rc = rc.expand(p)
		kat_orta = rc.get_center()
		# bina dar: balon yanda sığmaz, yanıp sönen katı örtmesin diye katın hemen altına (sığmazsa üstüne) kayar; kuyruk kata bakar
		by = rc.end.y + 6.0
		if by + bh > H - 4.0:
			by = rc.position.y - bh - 6.0
	by = clampf(by, 4.0, H - bh - 4.0)
	var bx := W - bw - 6.0
	var br := Rect2(bx, by, bw, bh)
	var deneme := 0
	while deneme < 8:
		var cak := false
		var engeller: Array = kullanilan.duplicate()
		if _lobi_blok.size.x > 0.0:
			engeller.append(_lobi_blok.grow(3.0))   # v9a: balon lobi / Puantaj tabelasını örtmesin
		for u in engeller:
			if br.grow(2.0).intersects(u):
				cak = true
				br.position.y = (u as Rect2).end.y + 4.0
				break
		if br.end.y > H - 4.0:
			br.position.y = maxf(4.0, (kullanilan[0] as Rect2).position.y - bh - 4.0) if not kullanilan.is_empty() else 4.0
		if not cak:
			break
		deneme += 1
	kullanilan.append(br)
	balon_kayit.append({"mid": String(r["mid"]), "kat_key": String(k["key"]) if k != null else "", "rect": br, "metin": (metin_kayit if dir_b else metin), "tur": tur, "direktor": dir_b})
	# kuyruk (kata doğru)
	var ty := clampf(kat_orta.y, br.position.y + 10.0, br.end.y - 10.0)
	c.draw_colored_polygon(PackedVector2Array([Vector2(br.position.x + 1.0, ty - 7.0), Vector2(br.position.x - 9.0, ty), Vector2(br.position.x + 1.0, ty + 7.0)]), rk)
	Yazi.kutu(c, br, Color(Yazi.KOYU.r, Yazi.KOYU.g, Yazi.KOYU.b, 0.97), 10.0, rk, 2.0)
	var ic := Vector2(br.position.x + 18.0, br.position.y + 18.0)
	c.draw_circle(ic, 11.0, rk)
	Yazi.ikon(c, OlayGorsel.simge(tur), ic, 5.2, ink, rk)
	for i in satir.size():
		Yazi.yaz(c, String(satir[i]), Vector2(br.position.x + 36.0, br.position.y + 7.0 + i * lh), 12, Color.WHITE, Yazi.KOYU)

## Test: son çizilen gece "z" dikdörtgeni (boş = çizilmedi).
func z_rect() -> Rect2:
	return _z_rect

# ---------------------------------------------------------------- v10.1: Stüdyo Direktörü giriş anı
## Giriş anı: kat ★ rozeti 3 x 0,35 sn parlar + 10 sn balon "★ The Director is in". Ses/kart/öne getirme YOK (çağıran uygulama.gd).
## Kayıt OlayGorsel kayıtlarının biçimindedir (t0, tur...) ama OlayGorsel'e eklenmez: zaman yardımcıları statik, durum burada.
func direktor_giris_basla(mid: String, ad: String) -> void:
	_dir_giris[mid] = {"tur": "gun_sonu", "mid": mid, "ad": ad, "t0": OlayGorsel.simdi_ms(), "metin": Dil.t("★ Direktör geldi"), "direktor": true, "global": false, "goruldu": false}
	_og_zamanla()

func direktor_giris_say() -> int:
	return _dir_giris.size()

func _dir_hizli(now: int) -> bool:
	for a in _dir_giris:
		if OlayGorsel.hizli(_dir_giris[a], now):
			return true
	return false

func _dir_temizle(now: int) -> void:
	var sil: Array = []
	for a in _dir_giris:
		if not OlayGorsel.balon_acik(_dir_giris[a], now):
			sil.append(a)
	for a in sil:
		_dir_giris.erase(a)

func _dir_imza(now: int) -> String:
	var s := ""
	for a in _dir_giris:
		s += "|d%s:%d%d" % [a, int(OlayGorsel.flash_acik(_dir_giris[a], now)), int(OlayGorsel.balon_acik(_dir_giris[a], now))]
	return s

## Katın tam ekran dikdörtgeni: ön yüz + yan duvar (hover kartı bunu asla örtmez).
func kat_rect_tam(key: String) -> Rect2:
	for k in _katlar:
		if String(k["key"]) == key:
			var r := Rect2((k["front"] as PackedVector2Array)[0], Vector2.ZERO)
			for p in k["front"]:
				r = r.expand(p)
			for p in k["side"]:
				r = r.expand(p)
			return r
	return Rect2()

## Kat plakasının dikdörtgeni (son çizimden; hover kartı sol kenarı buna hizalar). Yoksa boş.
func plaka_rect(key: String) -> Rect2:
	for e in plaka_kayit:
		if String(e["key"]) == key:
			return e["plaka"]
	return Rect2()

## v10.2: kat zinciri {d: direktör, s: şerit, w: çalışan işçi}; direktör de şerit de yoksa {} (çip yok).
var _zincir_onb: Dictionary = {}   # v10.2: kat anahtarı -> zincir çipi; veri turunda temizlenir (çizim başına Zincir.ozet yok)

func _kat_zincir(key: String) -> Dictionary:
	if not _zincir_onb.has(key):
		_zincir_onb[key] = _kat_zincir_hesap(key)
	return _zincir_onb[key]

func _kat_zincir_hesap(key: String) -> Dictionary:
	for f in model.get("floors", []):
		if String(f.get("key", "")) == key:
			var o := Zincir.ozet(f, Bekleme.simdi())
			var d := (o["direktorler"] as Array).size()
			var s := (o["seritler"] as Array).size()
			if d == 0 and s == 0:
				return {}
			return {"d": d, "s": s, "w": int(o["calisan_isci"])}
	return {}

## Çip parçaları: direktör (varsa, ★), şerit (varsa), çalışan işçi (her zaman). Sıfır olan direktör/şerit çizilmez.
func _zincir_parcalar(zo: Dictionary) -> Array:
	var p: Array = []
	if int(zo["d"]) > 0:
		p.append({"y": true, "n": int(zo["d"])})
	if int(zo["s"]) > 0:
		p.append({"y": false, "n": int(zo["s"])})
	p.append({"y": false, "n": int(zo["w"])})
	return p

func _zincir_metin(zo: Dictionary) -> String:
	var t: Array = []
	for q in _zincir_parcalar(zo):
		t.append(("★" if q["y"] else "") + str(q["n"]))
	return " ▸ ".join(t)

func _zincir_w(zo: Dictionary) -> float:
	var w := 6.0 + 6.0
	var i := 0
	for q in _zincir_parcalar(zo):
		if i > 0:
			w += 5.0 + 6.0 + 5.0
		if q["y"]:
			w += 13.0
		w += Yazi.olc(str(q["n"]), ROZET_PX)
		i += 1
	return w

## Zincir çipi "★1 ▸ 3 ▸ 7" (direktör/şerit yoksa o parça düşer): koyu zemin, altın vektör ★, açık ▸ üçgenler, beyaz sayılar.
func _zincir_cipi(c: CanvasItem, pos: Vector2, zo: Dictionary) -> Rect2:
	var h := Yazi.yuk(ROZET_PX) + 4.0
	var r := Rect2(pos, Vector2(_zincir_w(zo), h))
	Yazi.kutu(c, r, Yazi.KOYU, 5.0, Color(1, 1, 1, 0.35), 1.0)
	var cy := r.position.y + h * 0.5
	var x := r.position.x + 6.0
	var i := 0
	for q in _zincir_parcalar(zo):
		if i > 0:
			var tx := x + 5.0
			c.draw_colored_polygon(PackedVector2Array([Vector2(tx, cy - 3.5), Vector2(tx + 5.0, cy), Vector2(tx, cy + 3.5)]), Color("c9d2ea"))
			x = tx + 6.0 + 5.0
		if q["y"]:
			Yazi.ikon(c, "yildiz", Vector2(x + 5.5, cy), 5.0, DIR_ALTIN, Yazi.KOYU)
			x += 13.0
		var t := str(q["n"])
		Yazi.yaz(c, t, Vector2(x, r.position.y + 2.0), ROZET_PX, Color.WHITE, Yazi.KOYU)
		x += Yazi.olc(t, ROZET_PX)
		i += 1
	return r

## v10.2: kat plakasındaki bekleme rozeti için "kimde": en eski bekleyenin serit_harf'i; yoksa ad'ın ilk sözcüğü (<= 8 karakter).
func _bekleyen_etiketi(key: String) -> String:
	for f in model.get("floors", []):
		if String(f.get("key", "")) != key:
			continue
		var en: Dictionary = {}
		var en_y := -1.0
		for m in f.get("managers", []):
			var y := Bekleme.yas_sn(m)
			if y >= 0.0 and y > en_y:
				en_y = y
				en = m
		if en.is_empty():
			return ""
		var h := String(en.get("serit_harf", ""))
		if h != "":
			return h
		var ad := String(en.get("ad", en.get("title", ""))).strip_edges()
		var ilk := ad.split(" ")[0] if ad != "" else ""
		return ilk.substr(0, 8)
	return ""
