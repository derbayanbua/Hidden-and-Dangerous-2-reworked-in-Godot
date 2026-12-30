extends "res://tests/test_gameplay.gd"
## DH2-WAT1 (ARCTIC3, Hafen): Kameraden werden beim Abstandhalten nicht über die Deckkante geschoben, und der Spieler
## kommt über beide Kaitreppen wieder aus dem Wasser.
##   tools\godot.cmd --headless -- --mission=a3_rendezvous --autoplay=test_wat1

var m: OrigMission


func _put(s: Soldier, p: Vector3) -> void:
	s.global_position = p
	s.velocity = Vector3.ZERO


func _face(s: Soldier, p: Vector3) -> void:
	var d := p - s.global_position
	s.look_yaw = atan2(-d.x, -d.z)
	s.look_pitch = 0.0


func _press(action: String) -> void:
	for p in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = p
		Input.parse_input_event(ev)


func _run() -> void:
	for i in 6000:
		if mission() and mission().squad and mission().squad.leader() and mission().nav_ready:
			break
		await get_tree().process_frame
	m = mission() as OrigMission
	m.finished = true
	if m.runtime.in_cutscene:
		m.runtime.end_cutscene()
	await seconds(3.0)
	isolate_enemies([])
	for s in m.squad.members:
		s.max_health = 100000.0
		s.health = s.max_health
	await _edge()
	for st in [["West", -15.75, -7.0], ["Ost", 10.9, 3.0]]:
		await _stairs(st[0], st[1], st[2])
	_finish()


## Kamerad folgt auf dem Deck die Kante entlang, 0,9 m neben seinem Weg steht der Anführer (Lage aus dem Löserlauf).
func _edge() -> void:
	var lead := m.squad.leader()
	var mate: Soldier = m.squad.members.filter(func(x): return x != lead)[0]
	var b: SquadBrain = m.squad.brain_of(mate)
	var fell := 0
	var past := 0
	for z in [-149.31, -149.2, -149.1]:
		_put(lead, Vector3(-17.06, 0.6, z))
		_put(mate, Vector3(-13.0, 0.9, -148.5))
		await seconds(0.5)
		b.set_order(SquadBrain.Order.FOLLOW)
		b._unstick_stage = 1            # festes Laufziel statt des Formationsplatzes
		b._unstick_target = Vector3(-20.3, 0.6, -148.5)
		b._unstick_time = 30.0
		var t := 0.0
		while t < 25.0 and mate.global_position.y > -0.6 and mate.global_position.x > -19.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
		fell += int(mate.global_position.y < -0.6)
		past += int(mate.global_position.x <= -19.0)
		print("WAT1 Kante, Anführer z %.2f: Kamerad nach %.1f s %s" % [z, t, mate.global_position])
	check(fell == 0, "Abstandhalten schiebt niemanden über die Deckkante", "%d von 3 gefallen" % fell)
	check(past == 3, "Kamerad kommt am stehenden Anführer vorbei", "%d von 3" % past)


## Wie ein Spieler: auf die Treppe zuschwimmen, Leertaste, weitergehen.
func _stairs(label: String, x: float, to_x: float) -> void:
	var s := m.squad.leader()
	var ok := 0
	for z in [-132.6, -132.3, -132.0, -131.7, -131.4]:
		_put(s, Vector3(x, -3.98, z))
		await frames(30)
		for k in 3:
			_face(s, Vector3(to_x, 0, z))
			Input.action_press("move_forward")
			await seconds(1.5)
			if s.swimming:
				_press("stance_stand")
			await seconds(3.0)
			if not s.swimming and s.is_on_floor():
				break
		for k in 480:                       # Rampe hinauf bis auf den Kai
			if s.global_position.y > 1.4:
				break
			await get_tree().physics_frame
		await seconds(0.5)
		Input.action_release("move_forward")
		await seconds(0.5)
		var out := not s.swimming and s.is_on_floor() and s.global_position.y > 1.0
		ok += int(out)
		print("WAT1 Treppe %s z %.1f: %s %s" % [label, z, "oben" if out else "nicht heraus", s.global_position])
	check(ok == 5, "Kaitreppe %s führt aus dem Wasser" % label, "%d von 5" % ok)
