extends "res://tests/test_gameplay.gd"
## DH2-RE1 (GAP §11): RE-1 TurnAt/TurnAtNearestPlayer warten nicht, RE-2 MoveToAlarm (Alarm frei beim Befehl, warten bis zur
## Ankunft, dann Umsehen 4; neuer Reiz unterwegs → wieder OnAlarm), RE-3 Investigate (Tätigkeit 21, warten bis zum Clipende).
## Je Befund Gegenprobe --re1=0.
##   tools\godot.cmd --headless -- --mission=a1_blizzard --autoplay=test_re1


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 300000:     # Netz ohne Cache: Minuten
		var mm := mission() as OrigMission
		if mm and mm.nav_ready and mm.squad and mm.squad.leader() and mm.runtime and not mm.runtime.in_cutscene:
			break
		await frames(1)
	var m := mission() as OrigMission
	check(m != null and m.nav_ready, "Mission geladen")
	isolate_enemies([])
	# Figur mit Originalfigur (Clip m_manipul1) auf ebenem Netz vor dem Trupp
	var s: Soldier = null
	for e in m.enemies:
		if e.alive and e.vehicle == null and e.mounted == null and e.model and e.model.body and e.model.body.has("m_manipul1"):
			s = e
			break
	check(s != null, "Gegner mit Originalfigur gefunden")
	var path := _straight_path(m)
	check(path.size() == 2, "Gerade Teststrecke auf dem Netz gefunden", str(path))
	if s == null or path.size() != 2:
		_finish()
		return
	for f in m.squad.members:
		f.set_physics_process(false)
		f.global_position = Vector3(-110, 30, -110)
	var b := s.get_node("EnemyBrain") as EnemyBrain
	var own := m.runtime.vm_for(s)
	if own:
		own.paused = true          # das eigene Skript der Figur schweigt
	s.set_physics_process(true)
	b.enabled = true
	b.suspended = false
	b.script_control = true
	b.zombie_mode = false
	await _turn(m, s, b, path)
	await _alarm(m, s, b, path)
	await _investigate(m, s, b, path)
	_finish()


## Zwei Netzpunkte 8 m auseinander mit geradem, ebenem Weg
func _straight_path(m: OrigMission) -> Array:
	var map: RID = m.get_world_3d().navigation_map
	var c := m.squad.leader().global_position
	for r in [0.0, 6.0, 12.0, 20.0, 30.0]:
		for i in 12:
			var a := NavigationServer3D.map_get_closest_point(map, c + Vector3(r, 0, 0).rotated(Vector3.UP, TAU * i / 12.0))
			for k in 12:
				var e := NavigationServer3D.map_get_closest_point(map, a + Vector3(8, 0, 0).rotated(Vector3.UP, TAU * k / 12.0))
				var d := a.distance_to(e)
				if d < 7.5 or absf(a.y - e.y) > 0.5:
					continue
				var p := NavigationServer3D.map_get_path(map, a, e, true)
				var ln := 0.0
				for n in p.size() - 1:
					ln += p[n].distance_to(p[n + 1])
				if p.size() >= 2 and p[p.size() - 1].distance_to(e) < 0.3 and ln < d + 0.2:
					return [a, e]
	return []


func _place(s: Soldier, b: EnemyBrain, at: Vector3, toward: Vector3) -> void:
	b.stop_moving()
	b.set_look_around(0)
	b.calm_down(false)
	s.global_position = at + Vector3.UP * 0.05
	s.velocity = Vector3.ZERO
	s.look_yaw = atan2(-(toward.x - at.x), -(toward.z - at.z))
	await frames(10)


func _vm(m: OrigMission, s: Soldier, src: String, vars: Dictionary) -> LsVM:
	var c := LsCompiler.compile(src, "re1")
	if not c.ok():
		check(false, "Testskript kompiliert", str(c.errors))
	var vm := LsVM.new(c, s, m.runtime)
	for k in vars:
		vm.vars[k] = vars[k]
	return vm


