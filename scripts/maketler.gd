class_name Maketler
extends RefCounted
## v9.2 şirket maketleri: kodla low-poly (Modeller.p/grup/mat). Yalnız statik fonksiyonlar.
## Arayüz: temalar() boyut() kur() noktalar() etkilesim() sus()  (+ birak(kisi): kişi pozunu ayakta'ya geri alır)
## Konvansiyon: kök orijini ayak izinin merkezi, zemin y=0, ön yüz +Z. n = 5 fps kare sayacı (animasyonlar n'den deterministik).
## Kol hareketi: Modeller.kisi düğüm yapısı korunur; yalnız sh/el/ust/bas/hip/knee döndürülür, her çağrıda önce sıfırlanır (_sifirla).
## Kol için 2 eklemli IK (_uzan): hedef maket-yerel nokta. Aletler (kıstak, fırça...) maketin içinde durur, görünürlükle açılır.

const TEMALAR := ["bilardo", "pelus", "tezgah", "takvim", "plaza", "disli", "atari", "monitor", "telefon", "tahta"]
const BOYUT := {
	"bilardo": Vector2(1.8, 1.05), "pelus": Vector2(1.5, 1.1), "tezgah": Vector2(1.8, 0.95), "takvim": Vector2(1.7, 0.5),
	"plaza": Vector2(1.3, 1.1), "disli": Vector2(1.5, 0.6), "atari": Vector2(1.0, 1.0), "monitor": Vector2(1.7, 0.85),
	"telefon": Vector2(1.0, 0.5), "tahta": Vector2(1.7, 0.5),
}
const YUKSEK := {
	"bilardo": 0.56, "pelus": 1.29, "tezgah": 1.24, "takvim": 1.28, "plaza": 1.3, "disli": 1.2,
	"atari": 1.3, "monitor": 1.25, "telefon": 1.25, "tahta": 1.2,
}
const L1 := 0.14
const L2 := 0.14
const METAL := Color("9aa3b0")
const KOYU := Color("2d3340")

static var _tx := {}   ## doku önbelleği

# ================================================================ kamu arayüzü
static func temalar() -> Array:
	return TEMALAR.duplicate()

static func boyut(tema: String) -> Vector2:
	return BOYUT.get(tema, Vector2(1.7, 0.5))

static func kur(tema: String, renk: Color) -> Node3D:
	if not BOYUT.has(tema):
		tema = "tahta"
	var r := Node3D.new()
	r.name = "Maket_" + tema
	var d := {"araclar": {}, "son": {}, "etk_n": -100}
	r.set_meta("tema", tema)
	r.set_meta("d", d)
	match tema:
		"bilardo": _kur_bilardo(r, d, renk)
		"pelus": _kur_pelus(r, d, renk)
		"tezgah": _kur_tezgah(r, d, renk)
		"takvim": _kur_takvim(r, d, renk)
		"plaza": _kur_plaza(r, d, renk)
		"disli": _kur_disli(r, d, renk)
		"atari": _kur_atari(r, d, renk)
		"monitor": _kur_monitor(r, d, renk)
		"telefon": _kur_telefon(r, d, renk)
		_: _kur_tahta(r, d, renk)
	_parlama(r, tema, renk, d)
	return r

static func _nk(x: float, z: float, yaw: float, rol: String) -> Dictionary:
	return {"pos": Vector3(x, 0, z), "yaw": yaw, "rol": rol}

## Çalışma noktaları (maket-yerel, ayak izinin dışında). yaw: kişinin yüzü maketi görsün (rotation.y).
static func noktalar(tema: String) -> Array:
	var P := PI
	match tema:
		"bilardo":
			return [_nk(0.35, 0.86, P, "test-kosucu"), _nk(-0.55, 0.86, P, "asset-ustasi"), _nk(1.2, 0.15, -P / 2.0, "uygulayici"), _nk(-1.2, 0.09, P / 2.0, "*")]
		"pelus":
			return [_nk(-0.31, 0.75, P, "asset-ustasi"), _nk(0.55, 0.75, P, "test-kosucu"), _nk(0.24, 0.75, P, "uygulayici"), _nk(-0.12, 0.75, P, "*")]
		"tezgah":
			return [_nk(-0.35, 0.6, P, "asset-ustasi"), _nk(0.69, 0.6, P, "test-kosucu"), _nk(1.25, 0.2, -P / 2.0, "uygulayici"), _nk(0.15, 0.6, P, "*")]
		"takvim":
			return [_nk(0.55, 0.4, P, "asset-ustasi"), _nk(-0.31, 0.4, P, "uygulayici"), _nk(-0.01, 0.4, P, "test-kosucu"), _nk(0.3, 0.4, P, "*")]
		"plaza":
			return [_nk(0.49, 0.88, P, "test-kosucu"), _nk(-0.16, 0.88, P, "asset-ustasi"), _nk(1.0, -0.19, -P / 2.0, "uygulayici"), _nk(0.11, 0.88, P, "*")]
		"disli":
			return [_nk(-0.19, 0.55, P, "uygulayici"), _nk(0.47, 0.55, P, "asset-ustasi"), _nk(0.81, 0.55, P, "test-kosucu"), _nk(-0.51, 0.55, P, "*")]
		"atari":
			return [_nk(0.0, 0.83, P, "uygulayici"), _nk(0.7, 0.83, P, "test-kosucu"), _nk(-0.75, 0.01, P / 2.0, "asset-ustasi"), _nk(0.75, 0.01, -P / 2.0, "*")]
		"monitor":
			return [_nk(0.0, 0.7, P, "uygulayici"), _nk(0.64, 0.7, P, "test-kosucu"), _nk(-0.4, 0.7, P, "asset-ustasi"), _nk(1.25, 0.1, -P / 2.0, "*")]
		"telefon":
			return [_nk(0.0, 0.38, P, "uygulayici"), _nk(0.55, 0.38, P, "test-kosucu"), _nk(-0.55, 0.38, P, "asset-ustasi"), _nk(0.27, 0.38, P, "*")]
	return [_nk(-0.36, 0.38, P, "uygulayici"), _nk(0.19, 0.38, P, "test-kosucu"), _nk(0.74, 0.38, P, "asset-ustasi"), _nk(-0.74, 0.38, P, "*")]

static func etkilesim(maket: Node3D, kisi: Node3D, rol: String, n: int) -> void:
	if not kisi.has_meta("p") or not maket.has_meta("d"):
		return
	var d: Dictionary = maket.get_meta("d")
	_sifirla(kisi)
	kisi.set_meta("ik_kalan", 0.0)
	d["etk_n"] = n
	match String(maket.get_meta("tema")):
		"bilardo": _e_bilardo(maket, kisi, d, rol, n)
		"pelus": _e_pelus(maket, kisi, d, rol, n)
		"tezgah": _e_tezgah(maket, kisi, d, rol, n)
		"takvim": _e_takvim(maket, kisi, d, rol, n)
		"plaza": _e_plaza(maket, kisi, d, rol, n)
		"disli": _e_disli(maket, kisi, d, rol, n)
		"atari": _e_atari(maket, kisi, d, rol, n)
		"monitor": _e_monitor(maket, kisi, d, rol, n)
		"telefon": _e_telefon(maket, kisi, d, rol, n)
		_: _e_tahta(maket, kisi, d, rol, n)

## Boşta süs (≤5 fps). seviye: sakin | normal | yogun | haldir (haldir'de parlar).
static func sus(maket: Node3D, n: int, seviye: String) -> void:
	if not maket.has_meta("d"):
		return
	var d: Dictionary = maket.get_meta("d")
	var aktif: bool = n - int(d["etk_n"]) <= 2
	for ad in d["son"]:
		if n - int(d["son"][ad]) > 2:
			(d["araclar"][ad] as Node3D).visible = false
	_parlama_guncelle(d, n, seviye)
	match String(maket.get_meta("tema")):
		"bilardo": _s_bilardo(d, n, aktif)
		"pelus": _s_pelus(d, n, aktif)
		"tezgah": _s_tezgah(d, n, aktif)
		"takvim": _s_takvim(d, n, aktif)
		"plaza": _s_plaza(d, n, aktif, seviye)
		"disli": _s_disli(d, n, aktif, seviye)
		"atari": _s_atari(d, n, aktif, seviye)
		"monitor": _s_monitor(d, n, aktif)
		"telefon": _s_telefon(d, n, aktif)
		_: _s_tahta(d, n, aktif)

## Ziyaret bitince kişiyi ayakta pozuna geri al.
static func birak(kisi: Node3D) -> void:
	if kisi.has_meta("p"):
		_sifirla(kisi)

# ================================================================ yardımcılar
static func _b(par: Node, pos: Vector3, s: Vector3, col: Color, o: Dictionary = {}) -> MeshInstance3D:
	return Modeller.p(par, "b", s, pos, col, o)

static func _c(par: Node, pos: Vector3, r: float, h: float, col: Color, o: Dictionary = {}) -> MeshInstance3D:
	return Modeller.p(par, "c", Vector3(r, h, 0), pos, col, o)

static func _s(par: Node, pos: Vector3, r: float, col: Color, o: Dictionary = {}) -> MeshInstance3D:
	return Modeller.p(par, "s", Vector3(r, 0, 0), pos, col, o)

static func _arac_ekle(r: Node3D, d: Dictionary, ad: String, node: Node3D) -> Node3D:
	node.visible = false
	node.name = "arac_" + ad
	r.add_child(node)
	d["araclar"][ad] = node
	return node

static func _arac(d: Dictionary, ad: String, n: int, goster: bool, poz: Vector3, rot: Vector3 = Vector3.ZERO) -> Node3D:
	var a: Node3D = d["araclar"][ad]
	a.visible = goster
	a.position = poz
	a.rotation_degrees = rot
	d["son"][ad] = n
	return a

