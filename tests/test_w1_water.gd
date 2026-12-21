extends "res://tests/test_gameplay.gd"
## DH2-W1: Ausstieg aus dem Wasser (NORWAY-Start: der Trupp startet schwimmend neben den Kleinst-U-Booten).
##  1) Klz-Wasserfläche (surface.bin Material 32 „Voda plavací“, QuadPatch01) ist kein Deckel über dem Wasser.
##  2) Der Trupp taucht am Start auf (Kopf über Wasser), statt unter der Fläche zu hängen.
##  3) Strickleiter m_zebr_prov_ aus dem Wasser, seitlich angeschwommen: oben auf dem Deck (nicht zurück ins Wasser).
##   tools\godot.cmd --headless -- --mission=nw1_dampfleitung --autoplay=test_w1_water


func _run() -> void:
	for i in 3000:
		if mission() and mission().squad and mission().squad.leader() and mission().nav_ready:
			break
		await get_tree().process_frame
	var m = mission()
	check(m != null and m.orig != null, "Mission geladen")
	if m == null or m.orig == null:
		_finish()
		return
	if m.get("runtime") and m.runtime.in_cutscene:
		m.runtime.end_cutscene()
	isolate_enemies([])
	var s: Soldier = m.squad.leader()
	var start := s.global_position
	var wl: float = s.water_level()
	check(not is_nan(wl), "Trupp startet im Wasser", "Start %s" % start)
	check(int(m.orig.stats.get("klz_water", 0)) >= 1, "Klz-Wasserfläche erkannt (Material 32)", str(m.orig.stats.get("klz_water", 0)))
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(start.x, wl + 2.0, start.z), Vector3(start.x, wl - 2.0, start.z), 1, s.exclude_rids())
	var h := space.intersect_ray(q)
	check(h.is_empty(), "Kein Kollisionskörper auf Wasserhöhe über dem Start",
		("%s bei y %.2f" % [(h.collider as Node).get_parent().name, h.position.y]) if h else "-")
	await seconds(3.0)
	check(s.swimming and s.global_position.y + 1.45 >= wl, "Trupp schwimmt an der Oberfläche (Kopf über Wasser)",
		"Füße %.2f, Wasser %.2f" % [s.global_position.y, wl])
	# Strickleiter: 5 m südlich vom Fuß ins Wasser (seitlich; das Deck liegt westlich), Benutzen-Taste
	var lad = null
	for l in get_tree().get_nodes_in_group("ladders"):
		if String(l.name) == "Ladder_m_zebr_prov__bottom":
			lad = l
	check(lad != null, "Strickleiter m_zebr_prov_ vorhanden")
	if lad == null:
		_finish()
		return
	s.global_position = Vector3(lad.bottom.x, wl - 1.3, lad.bottom.z + 5.0)
	s.velocity = Vector3.ZERO
	await seconds(1.0)
	var ctl = m.controller
	var used := false
	for k in 600:
		var d: Vector3 = lad.global_position - s.global_position
		d.y = 0.0
		s.look_yaw = atan2(-d.x, -d.z)
		s.look_pitch = 0.0
		Input.action_press("move_forward")
		await get_tree().physics_frame
		if d.length() < 2.5 and ctl.interact_target == lad:
			Input.action_release("move_forward")
			var ev := InputEventAction.new()
			ev.action = &"interact"
			ev.pressed = true
			Input.parse_input_event(ev)
			used = true
			break
	Input.action_release("move_forward")
	check(used, "Leiter wird dem Schwimmer angeboten (Benutzen)", "Lage %s" % s.global_position)
	await seconds(1.0)
	for k in 600:
		if not s.is_climbing():
			break
		await get_tree().physics_frame
	await seconds(1.5)
	check(not s.swimming and s.is_on_floor() and s.global_position.y > wl + 3.0, "Aus dem Wasser über die Strickleiter aufs Deck",
		"Lage %s, Boden %s, schwimmt %s" % [s.global_position, s.is_on_floor(), s.swimming])
	_finish()
