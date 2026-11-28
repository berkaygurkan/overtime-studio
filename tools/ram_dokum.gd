extends SceneTree
## v10.5 D6 RAM dökümü (ölçüm; kaynağa dokunmaz). Plaza + örnek veri, oturunca Performance monitörleri + kaynak türü dökümü + delta deneyi.
## Çalıştırma: tools\ram_dokum.ps1 -Deney baz|bos|logo|msaa|kok|ofis  (gizli masaüstü + kilit + Private bytes örnekleme)
## Ortam: OFIS_DENEY (baz|bos|logo|msaa|kok), OFIS_DOKUM_BEKLE (sn, varsayılan 30), OFIS_MOD, OFIS_ILK_KAT=1 (ofis katı açık)
## Protokol: "FAZ <ad>" satırı basılır, 5 sn tutulur (ps bu arada Private/WS örnekler). "MON ..." satırları monitör çıktısıdır.

var app: Control
var sn_bekle := 30.0

func _initialize() -> void:
	var deney := OS.get_environment("OFIS_DENEY")
	if deney == "":
		deney = "baz"
	var b := OS.get_environment("OFIS_DOKUM_BEKLE")
	if b != "":
		sn_bekle = float(b)
	print("DENEY ", deney, " bekle=", sn_bekle, " mod=", OS.get_environment("OFIS_MOD"), " ilk_kat=", OS.get_environment("OFIS_ILK_KAT"))
	if deney != "bos":
		var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
		var veri: Dictionary = JSON.parse_string(f.get_as_text())
		app = load("res://scenes/uygulama.tscn").instantiate()
		app.otomatik_konum = false
		root.add_child(app)
		await create_timer(1.6).timeout
		app.veri_kaynagi = func() -> Dictionary: return veri.duplicate(true)
		app.veri_ver(veri.duplicate(true))
	await create_timer(sn_bekle).timeout
	await _faz("once")
	if deney == "ofisackapa":   # v10.7: plaza taban -> ofis aç -> kapa (2 tur); v10.7 ölçümü: bırakma ~3-5 MB kazandırdı, geri alındı
		var key: String = String((app._veri.get("floors", []) as Array)[0].get("key", ""))
		var tur_n := int(OS.get_environment("OFIS_ACKAPA_TUR")) if OS.get_environment("OFIS_ACKAPA_TUR") != "" else 2
		for tur in tur_n:
			app.kat_ac(key)
			await create_timer(4.0).timeout
			await _faz("ofis_acik%d" % tur)
			app.geri()
			await create_timer(4.0).timeout
			await _faz("ofis_kapali%d" % tur)
		print("DENEY ofisackapa: tur=", tur_n)
		quit(0)
		return
	if deney == "baz" or deney == "bos" or deney == "ofis":
		_dokum()
		await _faz("sonra")   # aynı koşu ikinci örnek (kararlılık)
		quit(0)
		return
	_deney_uygula(deney)
	await create_timer(1.0).timeout
	await _faz("sonra")
	quit(0)

func _faz(ad: String) -> void:
	_mon(ad)
	print("FAZ ", ad)
	await create_timer(5.0).timeout

func _mb(b: float) -> String:
	return "%.1f" % (b / 1048576.0)

