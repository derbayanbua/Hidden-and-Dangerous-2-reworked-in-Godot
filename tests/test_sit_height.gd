extends "res://tests/test_gameplay.gd"
## The booth guard in ARCTIC2 sits on the chair, not half a metre above it: HUMAN_ACTIVITY_Sit moves him to the seat
## marker but keeps his feet on the floor (the animations are made for that).
##   tools\godot.cmd --headless -- --mission=a2_erkundung --autoplay=test_sit_height --no_load_cache


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	while not (mission() and mission().get("runtime")) and Time.get_ticks_msec() < 150000:
		await get_tree().process_frame
	var rt = mission().get("runtime") if mission() else null
	check(rt != null, "mission loaded")
	if rt:
		rt.auto_skip = true
		var guard: Node3D = rt.find_frame("Static_4")
		var seat: Node3D = rt.find_frame("Dummy_S4_Sit")
		var floor_y := guard.global_position.y
		for i in 3600:
			if rt.in_cutscene:
				rt.end_cutscene()
			if rt.activity_log.any(func(a): return a[0] == String(guard.name)):
				break
			await get_tree().physics_frame
		await seconds(1.0)
		var at := guard.global_position
		check(Vector2(at.x - seat.global_position.x, at.z - seat.global_position.z).length() < 0.5, "at the chair", str(at))
		check(absf(at.y - floor_y) < 0.1, "feet on the floor", "y %.2f, floor %.2f, seat %.2f" % [at.y, floor_y,
			seat.global_position.y])
	_finish()
