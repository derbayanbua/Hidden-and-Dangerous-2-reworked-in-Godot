extends "res://tests/test_gameplay.gd"
## 00.BMP (Ziegelwand) und 00.tga (Lichtschein) dürfen nicht in derselben Cache-Datei landen.
## Braucht einen neuen Export: convert_mission.py ARCTIC1.
##   tools\godot.cmd --headless --path . -- --mission=a1_blizzard --autoplay=test_texture_twins


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var root := OrigLevel.cache_root()
	var data := FileAccess.get_file_as_bytes(root + "/arctic1/scene.glb")
	check(data.size() > 20, "arctic1/scene.glb vorhanden")
	if data.size() > 20:
		var gltf: Dictionary = JSON.parse_string(data.slice(20, 20 + data.decode_u32(12)).get_string_from_utf8())
		var uri := ""
		for m in gltf["materials"]:
			if String(m.get("name", "")).to_lower() == "00.bmp":
				var t := int(m["pbrMetallicRoughness"]["baseColorTexture"]["index"])
				uri = gltf["images"][int(gltf["textures"][t]["source"])]["uri"]
		check(uri.ends_with("/00__bmp.png"), "die Wand hat ihre eigene Datei", uri)
		var img := Image.load_from_file(root + "/textures/00__bmp.png")
		check(img != null and img.get_width() == 256, "die Datei enthält die Ziegelwand (256 px, nicht 64)")
	_finish()
