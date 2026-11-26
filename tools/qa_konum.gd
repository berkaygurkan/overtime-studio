extends SceneTree
func _initialize() -> void:
	await create_timer(1.0).timeout
	print("POS=", DisplayServer.window_get_position(), " SIZE=", DisplayServer.window_get_size(), " MODE=", DisplayServer.window_get_mode())
	quit()
