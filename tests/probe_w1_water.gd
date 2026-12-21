extends "res://tests/test_gameplay.gd"
## DH2-W1 Sonde: Kommt ein Spieler an dieser Stelle aus dem Wasser? (no1/nw1 Löser pendelte Wasser↔Ufer)
##   tools\godot.cmd --headless -- --mission=no1_leuchtturm --autoplay=probe_w1_water --at=68.1,-7.8,-161.5
## Meldet Start/Wasserhöhe, je 10°-Richtung den ersten Stehplatz (Boden ≥ Wasser − 1,1 m) mit Kantenhöhe über dem
## Wasser und größtem Bodensprung davor, dann einen Spielerversuch (Vorwärts + Leertaste) zur nächsten Kante. W1-Zeilen.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 300000:
		if mission() and mission().squad and mission().squad.leader() and mission().nav_ready:
			break
		await get_tree().process_frame
	var m = mission()
	if m.get("runtime") and m.runtime.in_cutscene:
		m.runtime.end_cutscene()
	await seconds(1.0)
	var s: Soldier = m.squad.leader()
	print("W1 Start %s Wasser %s schwimmt %s" % [s.global_position, s.water_level(), s.swimming])
	if Game.cli.has("list_klz"):    # V4: welche Meshes stuft W1 als Wasser ein (Kandidaten, Ecke auf Material-32-Ecke)?
		for mi in m.find_children("*", "MeshInstance3D", true, false):   # OrigLevel ist RefCounted → Meshes unter der Mission
			if mi.mesh and m.orig._klz_water(mi):
				print("W1 KLZWASSER %s AABB %s" % [mi.get_path(), mi.global_transform * mi.get_aabb()])
		for wm in m.orig.water_meshes:
			print("W1 WASSERMESH %s AABB %s" % [wm.get_path(), wm.global_transform * wm.get_aabb()])
		get_tree().quit(0)
		return
	var at := s.global_position
	if Game.cli.has("at"):
		var a := String(Game.cli["at"]).split(",")
		at = Vector3(float(a[0]), float(a[1]), float(a[2]))
	for f in m.squad.members:
		if f != s:
			f.set_physics_process(false)
	s.global_position = at
	s.velocity = Vector3.ZERO
	await seconds(1.0)
	var wl := s.water_level()
	print("W1 Stelle %s Wasser %.2f schwimmt %s Füße %.2f" % [_v(s.global_position), wl, s.swimming, s.global_position.y])
	if is_nan(wl):
		_finish()
		return
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	# Körper über/unter dem Soldaten (senkrechter Strahl, alle Treffer)
	var ex0: Array[RID] = s.exclude_rids()
	var top_y := wl + 6.0
	for n in 4:
		var q0 := PhysicsRayQueryParameters3D.create(Vector3(at.x, top_y, at.z), Vector3(at.x, wl - 25.0, at.z), 1, ex0)
		var h0 := space.intersect_ray(q0)
		if h0.is_empty():
			break
		var c0 := h0.collider as Node
		print("W1 Senkrecht y %.2f  %s  Ebene %d  Normal %s" % [h0.position.y, c0.get_path(), (c0 as CollisionObject3D).collision_layer, h0.normal])
		ex0.append(h0.rid)
		top_y = h0.position.y - 0.01
		var mi0 := c0.get_parent() as MeshInstance3D
		if mi0:
			var mats := []
			for i in mi0.mesh.get_surface_count():
				var mt := mi0.get_active_material(i)
				mats.append(mt.resource_name if mt else "-")
			print("W1   Mesh %s Eltern %s Materialien %s AABB %s Metas %s" % [mi0.name, mi0.get_parent().name, mats,
				mi0.global_transform * mi0.get_aabb(), mi0.get_meta_list()])
	var orig = m.get("orig")
	if orig:
		for wm in orig.water_meshes:
			var wb: AABB = wm.global_transform * wm.get_aabb()
			if at.x >= wb.position.x and at.x <= wb.end.x and at.z >= wb.position.z and at.z <= wb.end.z:
				print("W1 Wasserfläche %s/%s AABB %s" % [wm.get_parent().name, wm.name, wb])
	var best := Vector3.INF
	var best_d := INF
	for k in 36:
		var dir := Vector3(sin(TAU * k / 36.0), 0, cos(TAU * k / 36.0))
		var prev := NAN
		var jump := 0.0
		var hit := ""
		for i in range(1, 161):
			var p := at + dir * (i * 0.5)
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, wl + 6.0, p.z), Vector3(p.x, wl - 25.0, p.z), 1, s.exclude_rids())
			var h := space.intersect_ray(q)
			if h.is_empty():
				prev = NAN
				continue
			var g: float = h.position.y
			if not is_nan(prev):
				jump = maxf(jump, g - prev)
			if g + 1.1 >= wl:
				hit = "%5.1f m  Kante %+.2f m über Wasser  größter Bodensprung %.2f m  (%s)" % [i * 0.5, g - wl, jump, (h.collider as Node).name]
				if i * 0.5 < best_d and g - wl < 2.3:
					best_d = i * 0.5
					best = Vector3(p.x, g, p.z)
				break
			prev = g
		print("W1 Richtung %3d°: %s" % [k * 10, hit if hit != "" else "kein Stehplatz bis 80 m"])
	if Game.cli.has("ladder"):
		await _ladder_exit(m, s, wl)
		_finish()
		return
	if not best.is_finite():
		print("W1 ERGEBNIS kein Ufer im Umkreis")
		_finish()
		return
	# Spielerversuch: Blick zur Kante, Vorwärts halten, Leertaste alle 0,5 s, 25 s
	var y0 := s.global_position.y
	var left := false
	var tt := 0.0
	while tt < 25.0:
		var d := best - s.global_position
		d.y = 0.0
		s.look_yaw = atan2(-d.x, -d.z)
		s.look_pitch = 0.0
		Input.action_press("move_forward")
		if fmod(tt, 0.5) < get_physics_process_delta_time():
			s.jump_or_climb(false)
		await get_tree().physics_frame
		tt += get_physics_process_delta_time()
		if not s.swimming and s.is_on_floor():
			left = true
			break
	Input.action_release("move_forward")
	print("W1 ERGEBNIS Ziel %s (%.1f m): %s nach %.1f s, Lage %s (Füße %.2f → %.2f), Abstand %.1f m" % [_v(best), best_d,
		"HERAUS" if left else "NICHT heraus", tt, _v(s.global_position), y0, s.global_position.y,
		Vector2(best.x - s.global_position.x, best.z - s.global_position.z).length()])
	_finish()


