class_name Modeller
extends RefCounted
## 3B pixel-art modelleri: ilkel şekillerden, tek toon shader'lı, önbellekli mesh/malzeme.
## Konvensiyon: bir nesnenin "ön"ü +Z'dir (kisi() yüzü +Z'ye bakar). Birim ~ metre, kişi ~1.07 boyunda (chibi).
## masa_takimi(): masa merkezi orijin; kullanıcı -Z tarafında oturur ve +Z'ye (masaya) bakar.

const OPAK := """
shader_type spatial;
render_mode unshaded;
uniform vec4 col : source_color = vec4(1.0);
uniform float glow = 0.0;
uniform float tile = 0.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float d = dot(n, normalize(vec3(0.3, 0.9, 0.6)));
	float b = d > 0.7 ? 1.0 : (d > 0.4 ? 0.88 : (d > 0.0 ? 0.74 : 0.62));
	vec3 c = col.rgb;
	if (tile > 0.0) {
		vec2 g = floor(wpos.xz / tile);
		c *= 1.0 - 0.055 * mod(g.x + g.y, 2.0);
	}
	ALBEDO = mix(c * b, c, glow);
}
"""

const CEPHE := """
shader_type spatial;
render_mode unshaded;
uniform vec4 col : source_color = vec4(0.5);
uniform vec4 sis : source_color = vec4(0.7);
uniform float sis_orani = 0.4;
uniform float gece = 0.0;
uniform vec2 hucre = vec2(0.9, 1.1);
uniform float tohum = 1.0;
varying vec3 wpos;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + tohum * 7.3) * 43758.5453); }
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float d = dot(n, normalize(vec3(0.3, 0.9, 0.6)));
	float b = d > 0.7 ? 1.0 : (d > 0.4 ? 0.88 : (d > 0.0 ? 0.74 : 0.62));
	vec3 c = col.rgb * b;
	if (abs(n.y) < 0.5) {
		float u = (abs(n.x) > 0.5) ? wpos.z : wpos.x;
		vec2 cell = vec2(u, wpos.y) / hucre;
		vec2 id = floor(cell);
		vec2 f = fract(cell);
		float win = step(0.18, f.x) * step(f.x, 0.82) * step(0.22, f.y) * step(f.y, 0.78);
		float on = step(1.0 - 0.65 * gece, h21(id));
		vec3 off = c * mix(1.18, 0.55, gece);
		vec3 wc = mix(off, vec3(1.0, 0.82, 0.45), on);
		c = mix(c, wc, win);
	}
	ALBEDO = mix(c, sis.rgb, sis_orani);
}
"""

const GOK := """
shader_type spatial;
render_mode unshaded;
uniform vec4 ust : source_color = vec4(0.3, 0.6, 0.9, 1.0);
uniform vec4 ufuk : source_color = vec4(0.8, 0.9, 0.97, 1.0);
uniform float gece = 0.0;
uniform vec2 cisim = vec2(0.78, 0.2);
uniform vec4 cisim_renk : source_color = vec4(1.0, 0.92, 0.6, 1.0);
uniform float yildiz = 0.0;
float h21(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float t = floor((1.0 - UV.y) * 9.0) / 9.0;
	vec3 c = mix(ufuk.rgb, ust.rgb, t);
	vec2 px = floor(FRAGCOORD.xy / 1.0);
	float s = step(0.9965, h21(px)) * yildiz * smoothstep(0.25, 0.7, 1.0 - UV.y);
	c = mix(c, vec3(1.0), s);
	vec2 q = (UV - cisim) * vec2(2.0, 3.0) * 1.0;
	float dd = length(q);
	c = mix(c, cisim_renk.rgb, step(dd, 0.085));
	ALBEDO = c;
}
"""

static var _sh_opak: Shader
static var _sh_cam: Shader
static var _sh_cephe: Shader
static var _sh_gok: Shader
static var _mats := {}
static var _meshes := {}
static var _tex := {}

const TEN := [Color("f6d3b8"), Color("eebf9b"), Color("d9a27a"), Color("b07a55"), Color("825034")]
const SAC := [Color("22201f"), Color("4a2e1f"), Color("7a5033"), Color("d8b45c"), Color("a8442a"), Color("9a9ca4")]
const MODEL_RENK := {
	"opus": Color("f2c14e"), "sonnet": Color("d8dde6"), "haiku": Color("c9833f"), "fable": Color("a86cdc"),
}
const PROVIDER_STIL := {
	"claude": {"renk": Color("e26a3b"), "ikincil": Color("b8441e"), "etiket": "Claude", "kisa": "C", "aksesuar": "yaka"},
	"antigravity": {"renk": Color("4b8bf5"), "ikincil": Color("2a5cc4"), "etiket": "Gemini", "kisa": "G", "aksesuar": "vizor"},
	"codex": {"renk": Color("22b573"), "ikincil": Color("157a4c"), "etiket": "Codex", "kisa": "X", "aksesuar": "sapka"},
	"opencode": {"renk": Color("9b5de5"), "ikincil": Color("6932b0"), "etiket": "OpenCode", "kisa": "O", "aksesuar": "kulaklik"},
}
const SIRKET_PALET := [
	Color("e2573f"), Color("3a8ae0"), Color("2aa57c"), Color("8656d2"),
	Color("e6a620"), Color("e0509f"), Color("1fa7b8"), Color("5d6f8c"),
]
const DIREKTOR_MOR := Color("6b3fc4")      ## v10.1b: Fable direktör ceketi
const DIREKTOR_ALTIN := Color("f2c14e")    ## kravat, gözlük, isim levhası
const DIREKTOR_MOR_KOYU := Color("4b2c96")  ## çip/plaka zemini (altın yazıyla kontrast >= 4,5)
const BETON := Color("c9ced6")
const GRAFIT := Color("2d3340")

# Kıyafet tablosu (TASARIM_V2 "Kadro")
const ROL := {
	"mudur": {"ust": Color("22345f"), "pantolon": Color("1c2848"), "gomlek": Color("f4f6fa"), "kravat": Color("c5303a"), "ceket": true},
	"kidemli": {"ust": Color("8d939f"), "pantolon": Color("2c313d"), "gomlek": Color("f4f6fa"), "kravat": Color("4b5568"), "ceket": true, "gozluk": true, "sac": Color("a4a6ad")},
	"uygulayici": {"ust": Color("8fc3f0"), "pantolon": Color("273554"), "gomlek": Color("8fc3f0"), "kravat": Color("1f3566"), "kivrik": true},
	"asset-ustasi": {"ust": Color("1b1b21"), "pantolon": Color("3a4a66"), "balikci": true, "bere": Color("2f7378")},
	"test-kosucu": {"ust": Color("f4f6fa"), "pantolon": Color("30343f"), "yelek": Color("f58a1f"), "pano": true},
	"tarayici": {"ust": Color("c3c7d0"), "pantolon": Color("4a4f5c"), "boy": 0.86, "kazak": true},
	"serbest": {"ust": Color("c9ae84"), "pantolon": Color("3d3a36"), "tren": true, "sirt": true},
}

# ---------------------------------------------------------------- malzeme / mesh
static func _shader(tip: String) -> Shader:
	if tip == "cam":
		if _sh_cam == null:
			_sh_cam = Shader.new()
			_sh_cam.code = OPAK.replace("ALBEDO = mix(c * b, c, glow);", "ALBEDO = mix(c * b, c, glow);\n\tALPHA = col.a;")
		return _sh_cam
	if _sh_opak == null:
		_sh_opak = Shader.new()
		_sh_opak.code = OPAK
	return _sh_opak