static func _quad(par: Node, pos: Vector3, boy: Vector2, tex: Texture2D, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = boy
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	par.add_child(mi)
	return mi

static func _img(w: int, h: int, bg: Color) -> Image:
	var im := Image.create(w, h, false, Image.FORMAT_RGBA8)
	im.fill(bg)
	return im

static func _dik(im: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	im.fill_rect(Rect2i(x, y, w, h), c)

static func _doku(im: Image) -> ImageTexture:
	return ImageTexture.create_from_image(im)

# ---------------------------------------------------------------- kişi pozu / IK
static func _sifirla(kisi: Node3D) -> void:
	var k: Dictionary = kisi.get_meta("p")
	for h in k["hip"]:
		(h as Node3D).position.y = 0.30
		(h as Node3D).rotation_degrees = Vector3.ZERO
	for kn in k["knee"]:
		(kn as Node3D).rotation_degrees = Vector3.ZERO
	var ust: Node3D = k["ust"]
	ust.position.y = 0.30
	ust.rotation_degrees = Vector3.ZERO
	ust.scale = Vector3.ONE
	(k["bas"] as Node3D).rotation_degrees = Vector3.ZERO
	for i in 2:
		(k["sh"][i] as Node3D).rotation_degrees = Vector3(0, 0, -4.0 if i == 0 else 4.0)
		(k["el"][i] as Node3D).rotation_degrees = Vector3.ZERO

static func _durus(kisi: Node3D, egil: float, bas: float) -> void:
	var k: Dictionary = kisi.get_meta("p")
	(k["ust"] as Node3D).rotation_degrees.x = egil
	(k["bas"] as Node3D).rotation_degrees.x = bas

static func _cokme(kisi: Node3D) -> void:
	Modeller._otur(kisi.get_meta("p"), 0.17)

## Hedefe (maket-yerel) en yakın omuz: 0 = sd -1, 1 = sd +1.
static func _el(m: Node3D, kisi: Node3D, hedef: Vector3) -> int:
	if not (m.is_inside_tree() and kisi.is_inside_tree()):
		return 1
	var tl: Vector3 = kisi.to_local(m.to_global(hedef))
	return 0 if absf(tl.x + 0.19) < absf(tl.x - 0.19) else 1

## 2 eklemli IK: i. kolun eli maket-yerel hedefe uzanır (ust'un eğimi egil derece). Dönüş: ulaşılamayan mesafe (m).
static func _uzan(m: Node3D, kisi: Node3D, i: int, hedef: Vector3, egil: float) -> float:
	if not (m.is_inside_tree() and kisi.is_inside_tree()):
		return 0.0
	var k: Dictionary = kisi.get_meta("p")
	var ust: Node3D = k["ust"]
	var t: Vector3 = kisi.to_local(m.to_global(hedef))
	var sd := -1.0 if i == 0 else 1.0
	var a := deg_to_rad(egil)
	var s := Vector3(sd * 0.19, ust.position.y + 0.275 * cos(a), 0.275 * sin(a))
	var v := t - s
	var dist := v.length()
	var mx := L1 + L2 - 0.004
	var kalan := maxf(dist - mx, 0.0)
	dist = clampf(dist, 0.05, mx)
	var u := v.normalized()
	var beta := acos(clampf((L1 * L1 + dist * dist - L2 * L2) / (2.0 * L1 * dist), -1.0, 1.0))
	var phi := PI - acos(clampf((L1 * L1 + L2 * L2 - dist * dist) / (2.0 * L1 * L2), -1.0, 1.0))
	var ax := u.cross(Vector3.DOWN)
	if ax.length() < 0.01:
		ax = Vector3.RIGHT
	var ua := u.rotated(ax.normalized(), beta)
	var zeta := asin(clampf(ua.x, -1.0, 1.0))
	var th := atan2(-ua.z, -ua.y)
	(k["sh"][i] as Node3D).rotation_degrees = Vector3(rad_to_deg(th) - egil, 0, rad_to_deg(zeta))
	(k["el"][i] as Node3D).rotation_degrees = Vector3(-rad_to_deg(phi), 0, 0)
	kisi.set_meta("ik_kalan", maxf(float(kisi.get_meta("ik_kalan", 0.0)), kalan))
	return kalan

## Genel "çalışma": hedef çevresinde küçük daire (yazma/çizme/dokunma).
static func _genel(m: Node3D, kisi: Node3D, n: int, t: Vector3, egil: float = 25.0) -> void:
	var a := float(n % 8) / 8.0 * TAU
	_durus(kisi, egil, 12.0)
	var h := t + Vector3(0.03 * cos(a), 0.03 * sin(a), 0.0)
	_uzan(m, kisi, _el(m, kisi, h), h, egil)

# ---------------------------------------------------------------- parlama (haldır huldur)
static func _parlama(r: Node3D, tema: String, renk: Color, d: Dictionary) -> void:
	var b: Vector2 = BOYUT[tema]
	var h: float = YUKSEK[tema]
	var g := Modeller.grup(r)
	g.name = "parlama"
	g.visible = false
	var c := renk.lightened(0.55)
	c.a = 0.16
	d["pl_kabuk"] = _b(g, Vector3(0, h * 0.5, 0), Vector3(b.x + 0.14, h + 0.1, b.y + 0.14), c, {"glow": 1.0})
	var ys := []
	var pos := [Vector3(-b.x / 2.0, h * 0.8, b.y / 2.0), Vector3(b.x / 2.0, h * 0.6, b.y / 2.0), Vector3(b.x / 2.0, h * 0.95, -b.y / 4.0), Vector3(-b.x / 2.0, h * 0.4, -b.y / 4.0)]
	for i in 4:
		var y := Modeller.grup(g, pos[i])
		_b(y, Vector3.ZERO, Vector3(0.12, 0.022, 0.022), Color("fff3b0"), {"glow": 1.0})
		_b(y, Vector3.ZERO, Vector3(0.022, 0.12, 0.022), Color("fff3b0"), {"glow": 1.0})
		ys.append(y)
	d["pl_g"] = g
	d["pl_yildiz"] = ys

static func _parlama_guncelle(d: Dictionary, n: int, seviye: String) -> void:
	var g: Node3D = d["pl_g"]
	var ac := seviye == "haldir"
	if g.visible != ac:
		g.visible = ac
	if not ac:
		return
	var s := 1.0 + 0.03 * float((n / 2) % 3)
	(d["pl_kabuk"] as Node3D).scale = Vector3(s, s, s)
	var ys: Array = d["pl_yildiz"]
	for i in ys.size():
		(ys[i] as Node3D).visible = ((n + i * 2) / 2) % 3 != 0

# ================================================================ BİLARDO
static func _kur_bilardo(r: Node3D, d: Dictionary, renk: Color) -> void:
	var odun := Color("8a5530")
	var koyu := Color("4d2f1b")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_b(r, Vector3(sx * 0.74, 0.15, sz * 0.4), Vector3(0.14, 0.3, 0.14), koyu)
	_b(r, Vector3(0, 0.37, 0), Vector3(1.7, 0.14, 0.95), koyu.lightened(0.1))
	_b(r, Vector3(0, 0.38, 0.476), Vector3(0.7, 0.07, 0.012), renk)
	_b(r, Vector3(0.856, 0.38, 0), Vector3(0.012, 0.07, 0.5), renk)
	for sz in [-1.0, 1.0]:
		_b(r, Vector3(0, 0.48, sz * 0.455), Vector3(1.8, 0.08, 0.14), odun)
	for sx in [-1.0, 1.0]:
		_b(r, Vector3(sx * 0.83, 0.48, 0), Vector3(0.14, 0.08, 0.77), odun)
	_b(r, Vector3(0, 0.455, 0), Vector3(1.52, 0.02, 0.77), Color("2f9e57"))
	for sz in [-1.0, 1.0]:
		_b(r, Vector3(0, 0.47, sz * 0.36), Vector3(1.46, 0.03, 0.05), Color("247a44"))
	for sx in [-1.0, 1.0]:
		_b(r, Vector3(sx * 0.735, 0.47, 0), Vector3(0.05, 0.03, 0.66), Color("247a44"))
		for sz in [-1.0, 1.0]:
			_c(r, Vector3(sx * 0.8, 0.524, sz * 0.43), 0.085, 0.006, Color("14161c"))
	for sz in [-1.0, 1.0]:
		_c(r, Vector3(0, 0.524, sz * 0.455), 0.075, 0.006, Color("14161c"))
		for x in [-0.55, -0.3, 0.3, 0.55]:
			_b(r, Vector3(x, 0.523, sz * 0.455), Vector3(0.035, 0.004, 0.035), Color("f4ead0"))
	var bd := [Color("c8372d"), Color("2f6fd0"), Color("8a4fc2"), Color("ee7d22"), Color("7b2018"), Color("15171c")]
	var bp := [Vector2(-0.5, 0.0), Vector2(-0.58, -0.045), Vector2(-0.58, 0.045), Vector2(-0.66, -0.09), Vector2(-0.66, 0.0), Vector2(-0.66, 0.09)]
	for i in 6:
		_s(r, Vector3(bp[i].x, 0.508, bp[i].y), 0.042, bd[i])
	d["b0"] = Vector3(0.16, 0.508, 0.1)
	d["h0"] = Vector3(0.16, 0.508, -0.22)
	d["beyaz"] = _s(r, d["b0"], 0.042, Color("f7f7f2"))
	d["hedef"] = _s(r, d["h0"], 0.042, Color("f2c230"))
	_b(r, Vector3(0.62, 0.545, 0.455), Vector3(0.06, 0.04, 0.06), Color("4fa0d8"))
	d["led_a"] = Modeller.mat(renk.lightened(0.45), 1.0)
	d["led_b"] = Modeller.mat(renk.darkened(0.35), 0.0)
	d["led"] = _b(r, Vector3(0.864, 0.38, 0.33), Vector3(0.01, 0.04, 0.04), renk)
	# aletler
	var ist := Modeller.grup(null)
	_c(ist, Vector3(0, 0, -0.2), 0.012, 0.42, Color("e9d3a3"), {"rot": Vector3(90, 0, 0)})
	_c(ist, Vector3(0, 0, 0.21), 0.021, 0.38, Color("3a2416"), {"rot": Vector3(90, 0, 0)})
	_c(ist, Vector3(0, 0, -0.41), 0.014, 0.02, Color("4fa0d8"), {"rot": Vector3(90, 0, 0)})
	_arac_ekle(r, d, "istaka", ist)
	var fi := Modeller.grup(null)
	_c(fi, Vector3(0, 0.12, 0), 0.014, 0.2, Color("e8a95b"))
	_c(fi, Vector3(0, -0.01, 0), 0.02, 0.05, METAL)
	_b(fi, Vector3(0, -0.065, 0), Vector3(0.045, 0.05, 0.02), renk.lightened(0.2))
	_arac_ekle(r, d, "firca", fi)
	var bo := Modeller.grup(null)
	_b(bo, Vector3.ZERO, Vector3(0.28, 0.01, 0.06), renk.lightened(0.25), {"glow": 0.2})
	_arac_ekle(r, d, "boya", bo)
	var an := Modeller.grup(null)
	_b(an, Vector3(0, -0.12, 0), Vector3(0.025, 0.26, 0.012), METAL)
	_c(an, Vector3(0, -0.27, 0), 0.045, 0.014, METAL, {"rot": Vector3(90, 0, 0)})
	_arac_ekle(r, d, "anahtar", an)
	var kv := Modeller.grup(null)
	_b(kv, Vector3.ZERO, Vector3(0.05, 0.012, 0.012), Color("ffe45e"), {"glow": 1.0})
	_b(kv, Vector3.ZERO, Vector3(0.012, 0.05, 0.012), Color("ffe45e"), {"glow": 1.0})
	_arac_ekle(r, d, "kivilcim", kv)

static func _e_bilardo(m: Node3D, ks: Node3D, d: Dictionary, rol: String, n: int) -> void:
	var f := n % 12
	match rol:
		"test-kosucu":
			var gg: Array = [0.66, 0.72, 0.76, 0.76, 0.72, 0.62, 0.56, 0.54, 0.56, 0.60, 0.64, 0.66]
			var bb: Array = [0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1, -0.03, -0.14, -0.21, -0.17, -0.14]
			var hh: Array = [-0.22, -0.22, -0.22, -0.22, -0.22, -0.22, -0.22, -0.22, -0.22, -0.26, -0.30, -0.31]
			var h := Vector3(0.16, 0.56, gg[f])
			_durus(ks, 22.0, 14.0)
			_arac(d, "istaka", n, true, h)
			var i := _el(m, ks, h)
			_uzan(m, ks, i, h, 22.0)
			_uzan(m, ks, 1 - i, Vector3(0.5, 0.57, 0.42), 22.0)
			(d["beyaz"] as Node3D).position.z = bb[f]
			(d["hedef"] as Node3D).position.z = hh[f]
		"asset-ustasi":
			var t := float(f % 8) / 8.0
			var tri := 1.0 - absf(2.0 * t - 1.0)
			var h := Vector3(-0.88 + 0.28 * tri, 0.64, 0.5)
			_durus(ks, 30.0, 18.0)
			_arac(d, "firca", n, true, h, Vector3(-20, 0, 0))
			var s := float(f + 1) / 12.0
			var b := _arac(d, "boya", n, true, Vector3(-0.88 + 0.14 * s, 0.527, 0.455))
			b.scale.x = s
			var i := _el(m, ks, h)
			_uzan(m, ks, i, h, 30.0)
			_uzan(m, ks, 1 - i, Vector3(-0.36, 0.57, 0.5), 30.0)
		"uygulayici":
			_cokme(ks)
			_durus(ks, 25.0, 20.0)
			var t := Vector3(0.85, 0.28, 0.34)
			_arac(d, "anahtar", n, true, t, Vector3(0, 0, 70.0 + (30.0 if (f % 4) < 2 else 0.0)))
			_arac(d, "kivilcim", n, (f % 4) == 2, t + Vector3(-0.03, 0.04, 0.02))
			_uzan(m, ks, _el(m, ks, t), t, 25.0)
		_:
			_genel(m, ks, n, Vector3(-0.82, 0.6 + 0.04 * float(f % 2), -0.1))

static func _s_bilardo(d: Dictionary, n: int, aktif: bool) -> void:
	if not aktif:
		(d["beyaz"] as Node3D).position = d["b0"]
		(d["hedef"] as Node3D).position = d["h0"]
	(d["led"] as MeshInstance3D).material_override = d["led_a"] if (n / 4) % 2 == 0 else d["led_b"]

# ================================================================ PELUŞ
static func _ayi(par: Node3D, pos: Vector3, yaw: float, fiyonk: Color) -> Node3D:
	var g := Modeller.grup(par, pos, yaw)
	var k := Color("b27a47")
	var a := Color("e0be8a")
	var gz := Color("1b1d2b")
	_s(g, Vector3(0, 0.15, 0), 0.15, k, {"sc": Vector3(1, 1.05, 0.95)})
	_s(g, Vector3(0, 0.14, 0.07), 0.1, a, {"sc": Vector3(1, 1.1, 0.6)})
	_s(g, Vector3(0, 0.34, 0), 0.115, k)
	for sx in [-1.0, 1.0]:
		_s(g, Vector3(sx * 0.085, 0.43, -0.01), 0.045, k)
		_s(g, Vector3(sx * 0.085, 0.43, 0.012), 0.025, a)
		_s(g, Vector3(sx * 0.16, 0.19, 0.04), 0.05, k, {"sc": Vector3(0.9, 1.3, 0.9)})
		_s(g, Vector3(sx * 0.085, 0.045, 0.1), 0.06, k, {"sc": Vector3(1, 0.8, 1.3)})
		_b(g, Vector3(sx * 0.045, 0.355, 0.108), Vector3(0.02, 0.02, 0.012), gz)
	_s(g, Vector3(0, 0.325, 0.095), 0.05, a, {"sc": Vector3(1, 0.8, 0.8)})
	_b(g, Vector3(0, 0.34, 0.14), Vector3(0.03, 0.02, 0.015), gz)
	_b(g, Vector3(0, 0.245, 0.09), Vector3(0.12, 0.035, 0.035), fiyonk)
	return g

static func _kur_pelus(r: Node3D, d: Dictionary, renk: Color) -> void:
	var kurk := Color("f5eee8")
	var pembe := Color("f4a9bb")
	var gz := Color("1b1d2b")
	_b(r, Vector3(0, 0.035, 0), Vector3(1.5, 0.07, 1.1), renk.darkened(0.15))
	_b(r, Vector3(0, 0.075, 0), Vector3(1.4, 0.02, 1.0), renk.lightened(0.35))
	var t := Modeller.grup(r, Vector3(0, 0.085, 0.05))
	_s(t, Vector3(0, 0.36, 0), 0.36, kurk, {"sc": Vector3(1, 1.03, 0.95)})
	_s(t, Vector3(0, 0.33, 0.12), 0.26, Color("fff8f2"), {"sc": Vector3(1, 1.1, 0.5)})
	_s(t, Vector3(0, 0.84, 0.05), 0.27, kurk)
	_s(t, Vector3(0, 0.27, -0.38), 0.11, Color("ffffff"))
	var kul := []
	for sx in [-1.0, 1.0]:
		var o := {"rot": Vector3(-6, 0, -10.0 * sx)}
		kul.append(Modeller.p(t, "k", Vector3(0.07, 0.4, 0), Vector3(sx * 0.12, 1.0, 0.03), kurk, o))
		Modeller.p(t, "k", Vector3(0.04, 0.28, 0), Vector3(sx * 0.12, 1.0, 0.065), pembe, o)
		_s(t, Vector3(sx * 0.09, 0.88, 0.3), 0.03, gz)
		_s(t, Vector3(sx * 0.17, 0.79, 0.25), 0.04, pembe, {"sc": Vector3(1, 0.7, 0.4)})
		_s(t, Vector3(sx * 0.31, 0.45, 0.12), 0.09, kurk, {"sc": Vector3(0.8, 1.3, 0.9)})
		_s(t, Vector3(sx * 0.2, 0.07, 0.3), 0.13, kurk, {"sc": Vector3(1, 0.6, 1.5)})
		_s(t, Vector3(sx * 0.2, 0.065, 0.37), 0.06, pembe, {"sc": Vector3(1, 0.5, 1)})
	_s(t, Vector3(0, 0.81, 0.315), 0.03, pembe)
	_b(t, Vector3(0, 0.755, 0.305), Vector3(0.05, 0.012, 0.012), gz)
	d["kulak"] = kul
	var sol := _ayi(r, Vector3(-0.5, 0.085, 0.28), 15.0, renk)
	var sag := _ayi(r, Vector3(0.55, 0.085, 0.3), -15.0, renk.lightened(0.2))
	sol.scale = Vector3.ONE * 1.3
	sag.scale = Vector3.ONE * 1.3
	d["urs"] = sag
	var dik := []
	for i in 4:
		var s := _b(sol, Vector3(0, 0.1 + 0.045 * i, 0.148), Vector3(0.045, 0.012, 0.012), Color("b0262f"))
		s.visible = false
		dik.append(s)
	d["dikis"] = dik
	var sq := Modeller.grup(null)
	for p in [Vector3(-0.15, 0.0, 0.06), Vector3(0.17, 0.05, 0.04), Vector3(0.0, 0.13, 0.08)]:
		var y := Modeller.grup(sq, p)
		_b(y, Vector3.ZERO, Vector3(0.11, 0.022, 0.022), Color("ffe45e"), {"glow": 1.0})
		_b(y, Vector3.ZERO, Vector3(0.022, 0.11, 0.022), Color("ffe45e"), {"glow": 1.0})
	_arac_ekle(r, d, "squeak", sq)
	var ig := Modeller.grup(null)
	_c(ig, Vector3.ZERO, 0.007, 0.16, METAL, {"rot": Vector3(90, 0, 0)})
	_b(ig, Vector3(0, -0.06, 0.08), Vector3(0.006, 0.12, 0.006), Color("c33a3a"))
	_arac_ekle(r, d, "igne", ig)

static func _e_pelus(m: Node3D, ks: Node3D, d: Dictionary, rol: String, n: int) -> void:
	var f := n % 8
	match rol:
		"asset-ustasi":
			var t := Vector3(-0.5, 0.37, 0.53 - 0.05 * float(f % 4 < 2))
			_durus(ks, 30.0, 18.0)
			_arac(d, "igne", n, true, t, Vector3(0, 0, 0))
			var i := _el(m, ks, t)
			_uzan(m, ks, i, t, 30.0)
			_uzan(m, ks, 1 - i, Vector3(-0.2, 0.34, 0.55), 30.0)
			var c := (n / 2) % 5
			var dik: Array = d["dikis"]
			for j in dik.size():
				(dik[j] as Node3D).visible = j < c
		"test-kosucu":
			var sq := f >= 3 and f <= 5
			var kf := 1.0
			var sc := Vector3.ONE
			if f == 3 or f == 5:
				sc = Vector3(1.07, 0.85, 1.07)
			elif f == 4:
				sc = Vector3(1.14, 0.72, 1.14)
			var c := 0.185 if sq else 0.215
			var t1 := Vector3(0.55 - c, 0.37, 0.31)
			_durus(ks, 33.0, 20.0)
			var i := _el(m, ks, t1)
			_uzan(m, ks, i, t1, 33.0)
			_uzan(m, ks, 1 - i, Vector3(0.55 + c, 0.37, 0.31), 33.0)
			(d["urs"] as Node3D).scale = Vector3.ONE * 1.3 * sc * kf
			_arac(d, "squeak", n, sq, Vector3(0.55, 0.8, 0.32))
		_:
			var t := Vector3(0.0, 0.46 + 0.03 * float(f % 2), 0.36)
			_genel(m, ks, n, t, 28.0)

static func _s_pelus(d: Dictionary, n: int, aktif: bool) -> void:
	var kul: Array = d["kulak"]
	var w: float = [0.0, 3.0, 0.0, -3.0][(n / 3) % 4]
	for i in kul.size():
		(kul[i] as Node3D).rotation_degrees.z = (-10.0 if i == 1 else 10.0) + w * (1.0 if i == 1 else -1.0)
	if not aktif:
		(d["urs"] as Node3D).scale = Vector3.ONE * 1.3
		for s in d["dikis"]:
			(s as Node3D).visible = false

# ================================================================ TEZGÂH
static func _kur_tezgah(r: Node3D, d: Dictionary, renk: Color) -> void:
	var ahsap := Color("b98a54")
	var krem := Color("f1e8d4")
	var karton := Color("c99a5e")
	var top := 0.555
	_b(r, Vector3(0, 0.27, 0), Vector3(1.66, 0.45, 0.62), ahsap.darkened(0.1))
	_b(r, Vector3(0, 0.27, 0.316), Vector3(1.62, 0.38, 0.012), renk)
	for i in 5:
		_b(r, Vector3(-0.64 + i * 0.32, 0.27, 0.324), Vector3(0.02, 0.34, 0.006), renk.lightened(0.3))
	_b(r, Vector3(0, 0.525, 0), Vector3(1.8, 0.06, 0.7), krem)
	_b(r, Vector3(0, 0.02, 0), Vector3(1.7, 0.04, 0.66), KOYU)
	for sx in [-1.0, 1.0]:
		_b(r, Vector3(sx * 0.86, 0.6, -0.3), Vector3(0.05, 1.2, 0.05), METAL)
	for i in 9:
		var c := renk if i % 2 == 0 else Color("f6f1e6")
		_b(r, Vector3(-0.8 + i * 0.2, 1.12, 0.0), Vector3(0.2, 0.03, 0.62), c, {"rot": Vector3(22, 0, 0)})
		_b(r, Vector3(-0.8 + i * 0.2, 0.975, 0.3), Vector3(0.2, 0.07, 0.015), c)
	# koliler (önleri etiketlenir)
	_b(r, Vector3(-0.6, top + 0.12, 0.12), Vector3(0.34, 0.24, 0.3), karton)
	_b(r, Vector3(-0.6, top + 0.245, 0.12), Vector3(0.07, 0.006, 0.3), Color("e8d5ae"))
	_b(r, Vector3(-0.58, top + 0.34, 0.12), Vector3(0.26, 0.2, 0.24), karton.lightened(0.08))
	_b(r, Vector3(-0.15, top + 0.1, 0.12), Vector3(0.28, 0.2, 0.26), karton.darkened(0.06))
	_b(r, Vector3(-0.15, top + 0.201, 0.12), Vector3(0.06, 0.006, 0.26), Color("e8d5ae"))
	var et := []
	for p in [Vector3(-0.6, top + 0.13, 0.272), Vector3(-0.58, top + 0.34, 0.243)]:
		var e := _b(r, p, Vector3(0.11, 0.075, 0.006), Color("ffffff"))
		_b(e, Vector3(0, -0.02, 0.004), Vector3(0.08, 0.012, 0.004), renk)
		_b(e, Vector3(0, 0.015, 0.004), Vector3(0.05, 0.008, 0.004), Color("7a8294"))
		e.visible = false
		et.append(e)
	d["etiket"] = et
	# yazar kasa
	_b(r, Vector3(0.5, top + 0.05, 0.15), Vector3(0.34, 0.1, 0.28), Color("3b4252"))
	_b(r, Vector3(0.5, top + 0.17, 0.02), Vector3(0.3, 0.14, 0.04), Color("2f3542"), {"rot": Vector3(-15, 0, 0)})
	d["ekran_a"] = Modeller.mat(Color("7ee2a8"), 1.0)
	d["ekran_b"] = Modeller.mat(Color("3a7d5c"), 0.4)
	d["ekran"] = _b(r, Vector3(0.5, top + 0.175, 0.045), Vector3(0.22, 0.08, 0.006), Color("7ee2a8"), {"rot": Vector3(-15, 0, 0), "glow": 1.0})
	for i in 3:
		for j in 2:
			_b(r, Vector3(0.4 + i * 0.1, top + 0.104, 0.2 + j * 0.055), Vector3(0.07, 0.012, 0.04), Color("c9d1e0") if (i + j) % 2 == 0 else Color("6f8fc4"))
	var cm := Modeller.grup(r, Vector3(0.5, top + 0.03, 0.15))
	_b(cm, Vector3.ZERO, Vector3(0.3, 0.04, 0.2), Color("b9c0cc"))
	_b(cm, Vector3(0, 0.022, 0), Vector3(0.1, 0.006, 0.06), Color("7bc98a"))
	d["cekmece"] = cm
	# çanta, tabela
	_b(r, Vector3(0.05, top + 0.1, 0.12), Vector3(0.15, 0.2, 0.1), Color("b88a52"))
	_b(r, Vector3(0.05, top + 0.205, 0.12), Vector3(0.15, 0.015, 0.03), Color("a37542"))
	_b(r, Vector3(0.1, top + 0.14, -0.22), Vector3(0.32, 0.2, 0.02), renk.lightened(0.35))
	_b(r, Vector3(0.1, top + 0.14, -0.208), Vector3(0.22, 0.06, 0.005), Color("ffffff"))
	_b(r, Vector3(0.1, top + 0.025, -0.22), Vector3(0.04, 0.05, 0.04), METAL)
	# aletler: etiket, taşınan koli
	var el := Modeller.grup(null)
	_b(el, Vector3.ZERO, Vector3(0.1, 0.07, 0.008), Color("ffffff"))
	_b(el, Vector3(0, -0.018, 0.005), Vector3(0.07, 0.012, 0.004), renk)
	_arac_ekle(r, d, "etiket", el)
	var ko := Modeller.grup(null)
	_b(ko, Vector3.ZERO, Vector3(0.2, 0.16, 0.2), karton)
	_b(ko, Vector3(0, 0.081, 0), Vector3(0.05, 0.004, 0.2), Color("e8d5ae"))
	_arac_ekle(r, d, "koli", ko)

static func _e_tezgah(m: Node3D, ks: Node3D, d: Dictionary, rol: String, n: int) -> void:
	var f := n % 12
	var top := 0.555
	match rol:
		"asset-ustasi":
			var ti := (n / 12) % 2
			var et: Array = d["etiket"]
			var lp: Vector3 = (et[ti] as Node3D).position
			var az := 0.33 + 0.1 * (1.0 - minf(float(f), 4.0) / 4.0)
			var t := Vector3(lp.x, lp.y, az)
			_durus(ks, 25.0, 15.0)
			_arac(d, "etiket", n, f < 5, t)
			var i := _el(m, ks, t)
			_uzan(m, ks, i, t, 25.0)
			_uzan(m, ks, 1 - i, Vector3(-0.15, top + 0.1, 0.4), 25.0)
			for j in et.size():
				(et[j] as Node3D).visible = (j < ti) or (j == ti and f >= 4)
		"test-kosucu":
			var t := Vector3(0.45 + 0.1 * float((f / 2) % 2), top + 0.14 + (0.0 if f % 2 == 0 else -0.025), 0.22)
			_durus(ks, 25.0, 15.0)
			_uzan(m, ks, _el(m, ks, t), t, 25.0)
			var acik := f >= 5 and f <= 7
			(d["cekmece"] as Node3D).position.z = 0.27 if acik else 0.15
			(d["ekran"] as MeshInstance3D).material_override = d["ekran_a"] if f % 2 == 0 else d["ekran_b"]
		"uygulayici":
			var y := 0.62 + 0.2 * (1.0 - absf(2.0 * float(n % 10) / 10.0 - 1.0))
			var t := Vector3(1.0 - 0.05 * float((n / 5) % 2), y, 0.39)
			_durus(ks, 22.0, 12.0)
			_arac(d, "koli", n, true, t + Vector3(-0.08, 0.1, 0.0))
			_uzan(m, ks, _el(m, ks, t), t, 22.0)
		_:
			_genel(m, ks, n, Vector3(0.05, top + 0.22, 0.2), 25.0)

static func _s_tezgah(d: Dictionary, n: int, aktif: bool) -> void:
	if not aktif:
		(d["cekmece"] as Node3D).position.z = 0.15
		for e in d["etiket"]:
			(e as Node3D).visible = false
		(d["ekran"] as MeshInstance3D).material_override = d["ekran_a"] if (n / 6) % 2 == 0 else d["ekran_b"]

# ================================================================ TAKVİM
static func _hucre(cx: float, c: int, r: int) -> Vector3:
	return Vector3(cx - 0.47 + 0.1343 * (float(c) + 0.5), 1.01 - 0.1367 * (float(r) + 0.5), 0.03)

static func _halka(par: Node3D, pos: Vector3, col: Color) -> Node3D:
	var g := Modeller.grup(par, pos)
	_b(g, Vector3(0, 0.055, 0), Vector3(0.12, 0.014, 0.008), col, {"glow": 0.5})
	_b(g, Vector3(0, -0.055, 0), Vector3(0.12, 0.014, 0.008), col, {"glow": 0.5})
	_b(g, Vector3(0.055, 0, 0), Vector3(0.014, 0.1, 0.008), col, {"glow": 0.5})
	_b(g, Vector3(-0.055, 0, 0), Vector3(0.014, 0.1, 0.008), col, {"glow": 0.5})
	g.visible = false
	return g

static func _kur_takvim(r: Node3D, d: Dictionary, renk: Color) -> void:
	var cx := -0.42
	var bx := 0.5
	_b(r, Vector3(cx, 0.66, 0), Vector3(0.98, 1.12, 0.05), Color("d9dde5"))
	_b(r, Vector3(cx, 1.12, 0.03), Vector3(0.98, 0.2, 0.02), renk)
	_b(r, Vector3(cx - 0.12, 1.13, 0.045), Vector3(0.5, 0.06, 0.008), Color("ffffff"))
	_b(r, Vector3(cx + 0.3, 1.13, 0.045), Vector3(0.18, 0.04, 0.008), renk.lightened(0.5))
	for i in 4:
		_b(r, Vector3(cx - 0.33 + i * 0.22, 1.225, 0.0), Vector3(0.03, 0.07, 0.07), KOYU)
	for sx in [-1.0, 1.0]:
		_b(r, Vector3(cx + sx * 0.4, 0.05, 0), Vector3(0.08, 0.1, 0.42), KOYU)
	var key := "takvim" + renk.to_html(false)
	if not _tx.has(key):
		_tx[key] = _tex_takvim(renk)
	_quad(r, Vector3(cx, 0.6, 0.027), Vector2(0.94, 0.82), _tx[key])
	d["bugun"] = _halka(r, _hucre(cx, 3, 3) + Vector3(0, 0, 0.004), Color("e23a3a"))
	d["bugun"].visible = true
	var hl := []
	var cells := [[1, 3, Color("e23a3a")], [4, 3, Color("e23a3a")], [2, 4, Color("e23a3a")], [0, 4, Color("2eae5e")], [5, 4, Color("2eae5e")], [3, 4, Color("2eae5e")]]
	for c in cells:
		hl.append(_halka(r, _hucre(cx, c[0], c[1]) + Vector3(0, 0, 0.004), c[2]))
	d["halka"] = hl
	d["cx"] = cx
	# randevu panosu
	_b(r, Vector3(bx, 0.025, 0), Vector3(0.76, 0.05, 0.4), KOYU)
	for sx in [-1.0, 1.0]:
		_b(r, Vector3(bx + sx * 0.3, 0.2, 0), Vector3(0.04, 0.3, 0.04), Color("6b5036"))
	_b(r, Vector3(bx, 0.62, 0), Vector3(0.7, 0.9, 0.05), Color("7a5a3a"))
	_b(r, Vector3(bx, 0.62, 0.03), Vector3(0.62, 0.8, 0.012), Color("c9965a"))
	_b(r, Vector3(bx, 1.0, 0.04), Vector3(0.62, 0.09, 0.014), renk)
	_b(r, Vector3(bx, 1.0, 0.049), Vector3(0.36, 0.03, 0.004), Color("ffffff"))
	var nc := [Color("f7e463"), Color("f4a0b8"), Color("9ad9a0"), Color("8ec5f2"), Color("f6b46a")]
	var base := [Vector3(-0.17, 0.88, 4), Vector3(0.07, 0.9, -5), Vector3(0.2, 0.8, 6), Vector3(-0.12, 0.76, -3)]
	for i in 4:
		var nt := _b(r, Vector3(bx + base[i].x, base[i].y, 0.042), Vector3(0.13, 0.13, 0.008), nc[i], {"rot": Vector3(0, 0, base[i].z)})
		_s(nt, Vector3(0, 0.05, 0.007), 0.012, Color("d33a3a"))
	var ex := [Vector3(0.14, 0.68, -4), Vector3(-0.19, 0.6, 5), Vector3(0.11, 0.55, 3), Vector3(-0.04, 0.47, -6)]
	var en := []
	for i in 4:
		var nt := _b(r, Vector3(bx + ex[i].x, ex[i].y, 0.042), Vector3(0.13, 0.13, 0.008), nc[(i + 2) % 5], {"rot": Vector3(0, 0, ex[i].z)})
		_s(nt, Vector3(0, 0.05, 0.007), 0.012, Color("d33a3a"))
		nt.visible = false
		en.append(nt)
	d["notlar"] = en
	d["bx"] = bx
	d["ex"] = ex
	var no := Modeller.grup(null)
	_b(no, Vector3.ZERO, Vector3(0.12, 0.12, 0.01), Color("f7e463"))
	_arac_ekle(r, d, "not", no)
	var ka := Modeller.grup(null)
	_c(ka, Vector3(0, 0, 0.0), 0.008, 0.16, Color("2a2f45"), {"rot": Vector3(90, 0, 0)})
	_c(ka, Vector3(0, 0, -0.085), 0.008, 0.012, Color("e23a3a"), {"rot": Vector3(90, 0, 0)})
	_arac_ekle(r, d, "kalem", ka)

static func _tex_takvim(renk: Color) -> ImageTexture:
	var im := _img(56, 48, Color("fbfbf8"))
	var ince := Color("c9ced8")
	var kose := Color("1f2432")
	var bit := {Vector2i(2, 1): Color("4f8fe8"), Vector2i(5, 2): Color("f0a030"), Vector2i(1, 3): Color("e23a3a"), Vector2i(4, 3): Color("e23a3a"), Vector2i(0, 4): Color("2eae5e"), Vector2i(2, 4): Color("e23a3a"), Vector2i(3, 4): Color("2eae5e"), Vector2i(5, 4): Color("2eae5e"), Vector2i(3, 5): Color("8656d2"), Vector2i(6, 1): Color("4f8fe8")}
	for r in 6:
		for c in 7:
			var x := c * 8
			var y := r * 8
			var bg := Color("fbfbf8")
			if r == 0:
				bg = renk.lightened(0.75)
			elif c >= 5:
				bg = Color("f4eaf0")
			_dik(im, x, y, 8, 8, bg)
			_dik(im, x + 7, y, 1, 8, ince)
			_dik(im, x, y + 7, 8, 1, ince)
			if r == 0:
				_dik(im, x + 2, y + 3, 4, 2, Color("5a6272"))
			else:
				_dik(im, x + 1, y + 1, 2, 3, kose)
				if (r * 7 + c) % 3 == 0:
					_dik(im, x + 4, y + 1, 2, 3, kose)
				if bit.has(Vector2i(c, r)):
					_dik(im, x + 1, y + 5, 5, 1, bit[Vector2i(c, r)])
	return _doku(im)

static func _e_takvim(m: Node3D, ks: Node3D, d: Dictionary, rol: String, n: int) -> void:
	var f := n % 12
	var bx: float = d["bx"]
	match rol:
		"asset-ustasi":
			var i := (n / 12) % 4
			var ex: Array = d["ex"]
			var nl: Array = d["notlar"]
			var t := Vector3(bx + ex[i].x, ex[i].y, 0.05 + 0.18 * (1.0 - minf(float(f), 4.0) / 4.0))
			_durus(ks, 25.0, 15.0)
			_arac(d, "not", n, f < 5, t, Vector3(0, 0, ex[i].z))
			_uzan(m, ks, _el(m, ks, t), t, 25.0)
			for j in nl.size():
				(nl[j] as Node3D).visible = (j < i) or (j == i and f >= 4)
		"uygulayici", "test-kosucu":
			var hl: Array = d["halka"]
			var off := 0 if rol == "uygulayici" else 3
			var i := (n / 8) % 3
			var cx: float = d["cx"]
			var cells := [Vector2i(1, 3), Vector2i(4, 3), Vector2i(2, 4), Vector2i(0, 4), Vector2i(5, 4), Vector2i(3, 4)]
			var cl: Vector2i = cells[off + i]
			var t := _hucre(cx, cl.x, cl.y) + Vector3(0.0, 0.0, 0.03 + 0.1 * float(f % 8 < 3) )
			_durus(ks, 25.0, 15.0)
			_arac(d, "kalem", n, true, t + Vector3(0, 0.02, 0.0), Vector3(0, 0, -20))
			_uzan(m, ks, _el(m, ks, t), t, 25.0)
			for j in hl.size():
				var mine: bool = j >= off and j < off + 3
				if mine:
					(hl[j] as Node3D).visible = ((j - off) < i) or ((j - off) == i and f % 8 >= 3)
		_:
			var cx2: float = d["cx"]
			_genel(m, ks, n, _hucre(cx2, 3, 3) + Vector3(0, 0, 0.06), 25.0)

static func _s_takvim(d: Dictionary, n: int, aktif: bool) -> void:
	(d["bugun"] as Node3D).visible = (n / 4) % 2 == 0
	if not aktif:
		for j in d["halka"].size():
			(d["halka"][j] as Node3D).visible = false
		for nt in d["notlar"]:
			(nt as Node3D).visible = false

# ================================================================ PLAZA
static func _kur_plaza(r: Node3D, d: Dictionary, renk: Color) -> void:
	_b(r, Vector3(0, 0.03, 0), Vector3(1.3, 0.06, 1.1), Color("d8d3c6"))
	_b(r, Vector3(0, 0.066, 0), Vector3(1.2, 0.012, 1.0), Color("6bb26f"))
	_b(r, Vector3(0, 0.067, 0.5), Vector3(0.3, 0.014, 0.1), Color("e9e3d2"))
	for p in [Vector2(-0.52, 0.38), Vector2(-0.52, -0.38), Vector2(0.52, -0.4)]:
		_c(r, Vector3(p.x, 0.12, p.y), 0.018, 0.1, Color("6b4a2e"))
		_s(r, Vector3(p.x, 0.22, p.y), 0.09, Color("3f9a55"))
	_b(r, Vector3(0, 0.17, 0.0), Vector3(1.0, 0.2, 0.9), Color("aeb8c8"))
	_b(r, Vector3(0, 0.275, 0.0), Vector3(1.04, 0.012, 0.94), Color("d4dbe6"))
	_b(r, Vector3(0, 0.72, -0.1), Vector3(0.72, 0.9, 0.56), Color("2f4d78"))
	for i in 6:
		_b(r, Vector3(0, 0.27 + 0.18 * i, -0.1), Vector3(0.74, 0.016, 0.58), Color("c4cfe0"))
	_b(r, Vector3(0, 1.195, -0.1), Vector3(0.78, 0.05, 0.62), Color("e2e7ef"))
	_c(r, Vector3(-0.22, 1.245, -0.2), 0.015, 0.1, METAL)
	_c(r, Vector3(0.22, 1.235, -0.3), 0.012, 0.08, METAL)
	d["baca_a"] = Modeller.mat(Color("ff4d4d"), 1.0)
	d["baca_b"] = Modeller.mat(Color("7a2a2a"), 0.0)
	d["baca"] = _s(r, Vector3(-0.22, 1.285, -0.2), 0.022, Color("ff4d4d"), {"glow": 1.0})
	# giriş
	_b(r, Vector3(0, 0.15, 0.456), Vector3(0.2, 0.14, 0.012), renk)
	_b(r, Vector3(0, 0.235, 0.5), Vector3(0.36, 0.02, 0.1), renk.lightened(0.15))
	d["m_on"] = Modeller.mat(Color("ffdf7a"), 1.0)
	d["m_off"] = Modeller.mat(Color("7fa9d6"), 0.0)
	var pen := []
	for x in [-0.38, -0.2, 0.2, 0.38]:
		pen.append(_b(r, Vector3(x, 0.17, 0.456), Vector3(0.11, 0.09, 0.012), Color("7fa9d6")))
	for i in 5:
		var y := 0.27 + 0.18 * i + 0.09
		for x in [-0.24, -0.08, 0.08, 0.24]:
			pen.append(_b(r, Vector3(x, y, 0.186), Vector3(0.11, 0.11, 0.012), Color("7fa9d6")))
		for z in [-0.3, -0.12, 0.06]:
			pen.append(_b(r, Vector3(0.366, y, z), Vector3(0.012, 0.11, 0.11), Color("7fa9d6")))
	d["pen"] = pen
	d["isik_key"] = ""
	# şalter direkleri + tabela
	for p in [Vector2(0.3, 0.5), Vector2(0.58, 0.0)]:
		_b(r, Vector3(p.x, 0.25, p.y), Vector3(0.1, 0.38, 0.1), Color("5a6578"))
		_b(r, Vector3(p.x, 0.445, p.y), Vector3(0.12, 0.02, 0.12), Color("8a94a8"))
		_b(r, Vector3(p.x, 0.3, p.y + 0.052), Vector3(0.05, 0.05, 0.006), Color("ff7a3a"), {"glow": 0.6})
	var kl := []
	for p in [Vector2(0.3, 0.5), Vector2(0.58, 0.0)]:
		var k := Modeller.grup(r, Vector3(p.x, 0.455, p.y))
		_b(k, Vector3(0, 0.06, 0), Vector3(0.02, 0.12, 0.02), Color("f2c230"))
		_s(k, Vector3(0, 0.125, 0), 0.025, Color("e23a3a"))
		kl.append(k)
	d["kol"] = kl
	for sx in [-1.0, 1.0]:
		_b(r, Vector3(-0.35 + sx * 0.14, 0.26, 0.5), Vector3(0.025, 0.4, 0.025), Color("6b5036"))
	_b(r, Vector3(-0.35, 0.45, 0.5), Vector3(0.36, 0.22, 0.025), renk.lightened(0.3))
	_b(r, Vector3(-0.35, 0.45, 0.514), Vector3(0.24, 0.06, 0.006), Color("ffffff"))
	var fi := Modeller.grup(null)
	_c(fi, Vector3(0, 0.1, 0), 0.014, 0.2, Color("e8a95b"))
	_c(fi, Vector3(0, -0.01, 0), 0.02, 0.05, METAL)
	_b(fi, Vector3(0, -0.065, 0), Vector3(0.045, 0.05, 0.02), renk.lightened(0.2))
	_arac_ekle(r, d, "firca", fi)

static func _plaza_isik(d: Dictionary, say: int, desen: int) -> void:
	var pen: Array = d["pen"]
	for i in pen.size():
		var on: bool = i < say if desen < 0 else (i * 7 + desen) % 5 == 0
		(pen[i] as MeshInstance3D).material_override = d["m_on"] if on else d["m_off"]

static func _e_plaza(m: Node3D, ks: Node3D, d: Dictionary, rol: String, n: int) -> void:
	var kl: Array = d["kol"]
	match rol:
		"asset-ustasi":
			var f := n % 8
			var t := Vector3(-0.35 - 0.1 + 0.2 * (1.0 - absf(2.0 * float(f) / 8.0 - 1.0)), 0.5, 0.56)
			_durus(ks, 25.0, 15.0)
			_arac(d, "firca", n, true, t, Vector3(-20, 0, 0))
			_uzan(m, ks, _el(m, ks, t), t, 25.0)
		_:
			var yan := rol == "uygulayici"
			var li := 1 if yan else 0
			var lp := Vector3(0.58 if yan else 0.3, 0.57, 0.0 if yan else 0.5)
			var f := n % 10
			_durus(ks, 25.0, 15.0)
			_uzan(m, ks, _el(m, ks, lp), lp + Vector3(0, -0.03 * float(f % 2), 0), 25.0)
			(kl[li] as Node3D).rotation_degrees.z = -30.0 if f % 2 == 0 else 30.0
			var say := mini(39, (n % 22 + 1) * 2)
			_plaza_isik(d, say, -1)
			d["isik_key"] = "e"

static func _s_plaza(d: Dictionary, n: int, aktif: bool, seviye: String) -> void:
	(d["baca"] as MeshInstance3D).material_override = d["baca_a"] if (n / 3) % 2 == 0 else d["baca_b"]
	if aktif:
		return
	for k in d["kol"]:
		(k as Node3D).rotation_degrees.z = 0.0
	var key := "%s%d" % [seviye, n / 10]
	if key == d["isik_key"]:
		return
	d["isik_key"] = key
	if seviye == "haldir":
		_plaza_isik(d, 39 - (n / 2) % 3, -1)
	else:
		var desen: int = {"sakin": 2, "normal": 1, "yogun": 3}.get(seviye, 1) + (n / 10) % 4
		_plaza_isik(d, 0, desen)

# ================================================================ DİŞLİ
static func _dis(par: Node3D, pos: Vector3, rr: float, adet: int, renk: Color, kalin: float) -> Node3D:
	var g := Modeller.grup(par, pos)
	_c(g, Vector3.ZERO, rr, kalin, renk, {"rot": Vector3(90, 0, 0)})
	_c(g, Vector3.ZERO, rr * 0.64, kalin + 0.012, renk.darkened(0.35), {"rot": Vector3(90, 0, 0)})
	for i in 3:
		_b(g, Vector3.ZERO, Vector3(rr * 1.3, rr * 0.16, kalin + 0.022), renk.lightened(0.06), {"rot": Vector3(0, 0, i * 60.0)})
	_c(g, Vector3.ZERO, rr * 0.2, kalin + 0.05, renk.lightened(0.25), {"rot": Vector3(90, 0, 0)})
	var th := rr * 0.22
	var tw := 0.5 * TAU * rr / float(adet)
	for i in adet:
		var a := TAU * float(i) / float(adet)
		_b(g, Vector3(cos(a) * (rr + th * 0.4), sin(a) * (rr + th * 0.4), 0), Vector3(tw, th, kalin), renk, {"rot": Vector3(0, 0, rad_to_deg(a) - 90.0)})
	return g

static func _kur_disli(r: Node3D, d: Dictionary, renk: Color) -> void:
	_b(r, Vector3(0, 0.05, 0), Vector3(1.5, 0.1, 0.6), Color("3d4452"))
	_b(r, Vector3(0, 0.6, -0.02), Vector3(1.38, 1.0, 0.08), Color("566073"))
	for sx in [-1.0, 1.0]:
		_b(r, Vector3(sx * 0.7, 0.6, 0.02), Vector3(0.05, 1.0, 0.14), Color("3d4452"))
	_b(r, Vector3(0, 1.115, 0.02), Vector3(1.45, 0.05, 0.14), Color("3d4452"))
	d["g1"] = _dis(r, Vector3(-0.38, 0.58, 0.08), 0.4, 14, renk, 0.08)
	d["g2"] = _dis(r, Vector3(0.28, 0.48, 0.08), 0.26, 9, Color("b5bdc9"), 0.08)
	d["g3"] = _dis(r, Vector3(0.55, 0.85, 0.08), 0.17, 6, Color("e0a73a"), 0.08)
	d["ang"] = 0.0
	d["ang_n"] = -1
	_c(r, Vector3(-0.38, 0.58, 0.16), 0.07, 0.07, METAL, {"rot": Vector3(90, 0, 0)})
	_c(r, Vector3(0.28, 0.48, 0.15), 0.045, 0.05, METAL, {"rot": Vector3(90, 0, 0)})
	_b(r, Vector3(0.62, 0.22, 0.13), Vector3(0.22, 0.24, 0.26), Color("c5303a"))
	_c(r, Vector3(0.62, 0.38, 0.13), 0.03, 0.1, Color("4a5160"))
	_b(r, Vector3(0.62, 0.22, 0.262), Vector3(0.14, 0.05, 0.006), Color("ffd24a"), {"glow": 0.8})
	d["lamba_a"] = Modeller.mat(Color("ff4d4d"), 1.0)
	d["lamba_b"] = Modeller.mat(Color("6a2020"), 0.0)
	d["lamba"] = _s(r, Vector3(-0.62, 1.16, 0.02), 0.035, Color("ff4d4d"), {"glow": 1.0})
	var an := Modeller.grup(null)
	_b(an, Vector3(0, -0.12, 0), Vector3(0.03, 0.26, 0.014), METAL)
	_c(an, Vector3(0, -0.27, 0), 0.05, 0.016, METAL, {"rot": Vector3(90, 0, 0)})
	_arac_ekle(r, d, "anahtar", an)
	var kv := Modeller.grup(null)
	_b(kv, Vector3.ZERO, Vector3(0.06, 0.012, 0.012), Color("ffe45e"), {"glow": 1.0})
	_b(kv, Vector3.ZERO, Vector3(0.012, 0.06, 0.012), Color("ffe45e"), {"glow": 1.0})
	_arac_ekle(r, d, "kivilcim", kv)
	var yg := Modeller.grup(null)
	_b(yg, Vector3(0, 0.0, 0), Vector3(0.09, 0.07, 0.07), Color("d8a02a"))
	_c(yg, Vector3(0.06, 0.035, 0), 0.012, 0.1, METAL, {"rot": Vector3(0, 0, -60)})
	_s(yg, Vector3(0.095, -0.012, 0), 0.012, Color("2a2518"), {"glow": 0.5})
	_arac_ekle(r, d, "yag", yg)

static func _dis_ilerle(d: Dictionary, n: int, hiz: float) -> void:
	if int(d["ang_n"]) != n:
		d["ang_n"] = n
		d["ang"] = float(d["ang"]) + hiz
	var a: float = d["ang"]
	(d["g1"] as Node3D).rotation_degrees.z = a
	(d["g2"] as Node3D).rotation_degrees.z = -a * 14.0 / 9.0 + 20.0
	(d["g3"] as Node3D).rotation_degrees.z = a * 14.0 / 6.0 + 30.0

static func _e_disli(m: Node3D, ks: Node3D, d: Dictionary, rol: String, n: int) -> void:
	var f := n % 8
	_dis_ilerle(d, n, 10.0)
	match rol:
		"uygulayici":
			var t := Vector3(-0.38, 0.58, 0.21)
			_durus(ks, 20.0, 15.0)
			_arac(d, "anahtar", n, true, t, Vector3(0, 0, 70.0 + (30.0 if (f % 4) < 2 else 0.0)))
			_arac(d, "kivilcim", n, (f % 4) == 2, t + Vector3(0.05, 0.05, 0.03))
			_uzan(m, ks, _el(m, ks, t), t, 20.0)
		"asset-ustasi":
			var t := Vector3(0.28, 0.78, 0.2)
			_durus(ks, 20.0, 15.0)
			_arac(d, "yag", n, true, t + Vector3(0.0, 0.06, 0.0), Vector3(0, 0, -8.0 if f % 4 < 2 else 0.0))
			_uzan(m, ks, _el(m, ks, t), t, 20.0)
		"test-kosucu":
			_genel(m, ks, n, Vector3(0.62, 0.38, 0.3), 22.0)
		_:
			_genel(m, ks, n, Vector3(-0.7, 0.62, 0.17), 22.0)

static func _s_disli(d: Dictionary, n: int, aktif: bool, seviye: String) -> void:
	var hiz: float = {"sakin": 2.0, "normal": 4.0, "yogun": 6.0, "haldir": 9.0}.get(seviye, 4.0)
	_dis_ilerle(d, n, hiz)
	(d["lamba"] as MeshInstance3D).material_override = d["lamba_a"] if (n / 3) % 2 == 0 else d["lamba_b"]

# ================================================================ ATARİ
const ALIEN := [
	[".#....#.", "..####..", ".######.", "##.##.##", "#......#"],
	[".#....#.", "#.####.#", "########", ".##..##.", "..#..#.."],
]

static func _tex_atari(kare: int) -> ImageTexture:
	var key := "atari%d" % kare
	if _tx.has(key):
		return _tx[key]
	var im := _img(32, 24, Color("070a14"))
	var rc := [Color("ff5a5a"), Color("ffd84a"), Color("5bf08a")]
	var kay := 1 if kare != 1 else 3
	for sat in 3:
		for sut in 3:
			var bm: Array = ALIEN[kare % 2]
			for yy in 5:
				for xx in 8:
					if String(bm[yy])[xx] == "#":
						im.set_pixel(1 + sut * 10 + xx + (kay - 1) % 3, 1 + sat * 6 + yy, rc[sat])
	_dik(im, 13 + kare, 20, 5, 2, Color("7ec8ff"))
	_dik(im, 15 + kare, 19, 1, 1, Color("7ec8ff"))
	_dik(im, 0, 23, 32, 1, Color("2eae5e"))
	if kare == 2:
		_dik(im, 15, 15, 1, 3, Color("ffffff"))
	return _doku(im)

static func _kur_atari(r: Node3D, d: Dictionary, renk: Color) -> void:
	var govde := Color("2a2f3d")
	_b(r, Vector3(0, 0.28, -0.02), Vector3(0.88, 0.56, 0.7), govde)
	_b(r, Vector3(0, 0.5, 0.4), Vector3(0.88, 0.14, 0.1), govde)
	_b(r, Vector3(0, 0.59, 0.3), Vector3(0.88, 0.07, 0.42), Color("1d212b"), {"rot": Vector3(8, 0, 0)})
	_b(r, Vector3(0, 0.87, -0.12), Vector3(0.88, 0.62, 0.5), govde)
	for sx in [-1.0, 1.0]:
		_b(r, Vector3(sx * 0.446, 0.28, -0.02), Vector3(0.012, 0.5, 0.66), renk)
		_b(r, Vector3(sx * 0.446, 0.87, -0.12), Vector3(0.012, 0.54, 0.44), renk)
		_b(r, Vector3(sx * 0.447, 0.55, -0.02), Vector3(0.012, 0.03, 0.7), Color("f2c230"))
	# monitör
	var eg := Modeller.grup(r, Vector3(0, 0.87, 0.14))
	eg.rotation_degrees.x = -10
	_b(eg, Vector3.ZERO, Vector3(0.76, 0.58, 0.06), Color("12151c"))
	var mats := []
	for i in 3:
		mats.append(_tex_atari(i))
	d["tex"] = mats
	d["ekran"] = _quad(eg, Vector3(0, 0, 0.032), Vector2(0.66, 0.48), mats[0])
	# jüri tabelası
	_b(r, Vector3(0, 1.23, -0.1), Vector3(0.88, 0.14, 0.42), Color("1d212b"))
	d["mq_a"] = Modeller.mat(renk.lightened(0.45), 1.0)
	d["mq_b"] = Modeller.mat(renk.lightened(0.1), 0.6)
	d["mq"] = _b(r, Vector3(0, 1.23, 0.112), Vector3(0.8, 0.1, 0.012), renk, {"glow": 1.0})
	for i in 5:
		_b(r, Vector3(-0.26 + i * 0.13, 1.23, 0.12), Vector3(0.07, 0.05, 0.006), Color("ffffff"), {"glow": 1.0})
	# kontroller
	_c(r, Vector3(-0.2, 0.64, 0.38), 0.04, 0.015, KOYU)
	var jo := Modeller.grup(r, Vector3(-0.2, 0.65, 0.38))
	_c(jo, Vector3(0, 0.04, 0), 0.012, 0.08, METAL)
	_s(jo, Vector3(0, 0.09, 0), 0.035, Color("e23a3a"))
	d["joy"] = jo
	var bc := [Color("e23a3a"), Color("3a7be2"), Color("f2c230")]
	var bm := []
	var bo := []
	var bf := []
	for i in 3:
		bm.append(_c(r, Vector3(0.05 + i * 0.09, 0.642 + 0.0, 0.37 - 0.015 * i), 0.03, 0.018, bc[i]))
		bo.append(Modeller.mat(bc[i].lightened(0.3), 1.0))
		bf.append(Modeller.mat(bc[i].darkened(0.2), 0.0))
	d["btn"] = bm
	d["btn_on"] = bo
	d["btn_off"] = bf
	_b(r, Vector3(0, 0.34, 0.352), Vector3(0.22, 0.16, 0.012), Color("c5303a"))
	_b(r, Vector3(0, 0.36, 0.36), Vector3(0.06, 0.035, 0.008), Color("ffd24a"), {"glow": 0.9})

static func _atari_ek(d: Dictionary, n: int, bas: int) -> void:
	var f := ((n / 2) + bas) % 3
	((d["ekran"] as MeshInstance3D).material_override as StandardMaterial3D).albedo_texture = (d["tex"] as Array)[f]

static func _e_atari(m: Node3D, ks: Node3D, d: Dictionary, rol: String, n: int) -> void:
	var f := n % 8
	_atari_ek(d, n, 0)
	var jo: Node3D = d["joy"]
	var bm: Array = d["btn"]
	match rol:
		"uygulayici":
			var j := Vector3(-0.2 + 0.04 * (1.0 if f % 4 < 2 else -1.0), 0.72, 0.4)
			jo.rotation_degrees.z = -14.0 if f % 4 < 2 else 14.0
			var bi := f % 3
			var b := Vector3(0.14, 0.675 - (0.012 if f % 2 == 0 else 0.0), 0.35)
			_durus(ks, 28.0, 15.0)
			var i := _el(m, ks, j)
			_uzan(m, ks, i, j, 28.0)
			_uzan(m, ks, 1 - i, b, 28.0)
			for k in 3:
				(bm[k] as MeshInstance3D).material_override = d["btn_on"][k] if k == bi else d["btn_off"][k]
		"test-kosucu":
			_durus(ks, 10.0, 8.0)
			var t := Vector3(0.0, 0.98, 0.25)
			_uzan(m, ks, _el(m, ks, t), t + Vector3(0, 0.04 * float(f % 2), 0), 10.0)
			_uzan(m, ks, 1 - _el(m, ks, t), Vector3(0.45, 0.8, 0.05), 10.0)
		"asset-ustasi":
			_genel(m, ks, n, Vector3(-0.45, 0.7, 0.2), 25.0)
		_:
			_genel(m, ks, n, Vector3(0.45, 0.7, 0.2), 25.0)

static func _s_atari(d: Dictionary, n: int, aktif: bool, seviye: String) -> void:
	if not aktif:
		_atari_ek(d, n, 0)
		(d["joy"] as Node3D).rotation_degrees.z = 0.0
		for k in 3:
			(d["btn"][k] as MeshInstance3D).material_override = d["btn_off"][k]
	var hizli := seviye == "haldir" or seviye == "yogun"
	(d["mq"] as MeshInstance3D).material_override = d["mq_a"] if (n / (2 if hizli else 4)) % 2 == 0 else d["mq_b"]

# ================================================================ MONİTÖR
static func _tex_kod() -> ImageTexture:
	if _tx.has("kod"):
		return _tx["kod"]
	var im := _img(64, 32, Color("1b2030"))
	var pal := [Color("7ec8ff"), Color("ffb86b"), Color("a6e3a1"), Color("f38ba8"), Color("cba6f7"), Color("e6e9f2")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_dik(im, 0, 0, 8, 32, Color("171b28"))
	for row in 10:
		var y := row * 3 + 1
		_dik(im, 2, y, 3, 2, Color("5a6275"))
		var x := 10 + (rng.randi() % 4) * 3
		for s in 2 + rng.randi() % 3:
			var w := 3 + rng.randi() % 9
			_dik(im, x, y, w, 2, pal[rng.randi() % pal.size()])
			x += w + 2
	var t := _doku(im)
	_tx["kod"] = t
	return t

static func _tex_ust() -> ImageTexture:
	if _tx.has("ust"):
		return _tx["ust"]
	var im := _img(64, 4, Color("2a3144"))
	_dik(im, 2, 1, 2, 2, Color("ff5f57"))
	_dik(im, 6, 1, 2, 2, Color("febc2e"))
	_dik(im, 10, 1, 2, 2, Color("28c840"))
	_dik(im, 16, 0, 20, 4, Color("1b2030"))
	_dik(im, 19, 1, 12, 1, Color("8a93aa"))
	var t := _doku(im)
	_tx["ust"] = t
	return t

static func _kur_monitor(r: Node3D, d: Dictionary, renk: Color) -> void:
	var tahta := Color("c9a577")
	_b(r, Vector3(0, 0.425, 0), Vector3(1.7, 0.05, 0.85), tahta)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_b(r, Vector3(sx * 0.78, 0.2, sz * 0.36), Vector3(0.06, 0.4, 0.06), KOYU)
	_b(r, Vector3(-0.55, 0.26, 0), Vector3(0.35, 0.28, 0.7), Color("e9ecf1"))
	_b(r, Vector3(-0.55, 0.3, 0.352), Vector3(0.3, 0.07, 0.006), METAL)
	_b(r, Vector3(0, 0.4625, -0.2), Vector3(0.4, 0.025, 0.25), Color("2a2e38"))
	_b(r, Vector3(0, 0.54, -0.22), Vector3(0.1, 0.14, 0.05), Color("2a2e38"))
	var eg := Modeller.grup(r, Vector3(0, 0.89, -0.2))
	eg.rotation_degrees.x = -4
	_b(eg, Vector3.ZERO, Vector3(1.1, 0.68, 0.05), Color("1b1e26"))
	d["kod"] = _quad(eg, Vector3(0, -0.03, 0.026), Vector2(1.0, 0.52), _tex_kod())
	d["kod_mat"] = (d["kod"] as MeshInstance3D).material_override as StandardMaterial3D
	_quad(eg, Vector3(0, 0.28, 0.026), Vector2(1.0, 0.06), _tex_ust())
	d["rozet_a"] = Modeller.mat(Color("3ee07a"), 1.0)
	d["rozet_b"] = Modeller.mat(Color("ff5a5a"), 1.0)
	d["rozet"] = _b(eg, Vector3(0.45, 0.28, 0.03), Vector3(0.06, 0.04, 0.006), Color("3ee07a"), {"glow": 1.0})
	d["rozet"].visible = false
	_b(r, Vector3(-0.05, 0.4625, 0.32), Vector3(0.62, 0.02, 0.2), Color("c9ced6"))
	for i in 3:
		_b(r, Vector3(-0.05, 0.476, 0.27 + i * 0.05), Vector3(0.58, 0.008, 0.035), Color("9aa3b0"))
	_b(r, Vector3(0.45, 0.465, 0.32), Vector3(0.07, 0.025, 0.11), Color("c9ced6"))
	_c(r, Vector3(-0.62, 0.47, 0.25), 0.04, 0.09, renk)
	_b(r, Vector3(0.62, 0.62, -0.2), Vector3(0.1, 0.1, 0.006), Color("f7e463"))

static func _e_monitor(m: Node3D, ks: Node3D, d: Dictionary, rol: String, n: int) -> void:
	var f := n % 8
	(d["kod_mat"] as StandardMaterial3D).uv1_offset = Vector3(0, float(n % 10) * 3.0 / 32.0, 0)
	var ro: MeshInstance3D = d["rozet"]
	match rol:
		"uygulayici", "asset-ustasi":
			_durus(ks, 25.0, 15.0)
			var t1 := Vector3(-0.19 + 0.03 * float(f % 2), 0.488 - 0.01 * float(f % 2), 0.32)
			var t2 := Vector3(0.19 - 0.03 * float(f % 2), 0.488 - 0.01 * float((f + 1) % 2), 0.32)
			var i := _el(m, ks, t1)
			_uzan(m, ks, i, t1, 25.0)
			_uzan(m, ks, 1 - i, t2, 25.0)
		"test-kosucu":
			var t := Vector3(0.45, 0.49 - 0.012 * float(f % 2), 0.32)
			_durus(ks, 25.0, 15.0)
			_uzan(m, ks, _el(m, ks, t), t, 25.0)
			ro.visible = true
			ro.material_override = d["rozet_b"] if (n / 4) % 3 == 1 else d["rozet_a"]
		_:
			_durus(ks, 5.0, 5.0)
			var t := Vector3(0.45, 1.0 + 0.03 * float(f % 2), -0.1)
			_uzan(m, ks, _el(m, ks, t), t, 5.0)

static func _s_monitor(d: Dictionary, n: int, aktif: bool) -> void:
	if not aktif:
		(d["kod_mat"] as StandardMaterial3D).uv1_offset = Vector3(0, float((n / 4) % 10) * 3.0 / 32.0, 0)
		(d["rozet"] as MeshInstance3D).visible = false

# ================================================================ TELEFON
static func _tex_telefon(renk: Color) -> ImageTexture:
	var key := "tel" + renk.to_html(false)
	if _tx.has(key):
		return _tx[key]
	var im := _img(38, 64, Color("000000"))
	var a := renk.darkened(0.45)
	var b := renk.lightened(0.35)
	for y in 64:
		_dik(im, 0, y, 38, 1, a.lerp(b, float(y) / 63.0))
	_dik(im, 3, 2, 8, 1, Color("ffffff"))
	_dik(im, 30, 1, 5, 3, Color("ffffff"))
	var pal := [Color("e23a3a"), Color("3a7be2"), Color("2eae5e"), Color("f2c230"), Color("8656d2"), Color("1fa7b8"), Color("e0509f"), Color("ee7d22")]
	for r in 5:
		for c in 4:
			var x := 3 + c * 9
			var y := 8 + r * 10
			_dik(im, x, y, 7, 7, pal[(r * 4 + c * 3) % 8])
			_dik(im, x + 2, y + 2, 3, 3, Color("ffffff") if (r + c) % 2 == 0 else Color("1b1d2b"))
	_dik(im, 1, 56, 36, 8, renk.lightened(0.6))
	for c in 4:
		_dik(im, 3 + c * 9, 57, 7, 6, pal[(c * 2 + 1) % 8])
	var t := _doku(im)
	_tx[key] = t
	return t

static func _kur_telefon(r: Node3D, d: Dictionary, renk: Color) -> void:
	_b(r, Vector3(0, 0.025, 0), Vector3(0.9, 0.05, 0.4), KOYU)
	_b(r, Vector3(0, 0.3, -0.17), Vector3(0.5, 0.5, 0.12), Color("3a404d"))
	var pg := Modeller.grup(r, Vector3(0, 0.05, -0.04))
	pg.rotation_degrees.x = -8
	d["pg"] = pg
	_b(pg, Vector3(0, 0.6, 0), Vector3(0.74, 1.2, 0.09), Color("1b1e26"))
	_b(pg, Vector3(0, 0.6, 0.0), Vector3(0.76, 1.18, 0.07), Color("2e333f"))
	_quad(pg, Vector3(0, 0.6, 0.0455), Vector2(0.66, 1.08), _tex_telefon(renk))
	_b(pg, Vector3(0, 1.145, 0.048), Vector3(0.16, 0.024, 0.006), Color("0c0e12"))
	_b(pg, Vector3(0, 0.07, 0.048), Vector3(0.2, 0.01, 0.006), Color("e9ecf1"))
	_b(pg, Vector3(0.385, 0.85, 0), Vector3(0.015, 0.14, 0.03), Color("4a505e"))
	_b(pg, Vector3(0.385, 0.62, 0), Vector3(0.015, 0.09, 0.03), Color("4a505e"))
	d["rz_a"] = Modeller.mat(Color("ff4d4d"), 1.0)
	d["rz_b"] = Modeller.mat(Color("8a2a2a"), 0.0)
	d["rozet"] = _b(pg, Vector3(0.18, 1.035, 0.05), Vector3(0.05, 0.05, 0.008), Color("ff4d4d"), {"glow": 1.0})
	var dk := Modeller.grup(null)
	_c(dk, Vector3.ZERO, 0.045, 0.006, Color("fff3b0"), {"rot": Vector3(90, 0, 0), "glow": 1.0})
	_arac_ekle(r, d, "dokun", dk)

static func _ekran_noktasi(sx: float, sy: float) -> Vector3:
	# ekran-yerel (x: -0.33..0.33, y: 0.06..1.14) -> maket-yerel (pg: pos (0,.05,-.04), rot x -8)
	var b := Basis(Vector3.RIGHT, deg_to_rad(-8.0))
	return b * Vector3(sx, sy, 0.06) + Vector3(0, 0.05, -0.04)

static func _e_telefon(m: Node3D, ks: Node3D, d: Dictionary, rol: String, n: int) -> void:
	var f := n % 8
	var xs := [-0.2, 0.0, 0.2, -0.1, 0.12, 0.0, -0.22, 0.2]
	var ys := [0.46, 0.4, 0.5, 0.58, 0.44, 0.36, 0.5, 0.42]
	var dk: Node3D = d["araclar"]["dokun"]
	match rol:
		"test-kosucu", "asset-ustasi":
			var iki := rol == "test-kosucu"
			var t := _ekran_noktasi(xs[f] if iki else 0.0, ys[f] if iki else 0.62 - 0.05 * float(f))
			_durus(ks, 25.0, 18.0)
			var i := _el(m, ks, t)
			_uzan(m, ks, i, t, 25.0)
			_arac(d, "dokun", n, f % 2 == 0, t + Vector3(0, 0, 0.004), Vector3(-8, 0, 0))
		_:
			var t := _ekran_noktasi(xs[(f * 3) % 8], ys[(f * 3) % 8])
			_durus(ks, 25.0, 18.0)
			_uzan(m, ks, _el(m, ks, t), t, 25.0)
			_arac(d, "dokun", n, f % 3 == 0, t + Vector3(0, 0, 0.004), Vector3(-8, 0, 0))
	dk.scale = Vector3.ONE

static func _s_telefon(d: Dictionary, n: int, aktif: bool) -> void:
	(d["rozet"] as MeshInstance3D).material_override = d["rz_a"] if (n / 5) % 2 == 0 else d["rz_b"]

# ================================================================ BEYAZ TAHTA
static func _tex_tahta() -> ImageTexture:
	if _tx.has("tahta"):
		return _tx["tahta"]
	var im := _img(72, 50, Color("f9fafc"))
	var mav := Color("3a7be2")
	var gri := Color("9aa3b0")
	_dik(im, 4, 3, 64, 1, gri)
	for p in [Vector2i(6, 8), Vector2i(29, 8), Vector2i(52, 8)]:
		_dik(im, p.x, p.y, 15, 1, mav)
		_dik(im, p.x, p.y + 8, 15, 1, mav)
		_dik(im, p.x, p.y, 1, 9, mav)
		_dik(im, p.x + 14, p.y, 1, 9, mav)
		_dik(im, p.x + 3, p.y + 4, 9, 1, gri)
	for xx in [22, 45]:
		_dik(im, xx, 12, 6, 1, Color("e23a3a"))
		_dik(im, xx + 5, 11, 1, 3, Color("e23a3a"))
	_dik(im, 4, 22, 20, 1, gri)
	_dik(im, 4, 25, 14, 1, gri)
	_dik(im, 40, 22, 28, 1, gri)
	_dik(im, 2, 19, 1, 14, Color("20242c"))
	_dik(im, 2, 33, 18, 1, Color("20242c"))
	_dik(im, 28, 36, 16, 1, Color("c9ced8"))
	var t := _doku(im)
	_tx["tahta"] = t
	return t

static func _kur_tahta(r: Node3D, d: Dictionary, renk: Color) -> void:
	for sx in [-1.0, 1.0]:
		_b(r, Vector3(sx * 0.6, 0.02, 0), Vector3(0.06, 0.04, 0.4), KOYU)
		_b(r, Vector3(sx * 0.6, 0.11, 0), Vector3(0.05, 0.14, 0.05), METAL)
	_b(r, Vector3(0, 0.675, 0), Vector3(1.5, 1.05, 0.06), Color("c4cad4"))
	_quad(r, Vector3(0, 0.675, 0.032), Vector2(1.44, 0.99), _tex_tahta())
	_b(r, Vector3(0, 0.15, 0.06), Vector3(1.2, 0.03, 0.08), METAL)
	var mk := [Color("e23a3a"), Color("3a7be2"), Color("2eae5e"), Color("20242c")]
	for i in 4:
		_c(r, Vector3(-0.3 + i * 0.12, 0.175, 0.07), 0.012, 0.09, mk[i], {"rot": Vector3(0, 0, 90)})
	_b(r, Vector3(0, 1.12, 0.05), Vector3(0.5, 0.05, 0.01), renk)
	# çizim bölgeleri: A grafik, B karalama (gülen yüz), C yazı satırları
	var A := []
	var ap := [Vector2(0, 0), Vector2(0.06, 0.04), Vector2(0.12, 0.02), Vector2(0.18, 0.1), Vector2(0.24, 0.07), Vector2(0.3, 0.15), Vector2(0.36, 0.14), Vector2(0.42, 0.22)]
	for i in ap.size():
		A.append(_b(r, Vector3(-0.75 + ap[i].x, 0.52 + ap[i].y, 0.042), Vector3(0.055, 0.02, 0.006), Color("3a7be2"), {"rot": Vector3(0, 0, 25)}))
	var Bn := []
	for i in 10:
		var a := TAU * float(i) / 10.0
		Bn.append(_b(r, Vector3(0.55 + 0.1 * cos(a), 0.65 + 0.1 * sin(a), 0.042), Vector3(0.05, 0.02, 0.006), Color("ee7d22"), {"rot": Vector3(0, 0, rad_to_deg(a) + 90.0)}))
	Bn.append(_b(r, Vector3(0.52, 0.67, 0.042), Vector3(0.02, 0.02, 0.006), Color("20242c")))
	Bn.append(_b(r, Vector3(0.59, 0.67, 0.042), Vector3(0.02, 0.02, 0.006), Color("20242c")))
	Bn.append(_b(r, Vector3(0.555, 0.61, 0.042), Vector3(0.07, 0.015, 0.006), Color("20242c")))
	var C := []
	for i in 3:
		C.append(_b(r, Vector3(-0.19 + 0.19, 0.74 - i * 0.07, 0.042), Vector3(0.38 - 0.06 * i, 0.022, 0.006), Color("20242c") if i != 1 else Color("2eae5e")))
	d["zA"] = A
	d["zB"] = Bn
	d["zC"] = C
	var mc := Modeller.grup(null)
	_c(mc, Vector3(0, 0, 0), 0.013, 0.12, Color("20242c"), {"rot": Vector3(90, 0, 0)})
	_c(mc, Vector3(0, 0, -0.07), 0.009, 0.02, Color("e23a3a"), {"rot": Vector3(90, 0, 0)})
	_arac_ekle(r, d, "kalem", mc)

static func _goster(arr: Array, say: int) -> void:
	for i in arr.size():
		(arr[i] as Node3D).visible = i < say

static func _e_tahta(m: Node3D, ks: Node3D, d: Dictionary, rol: String, n: int) -> void:
	var f := n % 14
	var A: Array = d["zA"]
	var B: Array = d["zB"]
	var C: Array = d["zC"]
	var t := Vector3.ZERO
	_durus(ks, 25.0, 15.0)
	match rol:
		"asset-ustasi":
			var say := mini(B.size(), f + 1)
			_goster(B, say)
			_goster(A, A.size())
			_goster(C, C.size())
			t = (B[maxi(say - 1, 0)] as Node3D).position
		"test-kosucu":
			var say := mini(C.size(), (f / 4) + 1)
			_goster(C, say)
			_goster(A, A.size())
			_goster(B, B.size())
			var cp: Vector3 = (C[maxi(say - 1, 0)] as Node3D).position
			t = Vector3(cp.x - 0.15 + 0.3 * float(f % 4) / 4.0, cp.y, cp.z)
		_:
			var say := mini(A.size(), f + 1)
			_goster(A, say)
			_goster(B, B.size())
			_goster(C, C.size())
			t = (A[maxi(say - 1, 0)] as Node3D).position
	t.z = 0.06
	_arac(d, "kalem", n, true, t + Vector3(0, 0, 0.03), Vector3(0, 0, 0))
	_uzan(m, ks, _el(m, ks, t), t, 25.0)

static func _s_tahta(d: Dictionary, n: int, aktif: bool) -> void:
	if aktif:
		return
	_goster(d["zA"], 99)
	_goster(d["zB"], 99)
	_goster(d["zC"], 99)
