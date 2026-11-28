class_name PlazaP
extends RefCounted
## Plaza (v3) 3B parçaları: taban adası, ön cephe kesit katlar, lobi, çatı. Yazı yok (yazılar 2B katmanda).
## Düzen: bina merkezi orijin; ön yüz +Z. Kat tabanı y=0, kat yüksekliği KH.

const PW := 8.6
const PD := 3.0
const KH := 2.7
const LH := 2.7
const SLAB := 0.16
const FASCIA := 0.5
const KISI_OLCEK := 1.35

## Taban adası: kaldırım, çim, ağaçlar, sokak lambası, bank, saksılar, beton kesit kenar.
static func ada(gece: float) -> Node3D:
	var n := Node3D.new()
	n.name = "Ada"
	var P := Modeller
	var aw := PW + 2.2
	var ad := PD + 3.0
	var cz := 0.9
	P.p(n, "b", Vector3(aw - 1.8, 0.9, ad - 2.4), Vector3(0, -2.0, cz), Color("6e5a4c"))
	P.p(n, "b", Vector3(aw - 1.2, 0.18, ad - 1.8), Vector3(0, -1.46, cz), Color("57483c"))
	P.p(n, "b", Vector3(aw, 1.05, ad), Vector3(0, -0.62, cz), Color("b4bac6"))
	P.p(n, "b", Vector3(aw + 0.22, 0.1, ad + 0.22), Vector3(0, -0.05, cz), Color("e6e9ef"))
	P.p(n, "b", Vector3(aw, 0.03, ad), Vector3(0, 0.015, cz), Color("d9dce4"), {"tile": 0.85})
	# çim şeritleri
	P.p(n, "b", Vector3(2.4, 0.05, 1.5), Vector3(-aw / 2.0 + 1.5, 0.03, cz + ad / 2.0 - 1.1), Color("6cb36b"))
	P.p(n, "b", Vector3(2.4, 0.05, 1.5), Vector3(aw / 2.0 - 1.5, 0.03, cz + ad / 2.0 - 1.1), Color("6cb36b"))
	P.p(n, "b", Vector3(aw - 0.6, 0.05, 0.7), Vector3(0, 0.03, cz - ad / 2.0 + 0.5), Color("6cb36b"))
	# yürüyüş yolu (girişten öne)
	P.p(n, "b", Vector3(1.5, 0.04, 2.0), Vector3(0, 0.04, PD / 2.0 + 1.0), Color("f1f2f6"))
	# ağaçlar
	for sx in [-1.0, 1.0]:
		var a := _agac(1.0 if sx < 0 else 0.85)
		a.position = Vector3(sx * (aw / 2.0 - 1.4), 0.05, cz + ad / 2.0 - 1.15)
		n.add_child(a)
	# bank
	var bank := P.grup(n, Vector3(-2.3, 0.05, PD / 2.0 + 1.9), 0.0)
	P.p(bank, "b", Vector3(1.2, 0.07, 0.38), Vector3(0, 0.34, 0), Color("b98a55"))
	P.p(bank, "b", Vector3(1.2, 0.3, 0.06), Vector3(0, 0.55, -0.18), Color("a8794a"))
	for sx in [-0.5, 0.5]:
		P.p(bank, "b", Vector3(0.06, 0.32, 0.32), Vector3(sx, 0.16, 0), Color("39414f"))
	# sokak lambası
	var lamba := P.grup(n, Vector3(aw / 2.0 - 0.6, 0.05, PD / 2.0 + 1.5))
	P.p(lamba, "c", Vector3(0.05, 2.5, 0), Vector3(0, 1.25, 0), Color("3a4252"))
	P.p(lamba, "b", Vector3(0.5, 0.06, 0.1), Vector3(-0.2, 2.5, 0), Color("3a4252"))
	var lamba_bas := P.p(lamba, "b", Vector3(0.26, 0.1, 0.18), Vector3(-0.42, 2.46, 0), Color("fff1b0") if gece > 0.3 else Color("c9ced8"), {"glow": 1.0 if gece > 0.3 else 0.0, "ad": "lamba"})
	lamba.set_meta("bas", lamba_bas)
	if gece > 0.3:
		P.p(lamba, "n", Vector3(0.7, 2.3, 0), Vector3(-0.42, 1.28, 0), Color(1.0, 0.92, 0.55, 0.16), {"glow": 1.0, "rot": Vector3(180, 0, 0)})
		P.p(n, "c", Vector3(0.75, 0.01, 0), Vector3(aw / 2.0 - 1.02, 0.045, PD / 2.0 + 1.5), Color(1.0, 0.92, 0.55, 0.28), {"glow": 1.0})
	# minik saksılar girişte
	for sx in [-1.0, 1.0]:
		var b := P.bitki(0.8, Color("39414f"))
		b.position = Vector3(sx * 1.35, 0.05, PD / 2.0 + 0.6)
		n.add_child(b)
	return n

static func _agac(olcek: float) -> Node3D:
	var P := Modeller
	var n := Node3D.new()
	P.p(n, "c", Vector3(0.11, 0.9 * olcek, 0), Vector3(0, 0.45 * olcek, 0), Color("7a5538"))
	P.p(n, "s", Vector3(0.62 * olcek, 0, 0), Vector3(0, 1.15 * olcek, 0), Color("3f9a55"))
	P.p(n, "s", Vector3(0.46 * olcek, 0, 0), Vector3(0.22 * olcek, 1.6 * olcek, 0.08), Color("4fb066"))
	P.p(n, "s", Vector3(0.4 * olcek, 0, 0), Vector3(-0.25 * olcek, 1.42 * olcek, -0.1), Color("2f7d46"))
	return n