func _v(vm: LsVM, n: String) -> int:
	return int(vm.vars.get(n.to_upper(), vm.vars.get(n, 0)))


## Tickt das Skript mit der Physik, bis n ≥ 1 ist; Zeit in s, −1 = nicht innerhalb max_s
func _until(vm: LsVM, n: String, max_s: float) -> float:
	for i in int(max_s * 60.0):
		await frames(1)
		vm.tick(1.0 / 60.0)
		if _v(vm, n) >= 1:
			return (i + 1) / 60.0
	return -1.0


func _marker(m: OrigMission, nm: String, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	m.dynamic_root.add_child(n)
	n.global_position = at
	m.runtime.register_actor(nm, n)
	return n


func _turn(m: OrigMission, s: Soldier, b: EnemyBrain, path: Array) -> void:
	var side: Vector3 = path[0] + ((path[1] - path[0]) as Vector3).rotated(Vector3.UP, PI * 0.6)
	_marker(m, "re1_side", side)
	for fn in ["HUMAN_TurnAt(\"re1_side\");", "HUMAN_TurnAtNearestPlayer();"]:
		for re1 in ["0", "1"]:
			Game.cli["re1"] = re1
			b.script_look_at = Vector3.INF
			await _place(s, b, path[0], path[1])
			var vm := _vm(m, s, "Integer x;\n%s\nx = 1;\nDelay(100000);" % fn, {})
			vm.tick(0.0)
			if re1 == "1":
				check(_v(vm, "x") == 1, "RE-1: %s wartet nicht" % fn)
			else:
				check(_v(vm, "x") == 0 and vm.wait > 0.3, "Gegenprobe --re1=0: %s wartet 0,4 s" % fn, "%.2f" % vm.wait)
	Game.cli["re1"] = "1"
	# LookAround direkt nach TurnAt: die Drehung läuft trotzdem zu Ende
	await _place(s, b, path[0], path[1])
	b.script_look_at = Vector3.INF
	var vt := _vm(m, s, "HUMAN_TurnAt(\"re1_side\");\nHUMAN_LookAround(1);\nDelay(100000);", {})
	vt.tick(0.0)
	await seconds(1.0)
	var err := b.facing_error(side)
	check(err < 0.35, "RE-1: TurnAt + LookAround dreht zum Ziel", "Abweichung %.2f rad" % err)
	# Endlosschleife af3a_31: höchstens zwei Aufrufe je Takt
	var vl := _vm(m, s, "Label END:\nHUMAN_TurnAtNearestPlayer();\ngoto END;", {})
	vl.tick(0.0)
	var n0: int = m.runtime.calls.get("HUMAN_TURNATNEARESTPLAYER", 0)
	for i in 10:
		vl.tick(1.0 / 60.0)
	var n1: int = m.runtime.calls.get("HUMAN_TURNATNEARESTPLAYER", 0)
	check(n1 - n0 <= 20, "RE-1: Schleife nur aus TurnAtNearestPlayer verbraucht das Budget nicht", "%d Aufrufe in 10 Takten" % (n1 - n0))


func _alarm(m: OrigMission, s: Soldier, b: EnemyBrain, path: Array) -> void:
	const SRC := "Integer x;\nHUMAN_SetMODE_Run();\nHUMAN_MoveToAlarm();\nx = 1;\nDelay(100000);"
	b.alarm_mask = 1023
	b.script_alarm_enabled = true
	b.events_enabled = true
	for re1 in ["0", "1"]:
		Game.cli["re1"] = re1
		await _place(s, b, path[0], path[1])
		b.last_alarm_type = 0
		b._script_alarm(EnemyBrain.AL_SHOT, path[1])
		check(b._alarm_notified and b.last_alarm_type == EnemyBrain.AL_SHOT, "Alarmreiz gemeldet (re1=%s)" % re1)
		var vm := _vm(m, s, SRC, {})
		vm.tick(0.0)
		check(_v(vm, "x") == 0 and b.script_move_mode == Soldier.MoveMode.RUN, "MoveToAlarm wartet, Gangart aus dem Skript (re1=%s)" % re1)
		check(b._alarm_notified == (re1 == "0"), "RE-2: Alarm frei beim Befehl" if re1 == "1" else "Gegenprobe --re1=0: Alarm bleibt gesetzt")
		await frames(20)
		# neuer Reiz unterwegs (gleicher Ort, damit der Weg vergleichbar bleibt)
		b._script_alarm(EnemyBrain.AL_STEPS, path[1])
		var again := b.last_alarm_type == EnemyBrain.AL_STEPS
		check(again == (re1 == "1"), "RE-2: neuer Reiz unterwegs löst wieder OnAlarm aus" if re1 == "1"
			else "Gegenprobe --re1=0: neuer Reiz unterwegs ohne OnAlarm")
		var t: float = await _until(vm, "x", 15.0)
		var d := s.global_position.distance_to(path[1])
		check(t > 0.3 and d < 1.6, "Skript läuft erst nach der Ankunft weiter (re1=%s)" % re1, "%.1f s, Abstand %.2f m" % [t, d])
		check(b.look_around == (4 if re1 == "1" else 0), "RE-2: Umsehen Stufe 4 nach der Ankunft" if re1 == "1"
			else "Gegenprobe --re1=0: kein Umsehen", str(b.look_around))
	var y0 := s.look_yaw
	var span := 0.0
	for i in 180:
		await frames(1)
		span = maxf(span, absf(angle_difference(y0, s.look_yaw)))
	check(span > 0.4, "RE-2: Figur sieht sich am Alarmort um", "%.2f rad" % span)


func _investigate(m: OrigMission, s: Soldier, b: EnemyBrain, path: Array) -> void:
	_marker(m, "re1_inv", path[1])
	var body: BodyAnim = s.model.body
	var ln := BodyAnim.clip_length("m_manipul1")
	check(ln > 0.0, "Clip m_manipul1 vorhanden", "%.2f s" % ln)
	for re1 in ["0", "1"]:
		Game.cli["re1"] = re1
		await _place(s, b, path[0], path[1])
		m.runtime.activity_log.clear()
		var vm := _vm(m, s, "Integer x;\nHUMAN_Investigate(\"re1_inv\");\nx = 1;\nDelay(100000);", {})
		vm.tick(0.0)
		var t_start := -1.0
		var t_x := -1.0
		var played := 0
		for i in 60 * 20:
			await frames(1)
			vm.tick(1.0 / 60.0)
			if t_start < 0.0 and not m.runtime.activity_log.is_empty():
				t_start = i / 60.0
			if body.oneshot == "m_manipul1":
				played += 1
			if _v(vm, "x") >= 1:
				t_x = i / 60.0
				break
		if re1 == "1":
			check(t_start > 0.3 and s.global_position.distance_to(path[1]) < 1.6, "RE-3: Tätigkeit 21 beginnt am Frame",
				"nach %.1f s, Abstand %.2f m, %s" % [t_start, s.global_position.distance_to(path[1]), str(m.runtime.activity_log)])
			check(played / 60.0 > ln * 0.8, "RE-3: Clip m_manipul1 läuft durch", "%.2f von %.2f s" % [played / 60.0, ln])
			check(t_x > 0.0 and absf(t_x - t_start - ln) < 0.2, "RE-3: Skript wartet bis zum Ende der Tätigkeit",
				"%.2f s, Clip %.2f s" % [t_x - t_start, ln])
		else:
			check(played == 0 and m.runtime.activity_log.is_empty(), "Gegenprobe --re1=0: keine Tätigkeit")
	Game.cli.erase("re1")