func _mon(ad: String) -> void:
	var P := Performance
	print("MON %s static=%s static_max=%s obj=%d res=%d node=%d orphan=%d tex=%s buf=%s vid=%s draw=%d objrend=%d" % [ad,
		_mb(P.get_monitor(Performance.MEMORY_STATIC)), _mb(P.get_monitor(Performance.MEMORY_STATIC_MAX)),
		int(P.get_monitor(Performance.OBJECT_COUNT)), int(P.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		int(P.get_monitor(Performance.OBJECT_NODE_COUNT)), int(P.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		_mb(P.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)), _mb(P.get_monitor(Performance.RENDER_BUFFER_MEM_USED)),
		_mb(P.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		int(P.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(P.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))])

# ---------------------------------------------------------------- deneyler
func _bul(n: Node, cls: String, out: Array) -> void:
	if n.is_class(cls):
		out.append(n)
	for c in n.get_children():
		_bul(c, cls, out)

func _deney_uygula(d: String) -> void:
	match d:
		"logo":
			var once: Variant = Logo._mem
			print("DENEY logo: _mem girdisi ", (once as Dictionary).size() if once is Dictionary else -1)
			Logo.bellek_temizle()
		"msaa":
			var svs: Array = []
			_bul(root, "SubViewport", svs)
			for sv in svs:
				print("DENEY msaa: SubViewport ", sv.size, " msaa=", sv.msaa_3d, " -> kapali")
				sv.msaa_3d = Viewport.MSAA_DISABLED
		"kok":
			var k: Node3D = app._plaza.kok
			var sayi: int = k.get_child_count()
			for c in k.get_children():
				k.remove_child(c)
				c.free()
			print("DENEY kok: 3B kok cocuk silindi: ", sayi)
		_:
			print("DENEY bilinmiyor: ", d)

# ---------------------------------------------------------------- döküm
var _gorulen := {}
var _tex := {}   # instance_id -> [ad, w, h, format, bayt]

func _tex_ekle(t: Texture2D, kaynak: String) -> void:
	if t == null or _tex.has(t.get_instance_id()):
		return
	var w := t.get_width()
	var h := t.get_height()
	var bayt := w * h * 4
	var fmt := ""
	if t is ImageTexture or t is CompressedTexture2D or t is AtlasTexture:
		fmt = t.get_class()
	if t is AtlasTexture:
		# atlas bölgesi: asıl doku ayrıca sayılır
		var a: Texture2D = (t as AtlasTexture).atlas
		_tex_ekle(a, kaynak + "/atlas")
		bayt = 0
	_tex[t.get_instance_id()] = [kaynak + ":" + str(t.resource_path.get_file() if t.resource_path != "" else t.get_class()), w, h, fmt, bayt]

func _mat_tara(m: Material, kaynak: String) -> void:
	if m == null:
		return
	if m is BaseMaterial3D:
		_tex_ekle((m as BaseMaterial3D).albedo_texture, kaynak)
	elif m is ShaderMaterial:
		var sm := m as ShaderMaterial
		if sm.shader != null:
			for u in sm.shader.get_shader_uniform_list():
				var v: Variant = sm.get_shader_parameter(u["name"])
				if v is Texture2D:
					_tex_ekle(v, kaynak)

func _dokum() -> void:
	var sinif := {}
	var mesh_say := 0
	var mesh_u := {}
	var mesh_vert := 0
	var mat_u := {}
	var alt := {}   # üst düğüm adı -> mesh instance sayısı
	var pencere := 0
	var stack: Array = [root]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		sinif[n.get_class()] = int(sinif.get(n.get_class(), 0)) + 1
		if n is Window and n != root:
			pencere += 1
		if n is MeshInstance3D:
			mesh_say += 1
			var mi := n as MeshInstance3D
			var p := n.get_parent()
			var anahtar := "?"
			var q: Node = n
			while q != null and q != root:
				if q.get_script() != null and String(q.get_script().resource_path).get_file() in ["sahne_plaza.gd", "sahne_ofis.gd", "serit.gd", "bildirim.gd", "detay.gd"]:
					anahtar = String(q.get_script().resource_path).get_file()
					break
				q = q.get_parent()
			alt[anahtar] = int(alt.get(anahtar, 0)) + 1
			if mi.mesh != null and not mesh_u.has(mi.mesh.get_instance_id()):
				mesh_u[mi.mesh.get_instance_id()] = true
				for s in mi.mesh.get_surface_count():
					var arr := mi.mesh.surface_get_arrays(s)
					if arr.size() > 0 and arr[Mesh.ARRAY_VERTEX] != null:
						mesh_vert += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			for s in (mi.mesh.get_surface_count() if mi.mesh != null else 0):
				var m := mi.get_active_material(s)
				if m != null:
					mat_u[m.get_instance_id()] = true
					_mat_tara(m, "mesh")
			_mat_tara(mi.material_override, "mesh")
		elif n is Sprite2D:
			_tex_ekle((n as Sprite2D).texture, "sprite2d")
		elif n is TextureRect:
			_tex_ekle((n as TextureRect).texture, "texrect")
		elif n is Sprite3D:
			_tex_ekle((n as Sprite3D).texture, "sprite3d")
		elif n is Light3D:
			print("DOKUM isik: ", n.name, " golge=", (n as Light3D).shadow_enabled)
		for c in n.get_children():
			stack.append(c)
	print("DOKUM sinif (ilk 12): ", _ilk(sinif, 12))
	print("DOKUM MeshInstance3D=%d benzersiz_mesh=%d tepe_toplam=%d benzersiz_materyal=%d pencere(Window)=%d" % [mesh_say, mesh_u.size(), mesh_vert, mat_u.size(), pencere])
	print("DOKUM mesh dagilim (sahne betigine gore): ", alt)
	print("DOKUM DirectionalLight/Omni sayisi: ", int(sinif.get("DirectionalLight3D", 0)) + int(sinif.get("OmniLight3D", 0)) + int(sinif.get("SpotLight3D", 0)), " WorldEnvironment=", int(sinif.get("WorldEnvironment", 0)))
	# statik önbellekler
	var logo_mem: Variant = Logo._mem
	if logo_mem is Dictionary:
		print("DOKUM Logo._mem girdisi=", (logo_mem as Dictionary).size())
		for k in logo_mem:
			var r: Variant = logo_mem[k]
			if r is Dictionary:
				if r.get("tex") is Texture2D:
					_tex_ekle(r["tex"], "logo")
				if r.get("img") is Image:
					var im: Image = r["img"]
					print("DOKUM logo img ", k, " ", im.get_width(), "x", im.get_height(), " (CPU kopya %.2f MB)" % (im.get_data().size() / 1048576.0))
	var pp: Variant = PlazaP._gol_doku
	if pp is Dictionary:
		print("DOKUM PlazaP._gol_doku girdisi=", (pp as Dictionary).size())
		for k in pp:
			_tex_ekle(pp[k], "gol")
	var scr_u: GDScript = load("res://scripts/uygulama.gd")
	var tx: Variant = scr_u.get("_tx")
	if tx is Dictionary:
		print("DOKUM uygulama._tx girdisi=", (tx as Dictionary).size())
		for k in tx:
			if tx[k] is Texture2D:
				_tex_ekle(tx[k], "uyg_tx")
	# doku toplamı
	var top := 0
	var tur := {}
	for id in _tex:
		var e: Array = _tex[id]
		top += int(e[4])
		var anahtar2 := String(e[0]).split(":")[0]
		tur[anahtar2] = int(tur.get(anahtar2, 0)) + int(e[4])
	print("DOKUM benzersiz Texture2D=%d, toplam w*h*4 = %s MB" % [_tex.size(), _mb(top)])
	for k in tur:
		print("DOKUM   doku kaynagi ", k, ": ", _mb(tur[k]), " MB")
	var buyuk: Array = _tex.values()
	buyuk.sort_custom(func(a, b): return a[4] > b[4])
	for i in min(6, buyuk.size()):
		print("DOKUM   en buyuk doku: ", buyuk[i][0], " ", buyuk[i][1], "x", buyuk[i][2], " ", _mb(buyuk[i][4]), " MB")
	# SubViewport render hedefleri (tahmini)
	var svs: Array = []
	_bul(root, "SubViewport", svs)
	for sv in svs:
		var s: Vector2i = sv.size
		print("DOKUM SubViewport %dx%d msaa3d=%d: renk RGBA8 %.2f MB, MSAA2x renk+derinlik tahmini %.2f MB" % [s.x, s.y, sv.msaa_3d, s.x * s.y * 4 / 1048576.0, s.x * s.y * 4 * 4 / 1048576.0])
	# yazı/font
	var yf: Variant = Yazi._font
	print("DOKUM Yazi._font: ", yf, " (FontVariation, taban Nunito.ttf; glif atlası dokuları Performance doku belleğinde)")
	print("DOKUM Nunito.ttf boyutu: %.2f MB" % (FileAccess.get_file_as_bytes("res://fonts/Nunito.ttf").size() / 1048576.0))
	var win := DisplayServer.window_get_size()
	print("DOKUM ana pencere ", win, " RenderingDevice/renderer=", RenderingServer.get_current_rendering_method(), " adaptor=", RenderingServer.get_video_adapter_name())
	print("DOKUM ayar: msaa_3d(proje)=", ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", 0), " shadow atlas=", ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size", "-"), " omni atlas=", ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/atlas_size", "-"))

func _ilk(d: Dictionary, n: int) -> String:
	var k := d.keys()
	k.sort_custom(func(a, b): return d[a] > d[b])
	var s := []
	for i in min(n, k.size()):
		s.append("%s=%d" % [k[i], d[k[i]]])
	return ", ".join(s)