## Lobi (y=0..LH): resepsiyon, döner kapı, cam ön.
static func lobi(gece: float) -> Node3D:
	var n := Node3D.new()
	n.name = "Lobi"
	var P := Modeller
	var W := PW
	var D := PD
	P.p(n, "b", Vector3(W + 0.4, 0.3, D + 0.4), Vector3(0, 0.15, 0), Color("4a5160"))
	P.p(n, "b", Vector3(W, LH - 0.3, 0.1), Vector3(0, 0.3 + (LH - 0.3) / 2.0, -D / 2.0 + 0.05), Color("ffe6b8"), {"glow": 1.0})
	P.p(n, "b", Vector3(0.1, LH - 0.3, D), Vector3(-W / 2.0 + 0.05, 0.3 + (LH - 0.3) / 2.0, 0), Color("f2d296"), {"glow": 1.0})
	P.p(n, "b", Vector3(W - 0.4, 0.012, D - 0.3), Vector3(0, 0.306, 0), Color("e9ecf1"), {"tile": 0.8, "glow": 1.0})
	P.p(n, "b", Vector3(3.0, 0.012, 1.1), Vector3(-1.5, 0.318, -0.7), Color("e2573f").lerp(Color("ffe9bd"), 0.5), {"glow": 1.0})
	# resepsiyon masası + monitör + sandalye
	P.p(n, "b", Vector3(2.2, 0.7, 0.62), Vector3(-2.1, 0.65, -0.55), Color("f1f3f6"), {"glow": 1.0})
	P.p(n, "b", Vector3(2.3, 0.05, 0.72), Vector3(-2.1, 1.02, -0.55), Color("8a5d3a"), {"glow": 1.0})
	var mon := P.grup(n, Vector3(-2.3, 1.05, -0.55))
	P.p(mon, "b", Vector3(0.4, 0.26, 0.03), Vector3(0, 0.2, 0), Color("22262f"))
	P.p(mon, "b", Vector3(0.36, 0.22, 0.01), Vector3(0, 0.2, 0.02), Color("84cdff"), {"glow": 1.0})
	var rs := Modeller.kisi("tarayici", 7, "otur_yaz", "haiku")
	rs.position = Vector3(-2.1, 0.3, -1.1)
	rs.rotation_degrees.y = 0
	rs.scale = Vector3.ONE * 1.1
	n.add_child(rs)
	P.p(n, "b", Vector3(1.6, 0.9, 0.06), Vector3(-2.1, 1.0, -D / 2.0 + 0.14), Color("2a3552"), {"glow": 1.0})
	P.p(n, "b", Vector3(0.9, 0.12, 0.07), Vector3(-2.1, 1.0, -D / 2.0 + 0.16), Color("ffd24a"), {"glow": 1.0})
	# bekleme koltuğu
	var k := P.kanepe(1.3, Color("4d7f8e"))
	k.position = Vector3(2.4, 0.3, -1.3)
	n.add_child(k)
	var b1 := P.bitki(0.8, Color("39414f"))
	b1.position = Vector3(3.0, 0.3, 0.6)
	n.add_child(b1)
	# cam ön + sağ yan
	var ch := LH - 0.3 - 0.6
	var cy := 0.3 + ch / 2.0
	P.p(n, "b", Vector3(W, ch, 0.04), Vector3(0, cy, D / 2.0), Color(0.55, 0.85, 0.93, 0.17))
	P.p(n, "b", Vector3(0.04, ch, D), Vector3(W / 2.0, cy, 0), Color(0.55, 0.85, 0.93, 0.17))
	for i in 5:
		P.p(n, "b", Vector3(0.1, ch, 0.1), Vector3(-W / 2.0 + W * i / 4.0, cy, D / 2.0), Color("39414f"))
	for i in 4:
		P.p(n, "b", Vector3(0.1, ch, 0.1), Vector3(W / 2.0, cy, -D / 2.0 + D * (i + 1) / 4.0), Color("39414f"))
	# döner kapı
	var dk := P.grup(n, Vector3(0, 0.3, D / 2.0 + 0.08))
	P.p(dk, "c", Vector3(0.7, 1.4, 0), Vector3(0, 0.7, 0), Color(0.7, 0.92, 0.98, 0.3))
	for a in 3:
		P.p(dk, "b", Vector3(0.64, 1.35, 0.04), Vector3(0, 0.68, 0), Color("c4ccd6"), {"rot": Vector3(0, a * 60.0 + 20.0, 0)})
	P.p(dk, "c", Vector3(0.05, 1.45, 0), Vector3(0, 0.72, 0), Color("39414f"))
	P.p(dk, "c", Vector3(0.74, 0.06, 0), Vector3(0, 1.42, 0), Color("39414f"))
	# lobi üst şeridi (tabela plakası 2B)
	P.p(n, "b", Vector3(W + 0.2, 0.6, 0.16), Vector3(0, LH - 0.3, D / 2.0 + 0.02), Color("1f2740"))
	P.p(n, "b", Vector3(W + 0.3, 0.05, 0.2), Vector3(0, LH, D / 2.0 + 0.02), Color("e8ecf2"))
	return n