static var gece_karart := 0.0   ## 0..1: ışıksız yüzeyleri geceye göre karartır (plaza)
const GECE_ADIM := 0.05   ## v10.7.1: gece oranı bu adımlara yuvarlanır (karartılmış malzeme çeşidi sınırlı; şafak/akşamüstü sızıntısı)
const MAT_SINIR := 4000

## Yuvarlanmış gece oranı (sahne kurulumu ve malzeme anahtarı için).
static func gece_adimli(saat: float) -> float:
	return snappedf(gece_orani(saat), GECE_ADIM)

static func mat(c: Color, glow: float = 0.0, tile: float = 0.0) -> ShaderMaterial:
	if gece_karart > 0.0 and glow < 0.5:
		var k := gece_karart
		c = Color(c.r * (1.0 - 0.58 * k), c.g * (1.0 - 0.54 * k), c.b * (1.0 - 0.32 * k), c.a)
	var key := "%s|%.2f|%.2f" % [c.to_html(true), glow, tile]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = _shader("cam" if c.a < 0.99 else "opak")
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("tile", tile)
	if _mats.size() >= MAT_SINIR:   # v10.7.1: güvenlik sınırı (sahnedeki düğümler kendi malzemelerini tutar; önbellek yeniden dolar)
		_mats.clear()
	_mats[key] = m
	return m

static func _mesh(tip: String, s: Vector3) -> Mesh:
	var key := "%s%.3f,%.3f,%.3f" % [tip, s.x, s.y, s.z]
	if _meshes.has(key):
		return _meshes[key]
	var m: Mesh
	if tip == "b":
		var b := BoxMesh.new()
		b.size = s
		m = b
	elif tip == "c" or tip == "n":
		var c := CylinderMesh.new()
		c.top_radius = 0.0 if tip == "n" else s.x
		c.bottom_radius = s.x
		c.height = s.y
		c.radial_segments = 8
		c.rings = 1
		m = c
	elif tip == "s":
		var sp := SphereMesh.new()
		sp.radius = s.x
		sp.height = s.x * 2.0
		sp.radial_segments = 10
		sp.rings = 5
		m = sp
	elif tip == "t":
		var pr := PrismMesh.new()
		pr.size = s
		m = pr
	else:
		var k := CapsuleMesh.new()
		k.radius = s.x
		k.height = s.y
		k.radial_segments = 8
		k.rings = 2
		m = k
	_meshes[key] = m
	return m