## --ladder: zur nächsten Leiter mit Fuß im Wasser schwimmen (Vorwärts + Rennen, Blick zum Fuß), dort Benutzen-Taste
func _ladder_exit(m, s: Soldier, wl: float) -> void:
	var lad: Node3D = null
	for l in get_tree().get_nodes_in_group("ladders"):
		if l.get("at_top") == false and absf(float(l.bottom.y) - wl) < 1.6 and (lad == null or
				s.global_position.distance_to(l.global_position) < s.global_position.distance_to(lad.global_position)):
			lad = l
	if lad == null:
		print("W1 LEITER keine Leiter mit Fuß im Wasser")
		return
	print("W1 LEITER %s Fuß %s Kopf %s, Abstand %.0f m" % [lad.name, _v(lad.bottom), _v(lad.top), s.global_position.distance_to(lad.global_position)])
	if String(Game.cli["ladder"]) == "near":
		# 5 m vor den Fuß ins freie Wasser (Richtung weg vom Leiterkopf, sonst ringsum)
		var away: Vector3 = lad.bottom - lad.top
		away.y = 0.0
		var dirs := [away.normalized()] if away.length() > 0.05 else []
		for k in 8:
			dirs.append(Vector3(sin(TAU * k / 8.0), 0, cos(TAU * k / 8.0)))
		var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
		for dv in dirs:
			var p: Vector3 = lad.bottom + dv * 5.0
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, wl + 4.0, p.z), Vector3(p.x, wl - 2.0, p.z), 1, s.exclude_rids())
			if sp.intersect_ray(q).is_empty():
				s.global_position = Vector3(p.x, wl - 1.3, p.z)
				s.velocity = Vector3.ZERO
				break
		await seconds(1.0)
		print("W1 LEITER nah: Lage %s schwimmt %s" % [_v(s.global_position), s.swimming])
	var ctl = m.controller
	var tt := 0.0
	var used := false
	while tt < 300.0:
		var d: Vector3 = lad.global_position - s.global_position
		d.y = 0.0
		s.look_yaw = atan2(-d.x, -d.z)
		s.look_pitch = 0.0
		Input.action_press("move_forward")
		Input.action_press("run")
		await get_tree().physics_frame
		tt += get_physics_process_delta_time()
		if d.length() < 2.5 and ctl.interact_target == lad:
			Input.action_release("move_forward")
			Input.action_release("run")
			var ev := InputEventAction.new()
			ev.action = &"interact"
			ev.pressed = true
			Input.parse_input_event(ev)
			used = true
			break
	Input.action_release("move_forward")
	Input.action_release("run")
	if not used:
		print("W1 ERGEBNIS LEITER nicht erreicht/angeboten nach %.0f s, Lage %s, Abstand %.1f m, Ziel %s" % [tt, _v(s.global_position),
			Vector2(lad.global_position.x - s.global_position.x, lad.global_position.z - s.global_position.z).length(),
			ctl.interact_target.name if ctl.interact_target else "-"])
		return
	await seconds(1.0)
	var t2 := 0.0
	while s.is_climbing() and t2 < 30.0:
		await get_tree().physics_frame
		t2 += get_physics_process_delta_time()
	await seconds(1.0)
	var ok := not s.swimming and s.is_on_floor() and s.global_position.y > wl + 0.3
	var sp2: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	for k in 8:
		var dv := Vector3(sin(TAU * k / 8.0), 0, cos(TAU * k / 8.0))
		var hs := []
		for r in [0.7, 1.2, 2.0]:
			var p: Vector3 = lad.top + dv * r
			var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.5, p + Vector3.DOWN * 1.5, 1, s.exclude_rids())
			var h := sp2.intersect_ray(q)
			hs.append(("%.2f" % (h.position.y - lad.top.y)) if h else "-")
		print("W1 LEITER Kopf-Umfeld Richtung %s: Boden relativ %s" % [_v(dv), hs])
	print("W1 ERGEBNIS LEITER %s: geschwommen %.0f s, geklettert %.1f s, Lage %s (Wasser %.2f), Boden %s, schwimmt %s" % [
		"HERAUS" if ok else "NICHT heraus", tt, t2, _v(s.global_position), wl, s.is_on_floor(), s.swimming])


func _v(p: Vector3) -> String:
	return "(%.1f,%.1f,%.1f)" % [p.x, p.y, p.z]