## Bir kat (y=0 kat tabanı). kisiler: [{rol, tohum, poz, model, bekle, done}] → meta "kisiler": [{node, masa, kd}]
static func kat(renk: Color, lit: bool, kisiler: Array, gece: float, tohum: int, kisi_goster := true) -> Node3D:
	var n := Node3D.new()
	var P := Modeller
	var W := PW
	var D := PD
	var eski := Modeller.gece_karart
	var ic_isik := 1.0 if lit else 0.0
	var arka: Color = Color("ffe9c4") if lit else Color("d5dbe8")
	var yan: Color = Color("f4d9a0") if lit else Color("c3cadb")
	var zemin: Color = Color("eadcc3") if lit else Color("c8cdd9")
	# döşeme
	P.p(n, "b", Vector3(W + 0.3, SLAB, D + 0.3), Vector3(0, SLAB / 2.0, 0), Color("c9ced6"))
	P.p(n, "b", Vector3(W - 0.1, 0.02, D - 0.1), Vector3(0, SLAB + 0.01, 0), zemin, {"glow": ic_isik, "tile": 0.9})
	P.p(n, "b", Vector3(W - 1.2, 0.014, 1.5), Vector3(0, SLAB + 0.02, 0.4), renk.lerp(zemin, 0.62), {"glow": ic_isik})
	# iç duvarlar (arka, sol) + sağ yan cephe (pencereli)
	P.p(n, "b", Vector3(W, KH - SLAB, 0.1), Vector3(0, SLAB + (KH - SLAB) / 2.0, -D / 2.0 + 0.05), arka, {"glow": ic_isik})
	P.p(n, "b", Vector3(0.1, KH - SLAB, D), Vector3(-W / 2.0 + 0.05, SLAB + (KH - SLAB) / 2.0, 0), yan, {"glow": ic_isik})
	var sag := P.p(n, "b", Vector3(0.14, KH - SLAB, D + 0.1), Vector3(W / 2.0 + 0.02, SLAB + (KH - SLAB) / 2.0, 0), Color("dfe5ee"))
	sag.material_override = P.cephe_mat(Color("dfe5ee"), renk, 0.0, gece, Vector2(1.05, 1.0), float(tohum % 17))
	# arka duvar süsleri
	P.p(n, "b", Vector3(1.8, 0.9, 0.03), Vector3(-W / 2.0 + 2.2, 1.5, -D / 2.0 + 0.12), Color("f7f8fb"), {"glow": 1.0})
	P.p(n, "b", Vector3(0.5, 0.3, 0.035), Vector3(-W / 2.0 + 1.7, 1.7, -D / 2.0 + 0.14), renk, {"glow": 0.8})
	P.p(n, "b", Vector3(W - 1.0, 0.05, 0.12), Vector3(0, KH - FASCIA - 0.06, -D / 2.0 + 0.3), Color("ffffff") if lit else Color("aab3c6"), {"glow": 1.0 if lit else 0.0})
	# kişiler
	if lit:
		Modeller.gece_karart = 0.0
	var say := 0
	for kd in kisiler:
		if not kd.get("done", false):
			say += 1
	var cikti: Array = []
	var i := 0
	var di := 0
	for kd in kisiler:
		if not kisi_goster:   # v9a kapalı bina: kişiler 3B kurulmaz (yalnız kayıt), pencere silüeti cephede
			cikti.append({"node": null, "masa": null, "kd": kd})
			if kd.get("done", false):
				di += 1
			else:
				i += 1
			continue
		if kd.get("done", false):
			var x := W / 2.0 - 0.8 - 0.75 * di
			var k := P.kisi(String(kd["rol"]), int(kd["tohum"]), "ayakta_kupa", String(kd.get("model", "")), String(kd.get("provider", "")))
			k.position = Vector3(x, SLAB, -D / 2.0 + 0.8)
			k.scale = Vector3.ONE * KISI_OLCEK
			n.add_child(k)
			cikti.append({"node": k, "masa": null, "kd": kd})
			di += 1
			continue
		var gx := -W / 2.0 + 1.0 + (W - 2.6) * (float(i) + 0.5) / maxf(float(say), 1.0)
		var gz := -0.15 if i % 2 == 0 else 0.5
		var g := P.grup(n, Vector3(gx, SLAB, gz), 0.0)
		g.scale = Vector3.ONE * KISI_OLCEK
		var masa := P.masa_takimi(String(kd["rol"]), 0.78, String(kd.get("provider", "")))
		g.add_child(masa)
		var poz := String(kd["poz"])
		P.ekran_ayarla(masa, poz == "otur_yaz")
		var k2 := P.kisi(String(kd["rol"]), int(kd["tohum"]), poz, String(kd.get("model", "")), String(kd.get("provider", "")))
		k2.position = Vector3(0, 0, -0.36)
		g.add_child(k2)
		cikti.append({"node": k2, "masa": masa, "kd": kd})
		i += 1
	# kahve köşesi (biten işçiler için)
	if di > 0:
		P.p(n, "b", Vector3(0.5, 0.55, 0.5), Vector3(W / 2.0 - 0.45, SLAB + 0.28, -D / 2.0 + 0.45), Color("c9a577"))
		P.p(n, "c", Vector3(0.06, 0.12, 0), Vector3(W / 2.0 - 0.45, SLAB + 0.62, -D / 2.0 + 0.45), Color("f4f6fa"))
	var bt := P.bitki(0.85, Color("f0f1f4"))
	bt.position = Vector3(-W / 2.0 + 0.5, SLAB, D / 2.0 - 0.6)
	n.add_child(bt)
	Modeller.gece_karart = eski
	# ön: şirket şeridi, köşe sütunu, alçak cam korkuluk
	P.p(n, "b", Vector3(W + 0.28, FASCIA, 0.16), Vector3(0, KH - FASCIA / 2.0, D / 2.0 + 0.02), renk)
	P.p(n, "b", Vector3(W + 0.36, 0.05, 0.22), Vector3(0, KH + 0.0, D / 2.0 + 0.02), Color("eef1f5"))
	P.p(n, "b", Vector3(0.16, KH, 0.16), Vector3(W / 2.0 + 0.02, KH / 2.0, D / 2.0 + 0.02), Color("c0c7d2"))
	P.p(n, "b", Vector3(0.16, KH, 0.16), Vector3(-W / 2.0 - 0.02, KH / 2.0, D / 2.0 + 0.02), Color("c0c7d2"))
	P.p(n, "b", Vector3(W, 0.42, 0.04), Vector3(0, SLAB + 0.21, D / 2.0 + 0.02), Color(0.7, 0.9, 0.96, 0.22))
	P.p(n, "b", Vector3(W, 0.04, 0.06), Vector3(0, SLAB + 0.43, D / 2.0 + 0.02), Color("e4e8ee"))
	n.set_meta("kisiler", cikti)
	return n

