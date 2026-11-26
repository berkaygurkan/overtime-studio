extends SceneTree
## QA yardımcı: shots/qa2 görüntüsünden bölge kırpıp büyütür. Ortam: KIRP_GIRIS, KIRP_CIKIS, KIRP_RECT="x,y,w,h", KIRP_OLCEK
func _initialize() -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://shots/qa2/" + OS.get_environment("KIRP_GIRIS") + ".png"))
	var r := OS.get_environment("KIRP_RECT").split(",")
	var rc := Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3]))
	var c := img.get_region(rc)
	var s := int(OS.get_environment("KIRP_OLCEK"))
	c.resize(rc.size.x * s, rc.size.y * s, Image.INTERPOLATE_NEAREST)
	c.save_png(ProjectSettings.globalize_path("res://shots/qa2/" + OS.get_environment("KIRP_CIKIS") + ".png"))
	quit()
