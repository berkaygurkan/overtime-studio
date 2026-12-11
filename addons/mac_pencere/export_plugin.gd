@tool
extends EditorPlugin

# A .cfg descriptor is deliberately not auto-imported by Godot. Supply its
# native binary to the macOS exporter (Frameworks and signing) explicitly.
class MacPencereExport extends EditorExportPlugin:
	func _get_name() -> String:
		return "MacPencereExport"

	func _export_begin(features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
		if features.has("macos"):
			add_shared_object("res://addons/mac_pencere/bin/libmac_pencere.macos.universal.dylib", PackedStringArray(["macos"]), "")


var _export := MacPencereExport.new()


func _enter_tree() -> void:
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