## Çatı (y=0 çatı tabanı): bahçe, klima, heliport, anten, tabela direkleri.
static func cati() -> Node3D:
	var n := Node3D.new()
	n.name = "Cati"
	var P := Modeller
	var W := PW
	var D := PD
	P.p(n, "b", Vector3(W + 0.3, 0.22, D + 0.3), Vector3(0, 0.11, 0), Color("c9ced6"))
	P.p(n, "b", Vector3(W + 0.3, 0.4, 0.12), Vector3(0, 0.42, D / 2.0 + 0.09), Color("dfe3ea"))
	P.p(n, "b", Vector3(0.12, 0.4, D + 0.3), Vector3(W / 2.0 + 0.09, 0.42, 0), Color("d2d7e0"))
	P.p(n, "b", Vector3(0.12, 0.4, D + 0.3), Vector3(-W / 2.0 - 0.09, 0.42, 0), Color("d2d7e0"))
	P.p(n, "b", Vector3(W + 0.3, 0.4, 0.12), Vector3(0, 0.42, -D / 2.0 - 0.09), Color("d2d7e0"))
	# çatı bahçesi (sol)
	P.p(n, "b", Vector3(2.0, 0.1, 2.0), Vector3(-3.2, 0.27, 0.0), Color("6cb36b"))
	for i in 4:
		var s := P.p(n, "s", Vector3(0.2 + 0.05 * (i % 2), 0, 0), Vector3(-3.9 + i * 0.5, 0.5, -0.5 + 0.55 * (i % 2)), [Color("3f9a55"), Color("57b567"), Color("2f7d46"), Color("4fb066")][i])
		s.scale = Vector3(1, 0.9, 1)
	var bank := P.grup(n, Vector3(-3.0, 0.32, 0.75))
	P.p(bank, "b", Vector3(0.9, 0.05, 0.28), Vector3(0, 0.22, 0), Color("b98a55"))
	P.p(bank, "b", Vector3(0.05, 0.22, 0.26), Vector3(-0.38, 0.1, 0), Color("39414f"))
	P.p(bank, "b", Vector3(0.05, 0.22, 0.26), Vector3(0.38, 0.1, 0), Color("39414f"))
	var fid := P.bitki(0.9, Color("f0f1f4"))
	fid.position = Vector3(-2.4, 0.32, -0.2)
	n.add_child(fid)
	# klima kutuları (arka orta)
	for ax in [-0.9, 0.3]:
		P.p(n, "b", Vector3(1.0, 0.7, 0.8), Vector3(ax, 0.57, -0.75), Color("aeb6c3"))
		P.p(n, "b", Vector3(1.05, 0.06, 0.85), Vector3(ax, 0.94, -0.75), Color("7c8696"))
		P.p(n, "c", Vector3(0.3, 0.05, 0), Vector3(ax, 0.98, -0.75), Color("3a4252"))
	# heliport (sağ)
	P.p(n, "c", Vector3(1.25, 0.07, 0), Vector3(2.9, 0.25, 0.0), Color("e8ecf2"))
	P.p(n, "c", Vector3(1.1, 0.08, 0), Vector3(2.9, 0.255, 0.0), Color("3d4452"))
	for sx in [-1.0, 1.0]:
		P.p(n, "b", Vector3(0.13, 0.03, 0.7), Vector3(2.9 + sx * 0.25, 0.3, 0.0), Color("ffd24a"))
	P.p(n, "b", Vector3(0.5, 0.03, 0.13), Vector3(2.9, 0.3, 0.0), Color("ffd24a"))
	# v10.1: çatı katı lambası (Stüdyo Direktörü binada çalışırken yanar; sahne_plaza görünürlüğü ayarlar)
	var dl := P.grup(n, Vector3(3.9, 0.3, 0.95))
	P.p(dl, "b", Vector3(0.2, 0.05, 0.2), Vector3(0, 0.02, 0), Color("39414f"))
	P.p(dl, "b", Vector3(0.06, 0.34, 0.06), Vector3(0, 0.17, 0), Color("39414f"))
	P.p(dl, "s", Vector3(0.14, 0, 0), Vector3(0, 0.42, 0), Color("b48cff"), {"glow": 1.0, "ad": "dir_lamba_ampul"})
	P.p(dl, "b", Vector3(0.1, 0.03, 0.1), Vector3(0, 0.55, 0), Color("f2c14e"), {"glow": 1.0})
	dl.visible = false
	n.set_meta("dir_lamba", dl)
	# anten
	P.p(n, "c", Vector3(0.05, 2.2, 0), Vector3(1.3, 1.3, -1.0), Color("c4ccd6"))
	P.p(n, "b", Vector3(0.55, 0.05, 0.05), Vector3(1.3, 0.95, -1.0), Color("c4ccd6"))
	P.p(n, "b", Vector3(0.38, 0.05, 0.05), Vector3(1.3, 1.5, -1.0), Color("c4ccd6"))
	var led := P.p(n, "s", Vector3(0.1, 0, 0), Vector3(1.3, 2.42, -1.0), Color("ff4040"), {"glow": 1.0, "ad": "led"})
	n.set_meta("led", led)
	# neon tabela direkleri (yazı 2B)
	for sx in [-1.0, 1.0]:
		P.p(n, "b", Vector3(0.08, 0.9, 0.08), Vector3(sx * 2.0, 0.7, D / 2.0 - 0.3), Color("39414f"))
	n.set_meta("tabela", Vector3(0, 1.45, D / 2.0 - 0.3))
	n.set_meta("sag_ust", Vector3(W / 2.0 + 0.2, 0.9, D / 2.0 + 0.1))
	return n