## Ana yapı taşı. tip: b kutu, c silindir (s.x yarıçap, s.y boy), n koni, s küre (s.x yarıçap), t prizma, k kapsül.
## o: rot (derece Vector3), glow, tile, sc (Vector3 ölçek), ad
static func p(par: Node, tip: String, s: Vector3, pos: Vector3, col: Color, o: Dictionary = {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(tip, s)
	mi.material_override = mat(col, o.get("glow", 0.0), o.get("tile", 0.0))
	mi.position = pos
	if o.has("rot"):
		mi.rotation_degrees = o["rot"]
	if o.has("sc"):
		mi.scale = o["sc"]
	if o.has("ad"):
		mi.name = o["ad"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	par.add_child(mi)
	return mi

static func grup(par: Node, pos: Vector3 = Vector3.ZERO, rot_y: float = 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = rot_y
	if par:
		par.add_child(n)
	return n

## +Z ön olan nesneyi (x,z) yönüne çevirir.
static func bak(n: Node3D, hedef: Vector3) -> void:
	var d := hedef - n.position
	n.rotation.y = atan2(d.x, d.z)

# ---------------------------------------------------------------- piksel işaretleri (balonlar)
const IKON := {
	"lens": [".bbb...", "b...b..", "b...b..", "b...b..", ".bbb...", "....k..", ".....k."],
	"term": ["ddddddd", "dg....d", "d.g...d", "dg..ggd", "d.....d", "d.....d", "ddddddd"],
	"globe": [".bbbbb.", "bbbwbbb", "bwbwbwb", "wwwwwww", "bwbwbwb", "bbbwbbb", ".bbbbb."],
	"pen": ["......o", ".....oo", "....oo.", "...oo..", "..oo...", ".kk....", "k......"],
	"cube": ["...q...", "..qqq..", ".qqqqq.", "pppqPPP", "pppPPPP", "pppPPPP", ".ppPPP."],
	"skill": ["...yy..", "..yy...", ".yyyyy.", "...yy..", "..yy...", ".y.....", "......."],
}
const IKON_PAL := {
	"k": Color("1b1d2b"), "d": Color("2a2f45"), "g": Color("5be07a"), "b": Color("3b82d9"), "w": Color("ffffff"),
	"o": Color("f0902a"), "y": Color("ffd24a"), "p": Color("8a52d1"), "P": Color("5b2f9a"), "q": Color("c4a0f4"),
}

static func arac_ikonu(arac: String) -> String:
	var a := OturumAdaptor.arac_norm(arac)
	if a == "Bash":
		return "term"
	if a in ["Edit", "Write", "NotebookEdit", "MultiEdit"]:
		return "pen"
	if a in ["WebSearch", "WebFetch"]:
		return "globe"
	if a in ["Grep", "Glob", "Read"]:
		return "lens"
	if a == "Skill":
		return "skill"
	return "cube"

static func _balon_tex(tip: String) -> Texture2D:
	if _tex.has(tip):
		return _tex[tip]
	var k := Color("1b1d2b")
	var img: Image
	if tip == "!":
		img = Image.create(11, 15, false, Image.FORMAT_RGBA8)
		var y := Color("ffd24a")
		for yy in 11:
			for xx in 11:
				var kose := (xx == 0 or xx == 10) and (yy == 0 or yy == 10)
				if kose:
					continue
				var kenar := xx == 0 or xx == 10 or yy == 0 or yy == 10
				img.set_pixel(xx, yy, k if kenar else y)
		for yy in range(2, 7):
			for xx in range(4, 7):
				img.set_pixel(xx, yy, k)
		for yy in range(8, 10):
			for xx in range(4, 7):
				img.set_pixel(xx, yy, k)
		img.set_pixel(4, 11, k)
		img.set_pixel(5, 11, y)
		img.set_pixel(6, 11, k)
		img.set_pixel(5, 12, k)
	elif tip == "…":
		img = Image.create(15, 12, false, Image.FORMAT_RGBA8)
		for yy in 9:
			for xx in 15:
				var kose := (xx == 0 or xx == 14) and (yy == 0 or yy == 8)
				if kose:
					continue
				var kenar := xx == 0 or xx == 14 or yy == 0 or yy == 8
				img.set_pixel(xx, yy, k if kenar else Color.WHITE)
		for dx in [3, 6, 9]:
			for a in 2:
				for b in 2:
					img.set_pixel(dx + 1 + a, 3 + b, k)
		img.set_pixel(6, 9, k)
		img.set_pixel(7, 9, Color.WHITE)
		img.set_pixel(8, 9, k)
		img.set_pixel(7, 10, k)
	elif tip == "z":
		img = Image.create(7, 7, false, Image.FORMAT_RGBA8)
		var zz := ["zzzzz", "...z.", "..z..", ".z...", "zzzzz"]
		for yy in 5:
			for xx in 5:
				if zz[yy][xx] == "z":
					for ox in range(-1, 2):
						for oy in range(-1, 2):
							var px := xx + 1 + ox
							var py := yy + 1 + oy
							if img.get_pixel(px, py).a == 0.0:
								img.set_pixel(px, py, k)
		for yy in 5:
			for xx in 5:
				if zz[yy][xx] == "z":
					img.set_pixel(xx + 1, yy + 1, Color("f4ecff"))
	else:
		img = Image.create(11, 14, false, Image.FORMAT_RGBA8)
		for yy in 11:
			for xx in 11:
				var kose := (xx == 0 or xx == 10) and (yy == 0 or yy == 10)
				if kose:
					continue
				var kenar := xx == 0 or xx == 10 or yy == 0 or yy == 10
				img.set_pixel(xx, yy, k if kenar else Color.WHITE)
		var rows: Array = IKON.get(tip, IKON["cube"])
		for yy in 7:
			for xx in 7:
				var ch: String = rows[yy][xx]
				if ch != ".":
					img.set_pixel(2 + xx, 2 + yy, IKON_PAL[ch])
		img.set_pixel(4, 11, k)
		img.set_pixel(5, 11, Color.WHITE)
		img.set_pixel(6, 11, k)
		img.set_pixel(5, 12, k)
	var t := ImageTexture.create_from_image(img)
	_tex[tip] = t
	return t

## Billboard piksel balonu: "!", "…", "z" ya da ikon adı (lens, term, globe, pen, cube).
static func isaret(tip: String, ppu: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = _balon_tex(tip)
	s.pixel_size = 1.0 / ppu
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = false
	s.no_depth_test = true
	s.render_priority = 5
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	return s

# ---------------------------------------------------------------- KİŞİ
static func _rng(tohum: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = absi(tohum) * 2654435761 + 12345
	return r

static func tohum_of(metin: String) -> int:
	return absi(metin.hash())

static func _bacak(root: Node3D, sd: float, pant: Color, ayak: Color, d: Dictionary) -> void:
	var hip := Node3D.new()
	hip.position = Vector3(sd * 0.075, 0.30, 0)
	root.add_child(hip)
	p(hip, "b", Vector3(0.105, 0.15, 0.105), Vector3(0, -0.07, 0), pant)
	var knee := Node3D.new()
	knee.position = Vector3(0, -0.14, 0)
	hip.add_child(knee)
	p(knee, "b", Vector3(0.095, 0.13, 0.095), Vector3(0, -0.065, 0), pant)
	p(knee, "b", Vector3(0.105, 0.045, 0.16), Vector3(0, -0.1375, 0.03), ayak)
	d["hip"].append(hip)
	d["knee"].append(knee)

static func _kol(ust: Node3D, sd: float, kum: Color, ten: Color, forearm_skin: bool, d: Dictionary) -> void:
	var sh := Node3D.new()
	sh.position = Vector3(sd * 0.19, 0.275, 0)
	ust.add_child(sh)
	p(sh, "b", Vector3(0.078, 0.15, 0.078), Vector3(0, -0.07, 0), kum)
	var el := Node3D.new()
	el.position = Vector3(0, -0.14, 0)
	sh.add_child(el)
	p(el, "b", Vector3(0.07, 0.13, 0.07), Vector3(0, -0.06, 0), ten if forearm_skin else kum)
	if forearm_skin:
		p(el, "b", Vector3(0.082, 0.03, 0.082), Vector3(0, -0.01, 0), kum)
	var el_hand := Node3D.new()
	el_hand.position = Vector3(0, -0.14, 0)
	el.add_child(el_hand)
	p(el_hand, "s", Vector3(0.044, 0, 0), Vector3.ZERO, ten)
	d["sh"].append(sh)
	d["el"].append(el)
	d["el_hand"].append(el_hand)

## rol: mudur kidemli uygulayici asset-ustasi test-kosucu tarayici serbest.
## poz: otur_yaz ayakta ayakta_izle ayakta_kupa yaslan kanepe_kupa uyukla. model: opus sonnet haiku fable ("" = gri).
## provider: claude antigravity codex opencode ("" = yalnız rol kıyafeti).
static func kisi(rol: String, tohum: int, poz: String, model: String = "", provider: String = "") -> Node3D:
	var rd: Dictionary = ROL.get(rol, ROL["serbest"])
	var ps: Dictionary = PROVIDER_STIL.get(provider, {})
	var fable := model == "fable"   # v10.1b: Fable = direktör kıyafeti (mor ceket, altın kravat, yuvarlak gözlük); müdür ve işçi
	if fable:
		rd = rd.duplicate()
		for kk in ["yelek", "kazak", "tren", "sirt", "balikci", "kivrik", "bere", "pano", "gozluk"]:
			rd.erase(kk)
		rd["ust"] = DIREKTOR_MOR
		rd["gomlek"] = Color("f4f6fa")
		rd["kravat"] = DIREKTOR_ALTIN
		rd["ceket"] = true
	var rng := _rng(tohum)
	var ten: Color = TEN[rng.randi() % TEN.size()]
	var sac: Color = rd.get("sac", SAC[rng.randi() % SAC.size()])
	var stil := rng.randi() % 5
	var gomlek: Color = rd.get("gomlek", rd["ust"])
	var ust_renk: Color = rd["ust"]
	if not ps.is_empty() and not fable:
		ust_renk = ust_renk.lerp(ps["renk"], 0.42)
	var parca := {"hip": [], "knee": [], "sh": [], "el": [], "el_hand": []}
	var root := Node3D.new()
	root.name = "Kisi"
	root.scale = Vector3.ONE * rd.get("boy", 1.0)

	var ayak := Color("1d1f27")
	if rol == "uygulayici" or rol == "serbest":
		ayak = Color("3a2a22")
	for sd in [-1.0, 1.0]:
		_bacak(root, sd, rd["pantolon"], ayak, parca)

	var ust := Node3D.new()
	ust.name = "ust"
	ust.position = Vector3(0, 0.30, 0)
	root.add_child(ust)
	# gövde
	p(ust, "b", Vector3(0.30, 0.30, 0.20), Vector3(0, 0.15, 0), ust_renk)
	if rd.has("ceket"):
		p(ust, "b", Vector3(0.11, 0.25, 0.012), Vector3(0, 0.165, 0.103), gomlek)
		p(ust, "b", Vector3(0.14, 0.03, 0.12), Vector3(0, 0.305, 0.0), gomlek)
		if rd.has("kravat") and (rol == "mudur" or fable):
			p(ust, "b", Vector3(0.04, 0.2, 0.012), Vector3(0, 0.16, 0.11), rd["kravat"])
		# yaka kenarları (ceket)
		p(ust, "b", Vector3(0.05, 0.22, 0.014), Vector3(-0.075, 0.17, 0.104), ust_renk.darkened(0.15), {"rot": Vector3(0, 0, -12)})
		p(ust, "b", Vector3(0.05, 0.22, 0.014), Vector3(0.075, 0.17, 0.104), ust_renk.darkened(0.15), {"rot": Vector3(0, 0, 12)})
	if rol == "uygulayici" and not fable:
		p(ust, "b", Vector3(0.14, 0.03, 0.12), Vector3(0, 0.305, 0.0), gomlek.lightened(0.35))
		p(ust, "b", Vector3(0.045, 0.2, 0.012), Vector3(0, 0.15, 0.104), rd["kravat"])
	if rd.has("balikci"):
		p(ust, "c", Vector3(0.085, 0.07, 0), Vector3(0, 0.32, 0), ust_renk)
	if rd.has("yelek"):
		p(ust, "b", Vector3(0.31, 0.27, 0.214), Vector3(0, 0.145, 0), rd["yelek"])
		p(ust, "b", Vector3(0.05, 0.27, 0.216), Vector3(0, 0.145, 0), Color("f4f6fa"))
		p(ust, "b", Vector3(0.31, 0.025, 0.218), Vector3(0, 0.07, 0), Color("e8ecf2"))
		p(ust, "b", Vector3(0.14, 0.03, 0.12), Vector3(0, 0.305, 0.0), Color("f4f6fa"))
	if rd.has("kazak"):
		p(ust, "b", Vector3(0.20, 0.035, 0.13), Vector3(0, 0.31, 0), ust_renk.lightened(0.12))
		p(ust, "b", Vector3(0.31, 0.03, 0.21), Vector3(0, 0.015, 0), ust_renk.darkened(0.1))
	if rd.has("tren"):
		p(ust, "b", Vector3(0.33, 0.16, 0.22), Vector3(0, -0.04, 0), ust_renk)
		p(ust, "b", Vector3(0.335, 0.025, 0.225), Vector3(0, 0.04, 0), Color("4a3a2a"))
		p(ust, "b", Vector3(0.16, 0.05, 0.10), Vector3(0, 0.31, -0.01), ust_renk.lightened(0.1))
	if rd.has("sirt"):
		p(ust, "b", Vector3(0.22, 0.26, 0.10), Vector3(0, 0.15, -0.16), Color("7d4b32"))
		p(ust, "b", Vector3(0.20, 0.10, 0.02), Vector3(0, 0.10, -0.215), Color("5e3825"))
		p(ust, "b", Vector3(0.03, 0.28, 0.02), Vector3(-0.09, 0.15, 0.105), Color("5e3825"))
		p(ust, "b", Vector3(0.03, 0.28, 0.02), Vector3(0.09, 0.15, 0.105), Color("5e3825"))
	# yaka kartı (sağlayıcı çerçeveli model rozeti) + omuz/yaka sağlayıcı şeridi
	var pr_renk: Color = ps.get("renk", Color("9aa0ad"))
	var kart: Color = MODEL_RENK.get(model, pr_renk if not ps.is_empty() else Color("9aa0ad"))
	var cerceve: Color = pr_renk if not ps.is_empty() else Color("f4f6fa")
	p(ust, "b", Vector3(0.03, 0.14, 0.012), Vector3(0.065, 0.235, 0.108), cerceve.darkened(0.35), {"rot": Vector3(0, 0, 8)})
	p(ust, "b", Vector3(0.095, 0.125, 0.014), Vector3(0.08, 0.115, 0.112), cerceve, {"glow": 0.25 if not ps.is_empty() else 0.0})
	p(ust, "b", Vector3(0.072, 0.072, 0.016), Vector3(0.08, 0.098, 0.113), kart, {"glow": 0.4})
	if not ps.is_empty():
		p(ust, "b", Vector3(0.312, 0.038, 0.214), Vector3(0, 0.285, 0), ps["ikincil"])
		p(ust, "b", Vector3(0.316, 0.024, 0.216), Vector3(0, 0.03, 0), pr_renk)
	# kollar
	var kol_kum: Color = ust_renk
	if rd.has("yelek"):
		kol_kum = Color("f4f6fa")
	var rolled: bool = rd.has("kivrik")
	_kol(ust, -1.0, kol_kum, ten, rolled, parca)
	_kol(ust, 1.0, kol_kum, ten, rolled, parca)
	if rd.has("pano"):
		var pano := grup(parca["el_hand"][0])
		p(pano, "b", Vector3(0.13, 0.17, 0.02), Vector3(0, 0.0, 0.07), Color("b58a52"), {"rot": Vector3(90, 0, 0)})
		p(pano, "b", Vector3(0.105, 0.14, 0.022), Vector3(0, 0.0, 0.072), Color("f6f7fa"), {"rot": Vector3(90, 0, 0)})
		pano.position = Vector3(0, 0, 0.0)
	# baş
	var bas := Node3D.new()
	bas.name = "bas"
	bas.position = Vector3(0, 0.31, 0)
	ust.add_child(bas)
	p(bas, "s", Vector3(0.235, 0, 0), Vector3(0, 0.215, 0), ten, {"sc": Vector3(1.0, 0.93, 0.95)})
	for sd in [-1.0, 1.0]:
		p(bas, "b", Vector3(0.05, 0.075, 0.02), Vector3(sd * 0.085, 0.215, 0.205), Color("1d1a22"))
		p(bas, "b", Vector3(0.045, 0.03, 0.02), Vector3(sd * 0.15, 0.17, 0.17), ten.lerp(Color("ff8a9a"), 0.35))
	# saç / bere
	var fr_y := 0.215
	if rd.has("bere"):
		p(bas, "s", Vector3(0.25, 0, 0), Vector3(0, fr_y + 0.08, -0.05), rd["bere"], {"sc": Vector3(1.0, 0.72, 1.0)})
		p(bas, "b", Vector3(0.46, 0.045, 0.28), Vector3(0, fr_y + 0.085, 0.045), rd["bere"].darkened(0.15))
		p(bas, "s", Vector3(0.04, 0, 0), Vector3(0, fr_y + 0.24, -0.01), rd["bere"].lightened(0.3))
	else:
		p(bas, "s", Vector3(0.248, 0, 0), Vector3(0, fr_y + 0.09, -0.075), sac, {"sc": Vector3(1.0, 0.72, 1.0)})
		if stil == 0:
			p(bas, "b", Vector3(0.34, 0.06, 0.1), Vector3(0, fr_y + 0.17, 0.15), sac)
		elif stil == 1:
			p(bas, "b", Vector3(0.24, 0.07, 0.1), Vector3(-0.06, fr_y + 0.165, 0.16), sac, {"rot": Vector3(0, 0, 8)})
		elif stil == 2:
			p(bas, "b", Vector3(0.40, 0.34, 0.09), Vector3(0, fr_y - 0.08, -0.19), sac)
			p(bas, "b", Vector3(0.06, 0.22, 0.14), Vector3(-0.2, fr_y - 0.0, -0.03), sac)
			p(bas, "b", Vector3(0.06, 0.22, 0.14), Vector3(0.2, fr_y - 0.0, -0.03), sac)
			p(bas, "b", Vector3(0.36, 0.05, 0.1), Vector3(0, fr_y + 0.17, 0.14), sac)
		elif stil == 3:
			p(bas, "s", Vector3(0.085, 0, 0), Vector3(0, fr_y + 0.27, -0.05), sac)
		else:
			p(bas, "s", Vector3(0.265, 0, 0), Vector3(0, fr_y + 0.08, -0.06), sac, {"sc": Vector3(1.0, 0.78, 1.0)})
	if rd.has("gozluk"):
		for sd in [-1.0, 1.0]:
			p(bas, "b", Vector3(0.115, 0.085, 0.012), Vector3(sd * 0.085, 0.215, 0.222), Color("20242c"))
			p(bas, "b", Vector3(0.085, 0.055, 0.014), Vector3(sd * 0.085, 0.215, 0.223), Color("b9e0f0"), {"glow": 0.4})
		p(bas, "b", Vector3(0.04, 0.012, 0.012), Vector3(0, 0.225, 0.222), Color("20242c"))
	if fable:   # yuvarlak altın çerçeveli gözlük: dış halka + açık cam (180x270'te seçilebilsin diye büyük)
		for sd in [-1.0, 1.0]:
			p(bas, "c", Vector3(0.088, 0.014, 0), Vector3(sd * 0.092, 0.215, 0.228), DIREKTOR_ALTIN, {"rot": Vector3(90, 0, 0)})
			p(bas, "c", Vector3(0.064, 0.014, 0), Vector3(sd * 0.092, 0.215, 0.235), Color("dff0ff"), {"rot": Vector3(90, 0, 0), "glow": 0.5})
		p(bas, "b", Vector3(0.03, 0.014, 0.014), Vector3(0, 0.225, 0.232), DIREKTOR_ALTIN)
	if not ps.is_empty():
		var pr_ak: Color = ps["renk"]
		var pr_ik: Color = ps["ikincil"]
		match String(ps.get("aksesuar", "")):
			"vizor":   # Antigravity / Gemini: parlayan mavi vizör + kulaklık düğmesi
				if not fable:
					p(bas, "b", Vector3(0.36, 0.055, 0.03), Vector3(0, fr_y + 0.02, 0.232), Color(pr_ak.r, pr_ak.g, pr_ak.b, 0.85), {"glow": 0.55})
				p(bas, "b", Vector3(0.04, 0.07, 0.07), Vector3(0.24, fr_y, 0.02), pr_ak, {"glow": 0.4})
			"sapka":   # Codex: zümrüt yeşili şapka (bere yoksa)
				if not rd.has("bere"):
					p(bas, "s", Vector3(0.255, 0, 0), Vector3(0, fr_y + 0.10, -0.02), pr_ik, {"sc": Vector3(1.0, 0.68, 1.0)})
					p(bas, "b", Vector3(0.34, 0.035, 0.16), Vector3(0, fr_y + 0.12, 0.21), pr_ak)
			"kulaklik":   # OpenCode: mor stüdyo kulaklığı
				p(bas, "b", Vector3(0.50, 0.045, 0.06), Vector3(0, fr_y + 0.245, -0.02), pr_ik)
				for sd in [-1.0, 1.0]:
					p(bas, "b", Vector3(0.04, 0.18, 0.05), Vector3(sd * 0.245, fr_y + 0.14, -0.02), pr_ik)
					p(bas, "c", Vector3(0.075, 0.055, 0), Vector3(sd * 0.255, fr_y + 0.01, 0.0), pr_ak, {"rot": Vector3(0, 0, 90), "glow": 0.3})
			"yaka":   # Claude Code: sıcak mercan fular/yaka rozeti ve kol bandı
				if not fable:
					p(ust, "b", Vector3(0.16, 0.045, 0.14), Vector3(0, 0.295, 0.02), pr_ak, {"glow": 0.2})
					p(ust, "b", Vector3(0.055, 0.16, 0.014), Vector3(-0.075, 0.175, 0.106), pr_ak, {"glow": 0.25})

	root.set_meta("p", {"ust": ust, "bas": bas, "hip": parca["hip"], "knee": parca["knee"], "sh": parca["sh"], "el": parca["el"], "hand": parca["el_hand"], "bacak_y": 0.30})
	root.set_meta("poz", poz)
	root.set_meta("model", model)
	_poz(root, poz)
	return root

static func _otur(k: Dictionary, hy: float) -> void:
	for h in k["hip"]:
		h.position.y = hy
		h.rotation_degrees.x = -90
	for kn in k["knee"]:
		kn.rotation_degrees.x = 90
	k["ust"].position.y = hy

static func _kupa(hand: Node3D, aci: float) -> void:
	var m := grup(hand)
	m.rotation_degrees.x = -aci
	p(m, "c", Vector3(0.036, 0.07, 0), Vector3(0, 0.03, 0.035), Color("f4f6fa"))
	p(m, "c", Vector3(0.03, 0.01, 0), Vector3(0, 0.067, 0.035), Color("5a3a28"))
	p(m, "b", Vector3(0.012, 0.04, 0.03), Vector3(0.04, 0.03, 0.035), Color("f4f6fa"))

static func _poz(root: Node3D, poz: String) -> void:
	var k: Dictionary = root.get_meta("p")
	var sh: Array = k["sh"]
	var el: Array = k["el"]
	var ust: Node3D = k["ust"]
	var bas: Node3D = k["bas"]
	match poz:
		"otur_yaz":
			_otur(k, 0.17)
			for i in 2:
				sh[i].rotation_degrees.x = -55
				el[i].rotation_degrees.x = -35
			bas.rotation_degrees.x = 2
		"yaslan":
			_otur(k, 0.17)
			ust.rotation_degrees.x = -14
			bas.rotation_degrees.x = 10
			for i in 2:
				sh[i].rotation_degrees.x = -12
				el[i].rotation_degrees.x = -62
		"kanepe_kupa":
			_otur(k, 0.17)
			ust.rotation_degrees.x = -10
			bas.rotation_degrees.x = 6
			sh[0].rotation_degrees.x = -12
			el[0].rotation_degrees.x = -62
			sh[1].rotation_degrees.x = -40
			el[1].rotation_degrees.x = -105
			_kupa(k["hand"][1], 40 + 145 + 10)
		"uyukla":
			_otur(k, 0.17)
			ust.rotation_degrees.x = 20
			bas.rotation_degrees.x = 42
			for i in 2:
				sh[i].rotation_degrees.x = -50
				el[i].rotation_degrees.x = -40
		"ayakta_izle":
			for i in 2:
				sh[i].rotation_degrees.x = -28
				el[i].rotation_degrees.x = -105
			sh[0].rotation_degrees.z = -6
			sh[1].rotation_degrees.z = 6
			bas.rotation_degrees.y = 12
		"ayakta_kupa":
			sh[0].rotation_degrees.z = -4
			sh[1].rotation_degrees.x = -38
			el[1].rotation_degrees.x = -100
			_kupa(k["hand"][1], 138)
		_:
			sh[0].rotation_degrees.z = -4
			sh[1].rotation_degrees.z = 4

## 10 fps adımlı animasyon: n kare numarası.
static func kare(root: Node3D, n: int) -> void:
	if not root.has_meta("p"):
		return
	var k: Dictionary = root.get_meta("p")
	var poz: String = root.get_meta("poz")
	var sh: Array = k["sh"]
	var el: Array = k["el"]
	if poz == "otur_yaz":
		var a := (n % 4) < 2
		sh[0].rotation_degrees.x = -55 + (4 if a else -3)
		sh[1].rotation_degrees.x = -55 + (-3 if a else 4)
		el[0].rotation_degrees.x = -35 + (6 if a else -4)
		el[1].rotation_degrees.x = -35 + (-4 if a else 6)
		k["bas"].rotation_degrees.x = 8 + (2 if (n / 7) % 2 == 0 else 0)
	elif poz == "uyukla":
		k["bas"].rotation_degrees.x = 42 + (4 if (n / 6) % 2 == 0 else 0)
		k["ust"].rotation_degrees.x = 20 + (1.5 if (n / 6) % 2 == 0 else 0)

## v8: yavaş nefes (gövde boyu %2,5 oynar); sakin ofiste kanepe/kahve başındakiler için.
static func nefes(root: Node3D, n: int) -> void:
	if not root.has_meta("p"):
		return
	var ust: Node3D = (root.get_meta("p") as Dictionary)["ust"]
	ust.scale = Vector3(1.0, 1.025 if (n / 3) % 2 == 0 else 1.0, 1.0)

# ---------------------------------------------------------------- MOBİLYA
const OAK := Color("c9a577")
const BEYAZ := Color("f3f4f7")
const METAL := Color("9aa3b0")

static func sandalye(renk: Color = GRAFIT) -> Node3D:
	var n := Node3D.new()
	p(n, "c", Vector3(0.16, 0.02, 0), Vector3(0, 0.012, 0), Color("22262f"))
	p(n, "c", Vector3(0.022, 0.09, 0), Vector3(0, 0.06, 0), METAL)
	p(n, "b", Vector3(0.32, 0.045, 0.32), Vector3(0, 0.105, 0), renk)
	p(n, "b", Vector3(0.29, 0.26, 0.04), Vector3(0, 0.26, -0.17), renk.lightened(0.06))
	return n

static func _monitor(par: Node3D, pos: Vector3, rot_y: float, w: float = 0.36, h: float = 0.21, ekran: Color = Color("7ec8ff")) -> MeshInstance3D:
	var m := grup(par, pos, rot_y)
	p(m, "b", Vector3(0.13, 0.012, 0.09), Vector3(0, 0.006, 0), Color("2a2e38"))
	p(m, "b", Vector3(0.028, 0.09, 0.02), Vector3(0, 0.05, 0.0), Color("2a2e38"))
	p(m, "b", Vector3(w, h, 0.022), Vector3(0, 0.09 + h / 2.0, 0.0), Color("22262f"))
	var sc := p(m, "b", Vector3(w - 0.03, h - 0.03, 0.006), Vector3(0, 0.09 + h / 2.0, -0.012), ekran, {"glow": 1.0, "ad": "ekran"})
	return sc

## Masa + sandalye + rolüne göre ekipman. Kullanıcı -Z'de (z=-0.36) oturur. meta "ekranlar": MeshInstance3D listesi.
static func masa_takimi(rol: String = "uygulayici", genis: float = 1.05, provider: String = "") -> Node3D:
	var n := Node3D.new()
	n.name = "Masa"
	var ekranlar: Array = []
	var h := 0.32
	p(n, "b", Vector3(genis, 0.03, 0.52), Vector3(0, h - 0.015, 0), BEYAZ)
	if PROVIDER_STIL.has(provider):
		var prc: Color = PROVIDER_STIL[provider]["renk"]
		p(n, "b", Vector3(genis * 0.42, 0.022, 0.018), Vector3(0, h - 0.015, 0.264), prc, {"glow": 0.65})
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			p(n, "b", Vector3(0.03, h - 0.03, 0.03), Vector3(sx * (genis / 2.0 - 0.05), (h - 0.03) / 2.0, sz * 0.2), METAL)
	var top := h
	match rol:
		"mudur":
			ekranlar.append(_monitor(n, Vector3(-0.2, top, 0.1), 0))
			ekranlar.append(_monitor(n, Vector3(0.2, top, 0.1), 0))
			p(n, "c", Vector3(0.032, 0.065, 0), Vector3(0.42, top + 0.033, -0.05), Color("c5303a"))
			p(n, "b", Vector3(0.2, 0.008, 0.07), Vector3(0, top + 0.004, -0.12), Color("2a2e38"))
		"kidemli":
			ekranlar.append(_monitor(n, Vector3(0, top, 0.12), 0))
			ekranlar.append(_monitor(n, Vector3(-0.36, top, 0.07), -22))
			ekranlar.append(_monitor(n, Vector3(0.36, top, 0.07), 22))
			p(n, "b", Vector3(0.2, 0.008, 0.07), Vector3(0, top + 0.004, -0.12), Color("2a2e38"))
		"uygulayici":
			_laptop(n, Vector3(-0.27, top, -0.04))
			ekranlar.append(_monitor(n, Vector3(0.22, top, 0.12), -8))
		"asset-ustasi":
			ekranlar.append(_monitor(n, Vector3(0, top, 0.14), 0))
			p(n, "b", Vector3(0.12, 0.07, 0.006), Vector3(0, top + 0.19, -0.016), Color("e8a95b"), {"glow": 1.0})
			p(n, "b", Vector3(0.22, 0.012, 0.15), Vector3(0.28, top + 0.006, -0.1), Color("1e2128"), {"rot": Vector3(0, -12, 0)})
			p(n, "b", Vector3(0.16, 0.002, 0.10), Vector3(0.28, top + 0.013, -0.1), Color("5c6578"), {"rot": Vector3(0, -12, 0)})
		"test-kosucu":
			ekranlar.append(_monitor(n, Vector3(0, top, 0.14), 0))
			p(n, "c", Vector3(0.03, 0.05, 0), Vector3(0.37, top + 0.025, 0.12), Color("ff4d4d"), {"glow": 0.9})
			p(n, "c", Vector3(0.03, 0.05, 0), Vector3(0.37, top + 0.025, 0.2), Color("4dff7a"), {"glow": 0.9})
			p(n, "c", Vector3(0.035, 0.015, 0), Vector3(-0.38, top + 0.008, -0.1), Color("f4f6fa"))
		"tarayici":
			ekranlar.append(_monitor(n, Vector3(0, top, 0.14), 0, 0.3, 0.18))
			p(n, "b", Vector3(0.14, 0.03, 0.18), Vector3(0.36, top + 0.015, 0.0), Color("e9d9b0"))
			p(n, "b", Vector3(0.14, 0.03, 0.18), Vector3(0.36, top + 0.045, 0.0), Color("c9b98e"), {"rot": Vector3(0, 8, 0)})
			p(n, "b", Vector3(0.13, 0.03, 0.17), Vector3(0.36, top + 0.075, 0.0), Color("f4eed8"), {"rot": Vector3(0, -6, 0)})
		_:
			_laptop(n, Vector3(0, top, -0.02))
			p(n, "b", Vector3(0.1, 0.012, 0.14), Vector3(0.36, top + 0.006, 0.05), Color("f4eed8"))
	n.set_meta("ekranlar", ekranlar)
	var ch := sandalye()
	ch.position = Vector3(0, 0, -0.36)
	n.add_child(ch)
	return n

## v10.1b: direktör masası. Müdür masasından %40 geniş, koyu ahşap; yüksek sırtlı mor koltuk, masa lambası, ön panelde altın isim levhası.
## Kullanıcı yine -Z'de (z=-0.36) oturur; meta "ekranlar" masa_takimi ile aynı. Düğüm adı "DirektorMasasi".
static func direktor_masasi(gece: bool = false) -> Node3D:
	var genis := 1.15 * 1.4
	var n := masa_takimi("mudur", genis)
	n.name = "DirektorMasasi"
	var ahsap := Color("4a3022")
	(n.get_child(0) as MeshInstance3D).material_override = mat(ahsap)   # masa tablası (BEYAZ) -> koyu ahşap
	var ekr: Array = n.get_meta("ekranlar")   # monitörler yanlara: oturan direktörün gövdesi/kravatı görünsün
	for ei in ekr.size():
		var mg := (ekr[ei] as Node).get_parent() as Node3D
		mg.position.x = -0.46 if ei == 0 else 0.46
		mg.rotation_degrees.y = 14.0 if ei == 0 else -14.0
	var eski_sandalye: Node = n.get_child(n.get_child_count() - 1)
	n.remove_child(eski_sandalye)
	eski_sandalye.free()
	p(n, "b", Vector3(genis - 0.08, 0.2, 0.025), Vector3(0, 0.2, 0.235), ahsap.darkened(0.15))   # ön panel
	p(n, "b", Vector3(0.34, 0.06, 0.012), Vector3(0, 0.2, 0.2535), DIREKTOR_ALTIN)               # altın isim levhası
	p(n, "b", Vector3(0.26, 0.022, 0.014), Vector3(0, 0.2, 0.2545), Color("7a5a14"))
	# masa lambası (sağ köşe)
	p(n, "c", Vector3(0.05, 0.014, 0), Vector3(0.72, 0.34, 0.02), Color("2a2e38"))
	p(n, "c", Vector3(0.012, 0.22, 0), Vector3(0.72, 0.44, 0.02), Color("2a2e38"))
	p(n, "s", Vector3(0.075, 0, 0), Vector3(0.72, 0.58, 0.02), Color("ffe08a") if not gece else Color("fff0b0"), {"glow": 1.0 if gece else 0.45, "sc": Vector3(1.0, 0.8, 1.0)})
	# yüksek sırtlı mor koltuk
	var ch := Node3D.new()
	ch.name = "DirektorKoltuk"
	p(ch, "c", Vector3(0.17, 0.02, 0), Vector3(0, 0.012, 0), Color("22262f"))
	p(ch, "c", Vector3(0.024, 0.09, 0), Vector3(0, 0.06, 0), METAL)
	p(ch, "b", Vector3(0.38, 0.06, 0.36), Vector3(0, 0.105, 0), DIREKTOR_MOR)
	p(ch, "b", Vector3(0.44, 0.66, 0.06), Vector3(0, 0.44, -0.19), DIREKTOR_MOR.lightened(0.06))
	p(ch, "b", Vector3(0.46, 0.05, 0.075), Vector3(0, 0.79, -0.19), DIREKTOR_ALTIN)
	for sd in [-1.0, 1.0]:
		p(ch, "b", Vector3(0.05, 0.05, 0.3), Vector3(sd * 0.22, 0.2, -0.02), DIREKTOR_MOR.darkened(0.2))
	ch.position = Vector3(0, 0, -0.36)
	n.add_child(ch)
	return n

## v10.1b: noktalar (yerel x/z, eksene paralel parçalar) boyunca ince halı yolluk. Önce koyu kenar, sonra açık iç (köşeler temiz kalsın).
static func hali_yolu(noktalar: Array, genis: float, renk: Color) -> Node3D:
	var n := Node3D.new()
	n.name = "DirektorHali"
	for ic in [false, true]:
		var g := genis - (0.06 if ic else 0.0)
		for i in range(noktalar.size() - 1):
			var a: Vector3 = noktalar[i]
			var b: Vector3 = noktalar[i + 1]
			var orta := (a + b) * 0.5
			var dx := absf(b.x - a.x) + g
			var dz := absf(b.z - a.z) + g
			p(n, "b", Vector3(dx, 0.02 if ic else 0.016, dz), Vector3(orta.x, 0.03 + (0.004 if ic else 0.0), orta.z), renk if ic else renk.darkened(0.3))
	return n

static func ekran_ayarla(masa: Node3D, acik: bool, faz: int = 0) -> void:
	if not masa.has_meta("ekranlar"):
		return
	var i := 0
	for e in masa.get_meta("ekranlar"):
		var c := Color("1b2030")
		if acik:
			c = Color("84cdff") if (faz + i) % 2 == 0 else Color("4fa3ea")
		e.material_override = mat(c, 1.0 if acik else 0.0)
		i += 1

static func _laptop(par: Node3D, pos: Vector3) -> void:
	var l := grup(par, pos)
	p(l, "b", Vector3(0.3, 0.014, 0.2), Vector3(0, 0.007, 0), Color("b8bec9"))
	var hinge := grup(l, Vector3(0, 0.014, 0.1))
	hinge.rotation_degrees.x = 14
	p(hinge, "b", Vector3(0.3, 0.19, 0.012), Vector3(0, 0.095, 0), Color("aab1bd"))
	p(hinge, "b", Vector3(0.27, 0.16, 0.006), Vector3(0, 0.095, -0.008), Color("8fd0ff"), {"glow": 1.0})

static func bitki(boy: float = 0.5, saksi: Color = Color("f0f1f4")) -> Node3D:
	var n := Node3D.new()
	var ph := 0.15 * boy / 0.5
	p(n, "c", Vector3(0.11, ph, 0), Vector3(0, ph / 2.0, 0), saksi)
	p(n, "c", Vector3(0.1, 0.01, 0), Vector3(0, ph + 0.003, 0), Color("4a3426"))
	var zr := [Color("3f9a55"), Color("2f7d46"), Color("57b567")]
	for i in 7:
		var piv := grup(n, Vector3(0, ph, 0), i * 51.4)
		piv.rotation_degrees.x = 0
		var arm := Node3D.new()
		arm.rotation_degrees.x = 16 + (i % 3) * 9
		piv.add_child(arm)
		var uz := boy * (0.5 + 0.12 * (i % 3))
		p(arm, "n", Vector3(0.065, uz, 0), Vector3(0, uz / 2.0, 0), zr[i % 3])
	return n

static func kanepe(w: float = 1.5, renk: Color = Color("4d7f8e")) -> Node3D:
	var n := Node3D.new()
	p(n, "b", Vector3(w, 0.1, 0.52), Vector3(0, 0.06, 0), renk.darkened(0.2))
	for i in 2:
		p(n, "b", Vector3(w / 2.0 - 0.1, 0.06, 0.42), Vector3((-1.0 if i == 0 else 1.0) * w / 4.0, 0.14, 0.04), renk)
	p(n, "b", Vector3(w, 0.32, 0.13), Vector3(0, 0.26, -0.2), renk.darkened(0.08))
	for sx in [-1.0, 1.0]:
		p(n, "b", Vector3(0.12, 0.2, 0.52), Vector3(sx * (w / 2.0 - 0.06), 0.15, 0), renk.darkened(0.12))
	p(n, "b", Vector3(0.18, 0.16, 0.05), Vector3(-w / 2.0 + 0.3, 0.27, -0.1), Color("e9c46a"), {"rot": Vector3(-12, 18, 0)})
	return n

static func kahve_bar(uzun: float = 2.2) -> Node3D:
	var n := Node3D.new()
	p(n, "b", Vector3(uzun, 0.40, 0.40), Vector3(0, 0.20, 0), Color("eef0f4"))
	p(n, "b", Vector3(uzun, 0.2, 0.42), Vector3(0, 0.30, 0.0), Color("3c4658"))
	p(n, "b", Vector3(uzun + 0.05, 0.035, 0.5), Vector3(0, 0.418, 0.0), Color("8a5d3a"))
	# makine
	p(n, "b", Vector3(0.3, 0.2, 0.22), Vector3(-uzun / 2.0 + 0.3, 0.535, -0.06), Color("4a5160"))
	p(n, "b", Vector3(0.3, 0.04, 0.24), Vector3(-uzun / 2.0 + 0.3, 0.655, -0.06), Color("c5cbd6"))
	p(n, "b", Vector3(0.05, 0.03, 0.01), Vector3(-uzun / 2.0 + 0.3, 0.56, 0.06), Color("ff5a4a"), {"glow": 1.0})
	for i in 2:
		p(n, "c", Vector3(0.03, 0.05, 0), Vector3(0.1 + i * 0.2, 0.46, 0.05), Color("f4f6fa"))
	# arka raf
	p(n, "b", Vector3(uzun, 0.5, 0.12), Vector3(0, 0.25, -0.42), Color("d9dde4"))
	p(n, "b", Vector3(uzun, 0.03, 0.2), Vector3(0, 0.58, -0.42), OAK)
	return n

static func tabure() -> Node3D:
	var n := Node3D.new()
	p(n, "c", Vector3(0.1, 0.035, 0), Vector3(0, 0.27, 0), Color("c5303a"))
	p(n, "c", Vector3(0.016, 0.25, 0), Vector3(0, 0.13, 0), METAL)
	p(n, "c", Vector3(0.09, 0.015, 0), Vector3(0, 0.008, 0), METAL)
	return n

static func cam_bolme(uzun: float, boy: float = 0.9, ince_x: bool = true) -> Node3D:
	var n := Node3D.new()
	var tx := uzun if ince_x else 0.03
	var tz := 0.03 if ince_x else uzun
	p(n, "b", Vector3(tx, boy, tz), Vector3(0, boy / 2.0, 0), Color(0.62, 0.89, 0.94, 0.28))
	p(n, "b", Vector3(tx + 0.02 if ince_x else 0.05, 0.04, tz + 0.02 if not ince_x else 0.05), Vector3(0, boy, 0), Color("39414f"))
	p(n, "b", Vector3(tx + 0.02 if ince_x else 0.05, 0.03, tz + 0.02 if not ince_x else 0.05), Vector3(0, 0.015, 0), Color("39414f"))
	var adet := int(uzun / 1.1) + 1
	for i in adet + 1:
		var t := -uzun / 2.0 + uzun * float(i) / adet
		var pos := Vector3(t, boy / 2.0, 0) if ince_x else Vector3(0, boy / 2.0, t)
		p(n, "b", Vector3(0.05, boy, 0.05), pos, Color("39414f"))
	return n

static func toplanti_masasi(uzun: float = 1.7) -> Node3D:
	var n := Node3D.new()
	p(n, "b", Vector3(uzun, 0.035, 0.7), Vector3(0, 0.33, 0), Color("e9d3b0"))
	p(n, "b", Vector3(0.3, 0.3, 0.3), Vector3(0, 0.15, 0), Color("39414f"))
	for i in 3:
		for sd in [-1.0, 1.0]:
			var c := sandalye(Color("3a4a66"))
			c.position = Vector3(-uzun / 2.0 + 0.35 + i * (uzun - 0.7) / 2.0, 0, sd * 0.52)
			c.rotation_degrees.y = 0.0 if sd < 0 else 180.0
			n.add_child(c)
	p(n, "b", Vector3(0.22, 0.01, 0.16), Vector3(0.3, 0.34, 0.1), Color("fafafa"), {"rot": Vector3(0, 14, 0)})
	_laptop(n, Vector3(-0.35, 0.348, -0.1))
	return n

static func asansor_kapisi() -> Node3D:
	var n := Node3D.new()
	p(n, "b", Vector3(0.95, 1.1, 0.06), Vector3(0, 0.55, 0), Color("39414f"))
	p(n, "b", Vector3(0.43, 0.97, 0.04), Vector3(-0.215, 0.5, 0.025), Color("b9c0cc"))
	p(n, "b", Vector3(0.43, 0.97, 0.04), Vector3(0.215, 0.5, 0.025), Color("aab1bd"))
	p(n, "b", Vector3(0.12, 0.05, 0.02), Vector3(0, 1.1, 0.03), Color("5be07a"), {"glow": 1.0})
	p(n, "b", Vector3(0.04, 0.08, 0.02), Vector3(0.58, 0.5, 0.03), Color("f4f6fa"))
	p(n, "b", Vector3(0.03, 0.03, 0.02), Vector3(0.58, 0.52, 0.045), Color("ffd24a"), {"glow": 1.0})
	return n

static func hali(w: float, d: float, renk: Color) -> Node3D:
	var n := Node3D.new()
	p(n, "b", Vector3(w, 0.012, d), Vector3(0, 0.006, 0), renk.darkened(0.12))
	p(n, "b", Vector3(w - 0.18, 0.014, d - 0.18), Vector3(0, 0.007, 0), renk)
	return n

# ---------------------------------------------------------------- GÖKYÜZÜ / ŞEHİR
const GOK_KEY := [
	[0.0, Color("070b1f"), Color("16204a")],
	[5.0, Color("0b1230"), Color("22306a")],
	[7.0, Color("5a86d0"), Color("f2b890")],
	[10.0, Color("4a9be6"), Color("bfe3f7")],
	[16.0, Color("4a9be6"), Color("c6e6f6")],
	[18.5, Color("3f5cab"), Color("f7a35c")],
	[20.0, Color("232a5e"), Color("8a4f7a")],
	[21.5, Color("0b1230"), Color("1d2a58")],
	[24.0, Color("070b1f"), Color("16204a")],
]

static func gece_orani(saat: float) -> float:
	saat = fposmod(saat, 24.0)
	if saat >= 21.5 or saat < 5.0:
		return 1.0
	if saat >= 17.5:
		return clampf((saat - 17.5) / 3.5, 0.0, 1.0)
	if saat < 7.5:
		return clampf((7.5 - saat) / 2.5, 0.0, 1.0)
	return 0.0

static func gok_renkleri(saat: float) -> Array:
	saat = fposmod(saat, 24.0)
	for i in GOK_KEY.size() - 1:
		var a: Array = GOK_KEY[i]
		var b: Array = GOK_KEY[i + 1]
		if saat >= a[0] and saat <= b[0]:
			var t: float = (saat - a[0]) / (b[0] - a[0])
			return [(a[1] as Color).lerp(b[1], t), (a[2] as Color).lerp(b[2], t)]
	return [GOK_KEY[0][1], GOK_KEY[0][2]]

## Kameranın çocuğu olarak -Z'ye yerleştirilecek gökyüzü kuadı.
static func gokyuzu(saat: float, w: float, h: float) -> MeshInstance3D:
	if _sh_gok == null:
		_sh_gok = Shader.new()
		_sh_gok.code = GOK
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = _sh_gok
	var kr := gok_renkleri(saat)
	var g := gece_orani(saat)
	m.set_shader_parameter("ust", kr[0])
	m.set_shader_parameter("ufuk", kr[1])
	m.set_shader_parameter("gece", g)
	m.set_shader_parameter("yildiz", g)
	var gunduz := g < 0.5
	m.set_shader_parameter("cisim_renk", Color("ffe9a0") if gunduz else Color("f2eed8"))
	m.set_shader_parameter("cisim", Vector2(0.80, 0.14) if gunduz else Vector2(0.24, 0.12))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func cephe_mat(renk: Color, sis: Color, sis_orani: float, gece: float, hucre: Vector2, tohum: float) -> ShaderMaterial:
	if _sh_cephe == null:
		_sh_cephe = Shader.new()
		_sh_cephe.code = CEPHE
	var m := ShaderMaterial.new()
	m.shader = _sh_cephe
	m.set_shader_parameter("col", renk)
	m.set_shader_parameter("sis", sis)
	m.set_shader_parameter("sis_orani", sis_orani)
	m.set_shader_parameter("gece", gece)
	m.set_shader_parameter("hucre", hucre)
	m.set_shader_parameter("tohum", tohum)
	return m

## Uzak şehir silueti: x0..x1 arası, z'de dizili düz kutular. Pencereler geceleri yanar.
static func sehir(saat: float, tohum: int, x0: float, x1: float, z: float, hmin: float, hmax: float, hucre: Vector2 = Vector2(0.9, 1.1), derin: float = 3.0) -> Node3D:
	var n := Node3D.new()
	n.name = "Sehir"
	var rng := _rng(tohum)
	var kr := gok_renkleri(saat)
	var g := gece_orani(saat)
	var sis: Color = kr[1]
	var x := x0
	var i := 0
	while x < x1:
		var w := rng.randf_range(1.6, 3.4)
		var h := rng.randf_range(hmin, hmax)
		var d := rng.randf_range(derin * 0.7, derin * 1.3)
		var baz := Color("5f7694").lerp(Color("45566f"), rng.randf())
		baz = baz.lerp(Color("2a3552"), g * 0.6)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, h, d)
		mi.mesh = bm
		mi.material_override = cephe_mat(baz, sis, 0.38 - g * 0.1, g, hucre, float(i) * 1.7 + float(tohum % 13))
		mi.position = Vector3(x + w / 2.0, h / 2.0, z - (i % 3) * 1.2)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
		x += w + rng.randf_range(0.0, 0.5)
		i += 1
	return n

static func sirket_renk(ad: String, _kullanilan: Array = []) -> Color:
	return Yazi.sirket_renk(ad)

# ---------------------------------------------------------------- PLAZA PARÇALARI
const PL_W := 8.0
const PL_D := 4.4
const PL_KAT_H := 2.1
const PL_LOBI_H := 2.4
const PL_BAND := 0.6

