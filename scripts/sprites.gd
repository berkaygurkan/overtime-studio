class_name Sprites
extends RefCounted
## Bütün pixel-art çalışma anında kodla üretilir (Image -> ImageTexture, önbellekli).
## 16 renklik sıcak palet; "." şeffaf.

const PAL := {
	"k": Color("1b1426"), # koyu mor-siyah (çizgi)
	"w": Color("f6edd9"), # krem beyaz
	"s": Color("f4b998"), # ten
	"r": Color("d9453d"), # kırmızı
	"o": Color("f2993a"), # turuncu
	"y": Color("ffd45c"), # sarı
	"g": Color("6cc05b"), # açık yeşil
	"G": Color("2e7d50"), # koyu yeşil
	"b": Color("55a0e6"), # açık mavi
	"B": Color("2f4b8f"), # koyu mavi
	"p": Color("9b66cc"), # mor
	"m": Color("f08ab9"), # pembe
	"n": Color("7b4b36"), # kahve
	"e": Color("b0abc2"), # açık gri
	"E": Color("5d5875"), # koyu gri
	"U": Color("2a2140"), # arayüz paneli
}

static var _cache := {}

static func renk(l: String) -> Color:
	return PAL.get(l, Color.MAGENTA)

# ---------------------------------------------------------------- altyapı
static func _img(rows: Array, outline := false, sub := {}) -> ImageTexture:
	var h := rows.size()
	var w := 0
	for r in rows:
		w = maxi(w, String(r).length())
	var pad := 1 if outline else 0
	var img := Image.create(w + 2 * pad, h + 2 * pad, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var opaque := {}
	for y in h:
		var row: String = rows[y]
		for x in row.length():
			var c := row[x]
			if c == ".":
				continue
			c = sub.get(c, c)
			if not PAL.has(c):
				push_warning("Sprites: bilinmeyen palet harfi '%s'" % c)
				continue
			img.set_pixel(x + pad, y + pad, PAL[c])
			opaque[Vector2i(x + pad, y + pad)] = true
	if outline:
		var k: Color = PAL["k"]
		for y in h + 2:
			for x in w + 2:
				var p := Vector2i(x, y)
				if opaque.has(p):
					continue
				if opaque.has(p + Vector2i(1, 0)) or opaque.has(p + Vector2i(-1, 0)) \
						or opaque.has(p + Vector2i(0, 1)) or opaque.has(p + Vector2i(0, -1)):
					img.set_pixel(x, y, k)
	return ImageTexture.create_from_image(img)

static func _onbellek(key: String, builder: Callable) -> ImageTexture:
	if not _cache.has(key):
		_cache[key] = builder.call()
	return _cache[key]

static func _setc(row: String, i: int, ch: String) -> String:
	return row.substr(0, i) + ch + row.substr(i + 1)

# ---------------------------------------------------------------- karakterler
const BASE := [
	"...HHHHHH...",
	"..HHHHHHHH..",
	"..HssssssH..",
	"..HskssksH..",
	"..HsmssmsH..",
	"...ssssss...",
	"..CCCCCCCC..",
	".DCCCCCCCCD.",
	".DCCCCCCCCD.",
	".sCCCCCCCCs.",
	"..CCCCCCCC..",
	"..TTTTTTTT..",
	"..TTT..TTT..",
	"..TTT..TTT..",
	"..TTT..TTT..",
	"..kkk..kkk..",
]

# rol -> {sub: yer tutucu -> palet, rows: satır no -> yeni satır, cut: çıkarılacak satırlar (minik)}
const ROLES := {
	"mudur": {
		"sub": {"H": "n", "C": "B", "D": "B", "T": "E"},
		"rows": {
			6: "..BBBwwBBB..", 7: ".BBBBrrBBBB.", 8: ".BBBBrrBBBB.",
			9: ".sBBBrrBBBs.", 10: "..BBBrrBBB..",
		},
	},
	"kidemli": {
		"sub": {"H": "e", "C": "G", "D": "G", "T": "E"},
		"rows": {
			6: "..GGGwwGGG..", 7: ".GGGGwwGGGG.", 8: ".GGGGwwGGGG.",
			9: ".sGGGwwGGGs.", 10: "..GGGwwGGG..",
		},
	},
	"uygulayici": {
		"sub": {"H": "n", "C": "o", "D": "o", "T": "B"},
		"rows": {
			0: "...EEEEEE...", 1: ".EHHHHHHHHE.", 2: ".EHssssssHE.", 3: ".EHskssksHE.",
			6: "..ooEooEoo..",
		},
	},
	"asset-ustasi": {
		"sub": {"H": "n", "C": "b", "D": "b", "T": "E"},
		"rows": {0: "...mmmmmm...", 1: "..wwwwwwww.."},
	},
	"test-kosucu": {
		"sub": {"H": "n", "C": "r", "D": "r", "T": "B"},
		"rows": {0: "...yyyyyy...", 1: ".yyyyyyyyyy.", 8: ".DwwwwwwwwD."},
	},
	"tarayici": {
		"sub": {"H": "n", "C": "g", "D": "g", "T": "E"},
		"rows": {3: "..HEkEEkEH.."},
		"cut": [8, 9],
	},
	"serbest": {
		"sub": {"H": "n", "C": "p", "D": "p", "T": "B"},
		"rows": {
			6: "..pnppppnp..", 7: "oDpnppppnpDo", 8: "oDpnppppnpDo",
			9: ".spnppppnps.", 10: "o.pnppppnp.o",
		},
	},
}

const TYPE_ROL := {
	"kidemli": "kidemli", "uygulayici": "uygulayici", "asset-ustasi": "asset-ustasi",
	"test-kosucu": "test-kosucu", "tarayici": "tarayici", "mudur": "mudur",
	"build": "uygulayici", "general": "serbest", "explore": "tarayici",
	"worker": "uygulayici", "research": "tarayici", "reader": "tarayici", "browser": "tarayici",
}
const TYPE_UNVAN := {
	"kidemli": "Kıdemli Mühendis",   # dil: yok
	"uygulayici": "Geliştirici",   # dil: yok
	"asset-ustasi": "Görsel Sanatçı",   # dil: yok
	"test-kosucu": "Test Uzmanı",   # dil: yok
	"tarayici": "Stajyer",   # dil: yok
	"general-purpose": "Araştırmacı",   # dil: yok
	"Explore": "Araştırmacı",   # dil: yok
	"Plan": "Araştırmacı",   # dil: yok
	"web-fetch": "Araştırmacı",   # dil: yok
	"claude-code-guide": "Araştırmacı",   # dil: yok
	"build": "Geliştirici",   # dil: yok
	"general": "Araştırmacı",   # dil: yok
	"explore": "Araştırmacı",   # dil: yok
	"research": "Araştırmacı",   # dil: yok
	"reader": "Araştırmacı",   # dil: yok
	"worker": "Geliştirici",   # dil: yok
	"browser": "Stajyer",   # dil: yok
	"mudur": "Müdür",   # dil: yok
}

static func rol_of(agent_type: String) -> String:
	if TYPE_ROL.has(agent_type):
		return String(TYPE_ROL[agent_type])
	var k := agent_type.to_lower()
	if "test" in k or "qa" in k or "verify" in k:
		return "test-kosucu"
	if "research" in k or "scout" in k or "reader" in k or "explore" in k or "browser" in k or "search" in k:
		return "tarayici"
	if "asset" in k or "design" in k or "visual" in k or "image" in k or "art" in k:
		return "asset-ustasi"
	if "architect" in k or "plan" in k or "lead" in k or "review" in k or "senior" in k:
		return "kidemli"
	if "work" in k or "code" in k or "build" in k or "dev" in k or "fix" in k:
		return "uygulayici"
	return "serbest"

static func unvan(agent_type: String) -> String:
	if TYPE_UNVAN.has(agent_type):
		return Dil.t(String(TYPE_UNVAN[agent_type]))
	if agent_type.strip_edges() != "" and agent_type != "serbest":
		return agent_type
	return Dil.t("Araştırmacı")   # dil: yok

static func _role_rows(role: String) -> Array:
	var def: Dictionary = ROLES[role]
	var rows: Array = BASE.duplicate()
	var over: Dictionary = def.get("rows", {})
	for i in over:
		rows[i] = over[i]
	return rows

static func _breath(rows: Array) -> Array:
	var r: Array = ["............"]
	r.append_array(rows.slice(0, 11))
	r.append_array(rows.slice(12, 16))
	return r

static func _typing(rows: Array, a: bool) -> Array:
	var r := rows.duplicate()
	var row9: String = r[9]
	row9 = _setc(row9, 1, ".")
	row9 = _setc(row9, 10, ".")
	if a:
		row9 = _setc(_setc(row9, 3, "s"), 8, "s")
	else:
		row9 = _setc(_setc(row9, 4, "s"), 7, "s")
	r[9] = row9
	return r

static func _sleep(rows: Array) -> Array:
	var r := rows.duplicate()
	r[3] = String(r[3]).replace("k", "s")
	r[4] = _setc(_setc(r[4], 4, "k"), 7, "k")
	var out: Array = ["............", "............"]
	out.append_array(r.slice(0, 10))
	out.append_array(r.slice(12, 16))
	return out

static func _cut(rows: Array, cut: Array) -> Array:
	var out: Array = []
	for i in rows.size():
		if not cut.has(i):
			out.append(rows[i])
	for i in cut.size():
		out.push_front("............")
	return out

## anim: "yaz" (2 kare), "bos" (2 kare), "uyu" (1 kare). Boyut 14x18 (kontur dahil).
static func karakter(role: String, anim: String, frame: int) -> ImageTexture:
	if not ROLES.has(role):
		role = "serbest"
	var n := 1 if anim == "uyu" else 2
	var f := posmod(frame, n)
	var key := "ch|%s|%s|%d" % [role, anim, f]
	if _cache.has(key):
		return _cache[key]
	var def: Dictionary = ROLES[role]
	var rows := _role_rows(role)
	match anim:
		"yaz":
			rows = _typing(rows, f == 0)
		"uyu":
			rows = _sleep(rows)
		_:
			if f == 1:
				rows = _breath(rows)
	if def.has("cut"):
		rows = _cut(rows, def["cut"])
	_cache[key] = _img(rows, true, def["sub"])
	return _cache[key]

# ---------------------------------------------------------------- masa / monitör
static func masa() -> ImageTexture:
	return _onbellek("masa", func():
		var rows: Array = []
		var w := 26
		rows.append("k".repeat(w))
		rows.append("o".repeat(w))
		rows.append("o".repeat(w))
		for i in 3:
			rows.append("n".repeat(w))
		rows.append("k".repeat(w))
		# ön panelde çekmece çizgisi
		rows[4] = "n".repeat(8) + "k" + "n".repeat(8) + "k" + "n".repeat(8)
		return _img(rows))

## mod: "yaz" (satırlar yanıp söner), "acik", "kapali". Boyut 9x9.
static func monitor(mod: String, frame: int) -> ImageTexture:
	var f := posmod(frame, 3) if mod == "yaz" else 0
	var key := "mon|%s|%d" % [mod, f]
	return _onbellek(key, func():
		var lines := ["B", "B", "B", "B", "B"]
		if mod == "yaz":
			var pats := [
				["g", "w", "B", "g", "B"],
				["B", "g", "g", "w", "g"],
				["g", "B", "w", "B", "g"],
			]
			lines = pats[f]
		elif mod == "acik":
			lines = ["B", "w", "B", "w", "B"]
		var rows: Array = ["kkkkkkkkk"]
		for i in 5:
			var l: String = lines[i]
			var inner := "E".repeat(7)
			if mod != "kapali":
				inner = "B".repeat(7) if l == "B" else "B" + l.repeat(4) + "BB"
			rows.append("k" + inner + "k")
		rows.append("kkkkkkkkk")
		rows.append("..kEEEk..")
		rows.append(".kEEEEEk.")
		return _img(rows))

static func kupa() -> ImageTexture:
	return _onbellek("kupa", func():
		return _img([
			"kkkkk.",
			"knnnkk",
			"knnnk.k",
			"knnnkk.",
			".kkk..",
		].map(func(s): return s.rpad(7, "."))))

static func unlem() -> ImageTexture:
	return _onbellek("unlem", func():
		return _img([
			".kkkkk.",
			"kyyryyk",
			"kyyryyk",
			"kyyryyk",
			"kyyyyyk",
			"kyyryyk",
			".kkkkk.",
			"..kyk..",
			"...k...",
		]))

static func uc_nokta() -> ImageTexture:
	return _onbellek("ucnokta", func():
		return _img([
			".kkkkkkk.",
			"kwwwwwwwk",
			"kwkwkwkwk",
			"kwwwwwwwk",
			".kkkkkkk.",
			"...kwk...",
			"....k....",
		]))

static func z() -> ImageTexture:
	return _onbellek("z", func():
		return _img(["bbbb", "..b.", ".b..", "bbbb"]))

# ---------------------------------------------------------------- ikonlar 7x7
static func arac_ikonu(tool: String) -> ImageTexture:
	var kind := "disli"
	if tool in ["Grep", "Glob", "Read", "Explore", "LS", "NotebookRead"]:
		kind = "buyutec"
	elif tool == "Bash" or tool == "PowerShell":
		kind = "terminal"
	elif tool in ["WebSearch", "WebFetch"]:
		kind = "dunya"
	elif tool in ["Edit", "Write", "MultiEdit", "NotebookEdit"]:
		kind = "kalem"
	elif tool.begins_with("mcp__blender"):
		kind = "kup"
	return _onbellek("ikon|" + kind, func():
		var rows: Array
		if kind == "buyutec":
			rows = [".www...", "w...w..", "w...w..", "w...w..", ".wwwy..", ".....y.", "......y"]
		elif kind == "terminal":
			rows = ["wwwwwww", "wEEEEEw", "wgEEEEw", "wEgEEEw", "wgEggEw", "wEEEEEw", "wwwwwww"]
		elif kind == "dunya":
			rows = ["..bbb..", ".bggbb.", "bgggbbb", "bbgbbgb", "bbbbggb", ".bbbgb.", "..bbb.."]
		elif kind == "kalem":
			rows = ["....rr.", "...yyr.", "..yyy..", ".yyy...", ".yy....", "wy.....", "w......"]
		elif kind == "kup":
			rows = ["...y...", "..yyy..", ".yyyyy.", "oooynnn", "oooynnn", ".ooynn.", "..oyn.."]
		else:
			rows = ["...w...", ".wwwww.", ".ww.ww.", "www.www", ".ww.ww.", ".wwwww.", "...w..."]
		return _img(rows))

static func model_rozeti(model: String) -> ImageTexture:
	var m := model.to_lower()
	var tag := "?"
	var col := "e"
	if m == "opus":
		tag = "O"
		col = "y"
	elif m == "sonnet":
		tag = "S"
		col = "w"
	elif m == "haiku":
		tag = "H"
		col = "o"
	elif m == "fable":
		tag = "F"
		col = "p"
	return _onbellek("rozet|" + tag, func():
		var glyphs := {
			"O": ["kkk", "k.k", "k.k", "k.k", "kkk"],
			"S": ["kkk", "k..", "kkk", "..k", "kkk"],
			"H": ["k.k", "k.k", "kkk", "k.k", "k.k"],
			"F": ["kkk", "k..", "kk.", "k..", "k.."],
			"?": ["kkk", "..k", ".k.", "...", ".k."],
		}
		var glyph: Array = glyphs[tag]
		var rows: Array = []
		for y in 7:
			var row := ""
			for x in 7:
				var corner := (x == 0 or x == 6) and (y == 0 or y == 6)
				row += "." if corner else col
			rows.append(row)
		for gy in 5:
			var r: String = rows[gy + 1]
			for gx in 3:
				if glyph[gy][gx] == "k":
					r = _setc(r, gx + 2, "k")
			rows[gy + 1] = r
		return _img(rows))

# ---------------------------------------------------------------- plan işaretleri 5x5
static func tik() -> ImageTexture:
	return _onbellek("tik", func(): return _img(["....g", "...g.", "g.g..", ".g...", "....."]))

static func oynat() -> ImageTexture:
	return _onbellek("oynat", func(): return _img(["y....", "yy...", "yyy..", "yy...", "y...."]))

static func nokta() -> ImageTexture:
	return _onbellek("nokta", func(): return _img([".....", ".....", "..e..", ".....", "....."]))

# ---------------------------------------------------------------- bina parçaları
static func zemin() -> ImageTexture:
	return _onbellek("zemin", func():
		return _img([
			"nnnnnnnn",
			"oooooooo",
			"ooooooo.",
			"ooonoooo",
			"oooooooo",
			"kkkkkkkk",
		].map(func(s): return s.replace(".", "o"))))

static func duvar() -> ImageTexture:
	return _onbellek("duvar", func():
		return _img([
			"wwwwwwww",
			"wwwwwwww",
			"wwywwwww",
			"wwwwwwww",
			"wwwwwwww",
			"wwwwwywe".replace("e", "w"),
			"wwwwwwww",
			"wwwwwwww",
		]))

static func pencere(gece: bool) -> ImageTexture:
	return _onbellek("pencere|%s" % gece, func():
		var s := "B" if gece else "b"
		var rows: Array = [
			"kkkkkkkkkkkk",
			"kwwwwwwwwwwk",
		]
		for i in 5:
			rows.append("kw" + s.repeat(3) + "ww" + s.repeat(3) + "wk")
		rows.append("kwwwwwwwwwwk")
		for i in 4:
			rows.append("kw" + s.repeat(3) + "ww" + s.repeat(3) + "wk")
		rows.append("kwwwwwwwwwwk")
		rows.append(".eeeeeeeeee.")
		if gece:
			rows[3] = _setc(rows[3], 3, "y")
			rows[9] = _setc(rows[9], 8, "y")
		else:
			rows[3] = _setc(_setc(rows[3], 3, "w"), 4, "w")
		return _img(rows))

static func bitki() -> ImageTexture:
	return _onbellek("bitki", func():
		return _img([
			"..g..g..",
			".gGg.gG.",
			".gGggGg.",
			"..gGGg..",
			"...GG...",
			"...G....",
			"...G....",
			".kkkkkk.",
			".krrrrk.",
			".krrrrk.",
			"..krrk..",
			"..kkkk..",
		]))

static func asansor() -> ImageTexture:
	return _onbellek("asansor", func():
		var rows: Array = ["kkkkkkkkkk", "kEEEyyEEEk", "kkkkkkkkkk"]
		for i in 17:
			rows.append("keeekkeeek")
		rows.append("kkkkkkkkkk")
		return _img(rows))

## Çatı / kat tabelası: kenarlıklı düz panel (köşeler yuvarlak).
static func tabela(w: int, h: int, col: String) -> ImageTexture:
	return _onbellek("tabela|%d|%d|%s" % [w, h, col], func():
		var rows: Array = []
		for y in h:
			var row := ""
			for x in w:
				var edge := x == 0 or y == 0 or x == w - 1 or y == h - 1
				var corner := (x == 0 or x == w - 1) and (y == 0 or y == h - 1)
				row += "." if corner else ("k" if edge else col)
			rows.append(row)
		return _img(rows))