# ---------------------------------------------------------------- v9a: kapalı bina cephesi
const PEN_N := 6
const PEN_W := 1.1
const PEN_Y0 := 0.42
const PEN_Y1 := 1.98              ## KH - FASCIA - 0.22
const CEPHE_Z := PD / 2.0 + 0.14  ## cam yüzeyinin z'si (kat yerel koordinatı)
const CEPHE_PIV := KH - FASCIA    ## cephe grubu pivotu (üst kenar): karma görünümde cephe yukarı doğru kalkar

static func pen_x(i: int) -> float:
	var bosluk := (PW - PEN_N * PEN_W) / (PEN_N + 1.0)
	return -PW / 2.0 + bosluk + PEN_W / 2.0 + i * (PEN_W + bosluk)

## Pencere cam rengi. d: c çalışan (sıcak sarı) · b bekliyor (kehribar) · l loş (boşta, ışık var) · k karanlık (boş/sakin).
static func pen_renk(d: String, gece: float, idx: int) -> Color:
	match d:
		"c": return Color("ffd679") if idx % 2 == 0 else Color("ffcd62")
		"d": return Color("b48cff")   # v10.1: köşe ofis (Stüdyo Direktörü çalışıyor)
		"b": return Color("f5a21f")
		"l": return Color("7b6e58") if gece < 0.5 else Color("5b5144")
	return Color("3d4c6e") if gece < 0.5 else Color("1a2038")

## Cephe (kat yerel koordinatı, pivot y=CEPHE_PIV): beton gövde, 6 pencere, silüet + monitör. pencereler: [{d, sil, mon}] (6 öğe).
## meta "monitorler": [{mi, faz}] (≤ 5 fps parıltı için).
static func cephe(renk: Color, pencereler: Array, gece: float) -> Node3D:
	var P := Modeller
	var n := Node3D.new()
	n.name = "Cephe"
	n.position = Vector3(0, CEPHE_PIV, 0)
	var oy := -CEPHE_PIV   # dünya y (kat tabanından) -> pivota göre yerel y
	var yz := PD / 2.0
	var h := CEPHE_PIV
	var beton := Color("cfd4dd")
	P.p(n, "b", Vector3(PW + 0.28, h, 0.12), Vector3(0, oy + h / 2.0, yz + 0.07), beton)
	P.p(n, "b", Vector3(PW + 0.34, 0.1, 0.18), Vector3(0, oy + 0.05, yz + 0.1), renk)                  # taban şeridi (şirket rengi)
	P.p(n, "b", Vector3(PW + 0.34, 0.07, 0.18), Vector3(0, oy + h - 0.035, yz + 0.1), Color("8b94a5"))  # lento
	var monler: Array = []
	var golgeler: Array = []
	var ph := PEN_Y1 - PEN_Y0
	var pyc := (PEN_Y0 + PEN_Y1) * 0.5
	for i in PEN_N:
		var pdv: Dictionary = pencereler[i] if i < pencereler.size() else {"d": "k"}
		var x := pen_x(i)
		var d := String(pdv.get("d", "k"))
		P.p(n, "b", Vector3(PEN_W, ph, 0.04), Vector3(x, oy + pyc, CEPHE_Z), pen_renk(d, gece, i), {"glow": 1.0})
		P.p(n, "b", Vector3(PEN_W + 0.12, 0.06, 0.1), Vector3(x, oy + PEN_Y0 - 0.03, CEPHE_Z + 0.02), Color("e9edf3"))   # denizlik
		if d == "c" or d == "b" or d == "d":
			P.p(n, "b", Vector3(PEN_W - 0.1, 0.07, 0.01), Vector3(x, oy + PEN_Y1 - 0.12, CEPHE_Z + 0.025), Color(1, 1, 1, 0.5), {"glow": 1.0})   # tavan ışığı parıltısı
		var kisiler: Array = pdv.get("kisiler", [])
		if not kisiler.is_empty():   # v9d: buzlu cam gölgeleri (pencere başına en çok 2)
			var h0 := int(kisiler[0].get("h", i))
			var g := Node3D.new()
			g.name = "Golge"
			g.position = Vector3(x, oy + PEN_Y0, CEPHE_Z + 0.03)
			g.scale.x = 1.0 if h0 % 2 == 0 else -1.0
			n.add_child(g)
			var nk := mini(kisiler.size(), 2)
			var fig: Array = []
			var mon_var := false
			for j in nk:
				var kk: Dictionary = kisiler[j]
				var poz := String(kk.get("poz", "oturan"))
				var mi := _gol_dugum(g, poz, 0, 2, 0.0 if nk == 1 else (-0.15 if j == 0 else 0.15), 1.0 if nk == 1 else 0.86, 1.0)
				mi.position.z = 0.012 + 0.002 * j
				fig.append({"mi": mi, "poz": poz, "f": 0})
				if bool(kk.get("mon", false)):
					mon_var = true
			if mon_var:   # soluk mavi monitör parıltısı gölgenin arkasında
				var gm := _gol_dugum(g, "mon", 0, 1, 0.0, 1.0, 1.0)
				gm.material_override = mon_mat(0)
				monler.append({"mi": gm, "faz": i})
			var yu := _gol_dugum(g, "yuru", 0, 3, 0.0, 1.0, 1.0 if (h0 / 2) % 2 == 0 else -1.0)   # ara sıra geçen yürüyen
			yu.position.z = 0.03
			yu.visible = false
			golgeler.append({"h": h0, "fig": fig, "yuru": yu, "yf": -1})
	# dikme çıtaları (pencere araları + kenarlar)
	for i in PEN_N + 1:
		var bosluk := (PW - PEN_N * PEN_W) / (PEN_N + 1.0)
		var mx := -PW / 2.0 + bosluk * 0.5 + i * (PEN_W + bosluk)
		P.p(n, "b", Vector3(0.1, h - 0.14, 0.1), Vector3(mx, oy + (h - 0.14) / 2.0 + 0.1, yz + 0.17), Color("5a6376"))
	n.set_meta("monitorler", monler)
	n.set_meta("golgeler", golgeler)
	return n

