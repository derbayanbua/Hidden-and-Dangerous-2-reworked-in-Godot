extends "res://tests/test_gameplay.gd"
## Indoor camera: rooms whose walls exist only in the map mesh must count as indoors (original data needed).
##   tools\godot.cmd --headless --path . -- --mission=a2_erkundung --autoplay=test_indoor_camera

func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for i in 1800:
		if mission() and mission().squad and mission().squad.leader() and mission().get("rig"):
			break
		await seconds(0.1)
	var m := mission()
	var s: Soldier = m.squad.leader()
	var rig: CameraRig = m.rig
	var start := s.global_position
	rig._select_cam_mode()
	check(rig.sector_boxes.size() >= 40, "indoor areas for most of the map's sectors", str(rig.sector_boxes.size()))
	# sector p1s08 has 25 placed objects and none of them has a mesh
	var box := AABB()
	for sb in rig.sector_boxes:
		if sb[0] == "sector p1s08":
			box = sb[1]
	var floor_at := Vector3.INF
	var space := m.get_world_3d().direct_space_state
	for ix in range(1, 10):
		for iz in range(1, 10):
			var from := box.position + Vector3(box.size.x * ix / 10.0, box.size.y * 0.5, box.size.z * iz / 10.0)
			var down := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * box.size.y, 1)
			var h := space.intersect_ray(down)
			if h.is_empty():
				continue
			var p: Vector3 = h.position
			var up := PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.UP * 13.0, 1)
			if not space.intersect_ray(up).is_empty():
				floor_at = p
				break
		if floor_at.is_finite():
			break
	check(box.size != Vector3.ZERO and floor_at.is_finite(), "found a roofed floor in sector p1s08", str(box))
	s.set_physics_process(false)
	if floor_at.is_finite():
		s.global_position = floor_at
		rig._select_cam_mode()
		check(rig.interior and rig.cam_mode == 3, "indoor camera in that room", "mode %d" % rig.cam_mode)
	# the squad starts in an underground stairwell; the original uses the close camera there
	s.global_position = start
	rig._select_cam_mode()
	check(rig.interior and rig.cam_mode == 3, "indoor camera at the start", "mode %d" % rig.cam_mode)
	s.global_position = start + Vector3.UP * 80.0
	rig._select_cam_mode()
	check(not rig.interior and rig.cam_mode == 1, "outdoor camera above the map", "mode %d" % rig.cam_mode)
	_finish()