# ---------------------------------------------------------------- v9d: buzlu cam arkası gölge silüetleri
## Kodla üretilmiş yumuşak alfa dokulu quad'lar (40x56, 2 geçiş bulanık). Pozlar: oturan | egilmis | ayakta | yuru | otur_kasi | ayakta_kasi.
const GOL_W := 40
const GOL_H := 56
const GOL_RENK := Color(0.29, 0.13, 0.04, 0.74)   ## koyu turuncu-kahve, yarı saydam (siyah değil)
const MON_RENK_A := Color(0.20, 0.50, 1.0, 0.72)
const MON_RENK_B := Color(0.16, 0.42, 0.95, 0.5)
const GOL_KARE := {"oturan": 4, "egilmis": 4, "ayakta": 2, "yuru": 8, "otur_kasi": 4, "ayakta_kasi": 2}
const KASI_SIRA := [0, 1, 0, 1, 2, 2, 3, 2]
const GOL_SH := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform sampler2D tex : source_color, filter_linear;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = texture(tex, UV).a * tint.a;
}
"""
static var _gol_sh: Shader
static var _gol_doku := {}
static var _gol_mat := {}
static var _gol_mesh: QuadMesh

static func _kap(a: Array, p0: Vector2, p1: Vector2, r: float, v: float = 1.0) -> void:
	var x0 := maxi(int(floor(minf(p0.x, p1.x) - r - 1.0)), 0)
	var x1 := mini(int(ceil(maxf(p0.x, p1.x) + r + 1.0)), GOL_W - 1)
	var y0 := maxi(int(floor(minf(p0.y, p1.y) - r - 1.0)), 0)
	var y1 := mini(int(ceil(maxf(p0.y, p1.y) + r + 1.0)), GOL_H - 1)
	var d := p1 - p0
	var l2 := maxf(d.length_squared(), 0.0001)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var q := Vector2(x + 0.5, y + 0.5)
			var t := clampf((q - p0).dot(d) / l2, 0.0, 1.0)
			var cv := clampf(r + 0.5 - q.distance_to(p0 + d * t), 0.0, 1.0) * v
			var i := y * GOL_W + x
			if cv > float(a[i]):
				a[i] = cv

static func _kutu(a: Array, x0: int, y0: int, x1: int, y1: int, v: float) -> void:
	for y in range(maxi(y0, 0), mini(y1, GOL_H - 1) + 1):
		for x in range(maxi(x0, 0), mini(x1, GOL_W - 1) + 1):
			a[y * GOL_W + x] = maxf(float(a[y * GOL_W + x]), v)

static func _bulaniklastir(a: Array, tur: int) -> Array:
	var cur := a
	for _t in tur:
		var h := cur.duplicate()
		for y in GOL_H:
			for x in GOL_W:
				var l := float(cur[y * GOL_W + maxi(x - 1, 0)])
				var r := float(cur[y * GOL_W + mini(x + 1, GOL_W - 1)])
				h[y * GOL_W + x] = (l + 2.0 * float(cur[y * GOL_W + x]) + r) * 0.25
		var o := h.duplicate()
		for y in GOL_H:
			for x in GOL_W:
				var u := float(h[maxi(y - 1, 0) * GOL_W + x])
				var d := float(h[mini(y + 1, GOL_H - 1) * GOL_W + x])
				o[y * GOL_W + x] = (u + 2.0 * float(h[y * GOL_W + x]) + d) * 0.25
		cur = o
	return cur

static func _masa_monitor(a: Array) -> void:
	_kutu(a, 24, 38, 40, 40, 0.5)
	_kap(a, Vector2(38, 40), Vector2(38, 52), 1.0, 0.4)
	_kutu(a, 32, 33, 35, 35, 0.3)   # monitör gövdesi yok: parıltı (ayrı quad) ekran gibi görünür; yalnız ayak/taban
	_kap(a, Vector2(33.5, 35), Vector2(33.5, 38), 1.0, 0.4)

static func _otur_govde(a: Array, b: float) -> void:
	_kap(a, Vector2(15, 22 + b), Vector2(15, 22 + b), 4.6)
	_kap(a, Vector2(15, 28 + b), Vector2(15, 41), 4.6)
	_kap(a, Vector2(11, 29.5 + b), Vector2(19, 29.5 + b), 2.8)
	_kap(a, Vector2(15, 41), Vector2(26, 41), 3.0)
	_kap(a, Vector2(26, 41), Vector2(26, 52), 2.6)
	_kap(a, Vector2(8, 30), Vector2(8, 47), 1.6, 0.5)

static func _gol_ciz(poz: String, f: int) -> Image:
	var a: Array = []
	a.resize(GOL_W * GOL_H)
	a.fill(0.0)
	var b := float(f % 2) * 0.8
	var k := float((f / 2) % 2)
	match poz:
		"oturan":
			_otur_govde(a, b)
			_kap(a, Vector2(18, 31 + b), Vector2(23, 37), 2.2)
			_kap(a, Vector2(23, 37), Vector2(29.5 + k * 2.0, 36.0 - k), 2.0)
			_masa_monitor(a)
		"egilmis":
			_kap(a, Vector2(22, 28 + b), Vector2(22, 28 + b), 4.6)
			_kap(a, Vector2(12, 41), Vector2(19.5, 32 + b), 4.6)
			_kap(a, Vector2(12, 41), Vector2(24, 41), 3.0)
			_kap(a, Vector2(24, 41), Vector2(24, 52), 2.6)
			_kap(a, Vector2(6, 31), Vector2(6, 47), 1.6, 0.5)
			_kap(a, Vector2(20, 33 + b), Vector2(26, 38), 2.2)
			_kap(a, Vector2(26, 38), Vector2(30.5 + k * 1.5, 37.5 - k * 0.5), 2.0)
			_masa_monitor(a)
		"ayakta", "ayakta_kasi":
			var s := float(f % 2)
			_kap(a, Vector2(20, 10 + s * 0.6), Vector2(20, 10 + s * 0.6), 4.5)
			_kap(a, Vector2(20, 16), Vector2(20, 33), 4.1)
			_kap(a, Vector2(16, 17.5), Vector2(24, 17.5), 2.4)
			_kap(a, Vector2(18, 33), Vector2(17.5, 52), 3.0)
			_kap(a, Vector2(22, 33), Vector2(22.5, 52), 3.0)
			_kap(a, Vector2(15.5, 18.5), Vector2(12.5 + s, 30), 2.0)
			_kap(a, Vector2(12.5 + s, 30), Vector2(13, 40), 1.8)
			if poz == "ayakta":
				_kap(a, Vector2(24.5, 18.5), Vector2(27.5 - s, 29), 2.0)
				_kap(a, Vector2(27.5 - s, 29), Vector2(27, 38), 1.8)
			else:   # sağ kol kafaya: kaşıma
				_kap(a, Vector2(25, 18.5), Vector2(28, 13.5 - s), 2.1)
				_kap(a, Vector2(28, 13.5 - s), Vector2(23.5 + s * 1.5, 8.5), 1.9)
		"yuru":
			var cx := -2.0 + f * 6.0
			var ph := 4.0 if f % 2 == 0 else -4.0
			_kap(a, Vector2(cx + 1, 10), Vector2(cx + 1, 10), 4.5)
			_kap(a, Vector2(cx, 16), Vector2(cx, 33), 4.2)
			_kap(a, Vector2(cx, 33), Vector2(cx + ph, 52), 2.8)
			_kap(a, Vector2(cx, 33), Vector2(cx - ph, 52), 2.8)
			_kap(a, Vector2(cx, 18), Vector2(cx - ph * 0.85, 31), 2.0)
			_kap(a, Vector2(cx, 18), Vector2(cx + ph * 0.85, 31), 2.0)
		"otur_kasi":
			_otur_govde(a, 0.0)
			match f:
				0:
					_kap(a, Vector2(18, 31), Vector2(23, 26), 2.2)
					_kap(a, Vector2(23, 26), Vector2(17.5, 19), 2.0)
				1:
					_kap(a, Vector2(18, 31), Vector2(24, 25.5), 2.2)
					_kap(a, Vector2(24, 25.5), Vector2(18.5, 18), 2.0)
				2:
					_kap(a, Vector2(18, 31), Vector2(23, 37), 2.2)
					_kap(a, Vector2(23, 37), Vector2(29, 38), 2.0)
				_:
					_kap(a, Vector2(18, 31), Vector2(23, 34), 2.2)
					_kap(a, Vector2(23, 34), Vector2(18, 26), 2.0)
			_masa_monitor(a)
	var bl := _bulaniklastir(a, 2)
	var img := Image.create(GOL_W, GOL_H, false, Image.FORMAT_RGBA8)
	for y in GOL_H:
		for x in GOL_W:
			img.set_pixel(x, y, Color(1, 1, 1, clampf(float(bl[y * GOL_W + x]) * 1.08, 0.0, 1.0)))
	return img

static func _mon_doku_ciz() -> Image:
	var img := Image.create(GOL_W, GOL_H, false, Image.FORMAT_RGBA8)
	for y in GOL_H:
		for x in GOL_W:
			var dx := absf(x + 0.5 - 33.5) / 11.0
			var dy := absf(y + 0.5 - 29.5) / 12.0
			var e := pow(pow(dx, 3.0) + pow(dy, 3.0), 1.0 / 3.0)   # yuvarlak köşeli dikdörtgen: ekran parıltısı
			img.set_pixel(x, y, Color(1, 1, 1, clampf((1.0 - e) / 0.55, 0.0, 1.0)))
	return img

static func gol_doku(poz: String, f: int) -> ImageTexture:
	var key := "%s|%d" % [poz, f]
	if not _gol_doku.has(key):
		_gol_doku[key] = ImageTexture.create_from_image(_mon_doku_ciz() if poz == "mon" else _gol_ciz(poz, f))
	return _gol_doku[key]

static func gol_mat(poz: String, f: int, pri: int, tint: Color = GOL_RENK) -> ShaderMaterial:
	var key := "%s|%d|%d|%s" % [poz, f, pri, tint.to_html(true)]
	if not _gol_mat.has(key):
		if _gol_sh == null:
			_gol_sh = Shader.new()
			_gol_sh.code = GOL_SH
		var m := ShaderMaterial.new()
		m.shader = _gol_sh
		m.set_shader_parameter("tex", gol_doku(poz, f))
		m.set_shader_parameter("tint", tint)
		m.render_priority = pri
		_gol_mat[key] = m
	return _gol_mat[key]

## Monitör parıltısı (soluk mavi, ≤ 5 fps iki ton arasında titrer). flip: 0 | 1
static func mon_mat(flip: int) -> ShaderMaterial:
	return gol_mat("mon", 0, 1, MON_RENK_A if flip % 2 == 0 else MON_RENK_B)

static func _gol_quad() -> QuadMesh:
	if _gol_mesh == null:
		_gol_mesh = QuadMesh.new()
		_gol_mesh.size = Vector2(PEN_W, PEN_Y1 - PEN_Y0)
	return _gol_mesh

static func _gol_dugum(par: Node3D, poz: String, f: int, pri: int, xo: float, sc: float, isaret: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _gol_quad()
	mi.material_override = gol_mat(poz, f, pri)
	mi.position = Vector3(xo, (PEN_Y1 - PEN_Y0) * sc * 0.5, 0.0)
	mi.scale = Vector3(sc * isaret, sc, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	par.add_child(mi)
	return mi

## Seviye -> gölge hızı: x kare bölen (n/x), y yürüyüş bölen, z yürüyüş aralığı (tık).
static func gol_hiz(seviye: String) -> Vector3i:
	match seviye:
		"sakin": return Vector3i(3, 3, 150)
		"yogun": return Vector3i(2, 2, 40)
		"haldir": return Vector3i(1, 1, 20)
	return Vector3i(3, 2, 80)

## ≤ 5 fps: gölge pozlarını ve ara sıra pencere önünden geçen yürüyeni günceller. Görüntü değiştiyse true.
static func golge_tik(gl: Array, n: int, seviye: String) -> bool:
	var hz := gol_hiz(seviye)
	var step := n / hz.x
	var degisti := false
	for w in gl:
		var h := int(w["h"])
		for fg in w["fig"]:
			var poz := String(fg["poz"])
			var fi: int
			if poz == "otur_kasi" or poz == "ayakta_kasi":
				fi = int(KASI_SIRA[(step + h) % 8]) % int(GOL_KARE[poz])
			else:
				fi = (step + h) % int(GOL_KARE[poz])
			if fi != int(fg["f"]):
				fg["f"] = fi
				(fg["mi"] as MeshInstance3D).material_override = gol_mat(poz, fi, 2)
				degisti = true
		var yu := w["yuru"] as MeshInstance3D
		var t := (n + h * 7) % hz.z
		var nw := 8 * hz.y
		if t < nw:
			var yf := t / hz.y
			if yf != int(w["yf"]) or not yu.visible:
				w["yf"] = yf
				yu.material_override = gol_mat("yuru", yf, 3)
				yu.visible = true
				degisti = true
		elif yu.visible:
			yu.visible = false
			degisti = true
	return degisti

## Basit logolar (2B): tip = tohum % 6.
static func logo_ciz(c: CanvasItem, tip: int, m: Vector2, r: float, renk: Color) -> void:
	c.draw_circle(m, r + 3.0, Color(1, 1, 1, 0.96))
	var pts := PackedVector2Array()
	match tip % 6:
		0:
			for i in 10:
				var a := -PI / 2.0 + i * PI / 5.0
				var rr := r if i % 2 == 0 else r * 0.45
				pts.append(m + Vector2(cos(a), sin(a)) * rr)
			c.draw_colored_polygon(pts, renk)
		1:
			c.draw_circle(m, r, renk)
			c.draw_circle(m, r * 0.42, Color.WHITE)
		2:
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -r), m + Vector2(r * 0.95, r * 0.8), m + Vector2(-r * 0.95, r * 0.8)]), renk)
		3:
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(-r * 0.8, r * 0.8), m + Vector2(-r * 0.95, -r * 0.1), m + Vector2(-r * 0.3, -r * 0.8), m + Vector2(r * 0.8, -r * 0.9), m + Vector2(r * 0.9, 0.0), m + Vector2(r * 0.3, r * 0.8)]), renk)
		4:
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(r * 0.25, -r), m + Vector2(-r * 0.6, r * 0.12), m + Vector2(-r * 0.05, r * 0.12), m + Vector2(-r * 0.3, r), m + Vector2(r * 0.65, -r * 0.25), m + Vector2(r * 0.05, -r * 0.25), m + Vector2(r * 0.5, -r)]), renk)
		5:
			c.draw_circle(m + Vector2(-r * 0.42, -r * 0.3), r * 0.5, renk)
			c.draw_circle(m + Vector2(r * 0.42, -r * 0.3), r * 0.5, renk)
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(-r * 0.88, -r * 0.05), m + Vector2(r * 0.88, -r * 0.05), m + Vector2(0, r * 0.95)]), renk)
