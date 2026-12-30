extends "res://tests/test_gameplay.gd"
## DH2-ARK2 Gruppe 2: Formationen (R-12), Stellungen selbst besetzen (R-14), Gangart Guard (R-5), je mit Gegenprobe des Schalters.
##   tools\godot.cmd --headless -- --mission=af1_spaghetti_airport --autoplay=test_ark2b

var m: OrigMission
var rt: LsRuntime
var lead: Soldier
var foes: Array = []         ## vier Gegner mit angehaltenem Skript


func _run() -> void:
	for i in 6000:
		if mission() and mission().squad and mission().squad.leader() and mission().nav_ready:
			break
		await get_tree().process_frame
	m = mission() as OrigMission
	rt = m.runtime
	m.finished = true
	if rt.in_cutscene:
		rt.end_cutscene()
	await seconds(2.0)
	lead = m.squad.leader()
	for s in m.squad.members:
		s.max_health = 100000.0
		s.health = s.max_health
		s.set_physics_process(false)
	for e in m.enemies:
		if foes.size() < 4 and e.alive and e.vehicle == null and e.mounted == null and rt.vm_for(e) and e.has_node("EnemyBrain"):
			var b := e.get_node("EnemyBrain") as EnemyBrain
			rt.vm_for(e).paused = true
			b.perception.set_physics_process(false)
			b.enabled = true
			b.suspended = false
			foes.append(e)
	check(foes.size() == 4, "vier Gegner gefunden")
	if foes.size() == 4:
		_far_slots()
		if String(Game.current_mission_id) == "af1_spaghetti_airport":      # a4 prüft nur die Plätze am Wasser
			_formation()
			await _guard()
			await _post()
	for k in ["form2", "guard2", "post2"]:
		Game.cli.erase(k)
	_finish()


func _call(name_: String, args: Array) -> void:
	rt.call_api(rt.vm_for(foes[0]), name_, args)


func _formation() -> void:
	var vm := rt.vm_for(foes[0])
	for i in 4:
		vm.vars["ARK%d" % i] = foes[i]
	var v := func(i): return ["var", "ARK%d" % i]
	_call("FORMATION_CREATE", [v.call(0)])
	var f: Dictionary = rt.formations[foes[0]]
	check(f["type"] == "arrowsharp" and is_equal_approx(f["scale"], 2.5), "Standard: scharfer Pfeil, 2,5 m", "%s %.1f" % [f["type"], f["scale"]])
	for i in [1, 2, 3]:
		_call("FORMATION_ADDMEMBER", [v.call(i), v.call(0)])
	_call("FORMATION_SETSCALE", [v.call(0), ["num", 500]])
	check(is_equal_approx(f["scale"], 5.0), "SetScale 500 = 5 m", "%.1f" % f["scale"])
	_call("FORMATION_DELMEMBER", [v.call(1)])
	check((f["members"] as Array)[1] == foes[2], "nach DelMember behalten die übrigen ihren Platz")
	_call("FORMATION_ADDMEMBER", [v.call(1), v.call(0)])
	check((f["members"] as Array)[0] == foes[1], "AddMember nimmt den ersten freien Platz")
	var types := LsRuntime.FORM_SLOTS.keys()
	check(types.size() == 6 and types.all(func(t): return LsRuntime.FORM_SLOTS[t].size() == 5), "sechs Muster mit je sechs Plätzen")
	rt._form_slots(foes[0], f)
	var b := foes[1].get_node("EnemyBrain") as EnemyBrain
	var basis := Basis(Vector3.UP, (foes[0] as Soldier).look_yaw)
	var slot: Vector3 = foes[0].global_position + basis * Vector3(-5, 0, 5)
	var goal := b.reachable_point(slot)
	check(goal.is_finite() and b._script_target.distance_to(goal) < 1.0, "Mitglied 1 läuft zum Platz links hinten", "%s / %s" % [b._script_target, goal])
	_call("FORMATION_DESTROY", [v.call(0)])
	Game.cli["form2"] = "0"
	_call("FORMATION_CREATE", [v.call(0)])
	check(rt.formations[foes[0]]["type"] == "line", "--form2=0: alter Standard")
	_call("FORMATION_DESTROY", [v.call(0)])
	Game.cli["form2"] = "1"
	for i in [1, 2, 3]:
		(foes[i].get_node("EnemyBrain") as EnemyBrain).stop_moving()


## 30- und 45-m-Plätze (a3): in 24 Richtungen nur begehbare, trockene Ziele; gar keins = stehen bleiben
func _far_slots() -> void:
	var b := foes[1].get_node("EnemyBrain") as EnemyBrain
	var n := {"voll": 0, "naeher": 0, "keins": 0, "schlecht": 0}
	var map := b.agent.get_navigation_map()
	for sc: float in [30.0, 45.0]:
		for i in 24:
			var off := Vector3(0, 0, -sc).rotated(Vector3.UP, TAU * i / 24.0)
			var from: Vector3 = foes[0].global_position
			var q := rt._form_goal(b, from, off)
			if not q.is_finite():
				n["keins"] += 1
				continue
			n["voll" if Vector2(q.x - from.x - off.x, q.z - from.z - off.z).length() <= 4.0 else "naeher"] += 1
			for p in AIBrain.nav_path(map, foes[1].global_position, q):
				if m.water_level_at(p) > p.y + 1.1:
					n["schlecht"] += 1
					break
	check(n["voll"] + n["naeher"] > 0 and n["schlecht"] == 0, "30/45 m: kein Platz und kein Weg durch tiefes Wasser", str(n))
	# unerreichbar in jeder Stufe (weit außerhalb des Netzes): kein Laufbefehl, Figur bleibt stehen
	b.stop_moving()
	b._script_target = Vector3.INF
	var f := {"type": "arrowsharp", "scale": 4000.0, "members": [foes[1]]}
	rt._form_slots(foes[0], f)
	check(not b.has_move_target() and not b._script_target.is_finite(), "unerreichbarer Platz: kein Laufbefehl")


func _guard() -> void:
	var s := foes[0] as Soldier
	for sw in ["1", "0"]:
		Game.cli["guard2"] = sw
		_call("HUMAN_SETMODE_GUARD", [])
		check(s.guard_gait == (sw == "1") and s.move_mode == Soldier.MoveMode.WALK, "--guard2=%s: Tempo bleibt Gehen, Kennung %s" % [sw, s.guard_gait])
		check(is_equal_approx(Perception.orig_gait_factor(s), 1.2) == (sw == "1"), "--guard2=%s: Sichtstufe" % sw, "%.2f" % Perception.orig_gait_factor(s))
	Game.cli["guard2"] = "1"
	_call("HUMAN_SETMODE_GUARD", [])
	var b := s.get_node("EnemyBrain") as EnemyBrain
	b.script_control = true
	var home := s.global_position
	for w in rt.waypoints:
		var n := rt.waypoints[w] as Node3D
		if n and n.global_position.distance_to(home) > 8.0 and n.global_position.distance_to(home) < 30.0 and b.reachable_point(n.global_position).is_finite():
			b.script_move(b.reachable_point(n.global_position))
			break
	await seconds(1.5)
	var body = s.model.body
	check(body != null and body.mode == 4, "beim Gehen läuft der Guard-Clip", "Gangart %s, Clip %s" % [body.mode if body else -1, body.clip if body else ""])
	_call("HUMAN_SETMODE_WALK", [])
	check(not s.guard_gait, "HUMAN_SETMODE_Walk beendet Guard")
	b.stop_moving()


## Gegner 3 m neben einer Stellung, Feind 20 m vor dem Rohr
func _post() -> void:
	var s := foes[3] as Soldier
	var b := s.get_node("EnemyBrain") as EnemyBrain
	b.script_control = false
	b.stationary = false
	b.sniper_enabled = false
	b.zombie_mode = false
	b.ai_mode = EnemyBrain.Mode.DEFENSIVE
	s.set_physics_process(true)
	var emp = null
	for e in get_tree().get_nodes_in_group("emplacements"):
		if not e.can_ai_mount(s):
			continue
		var near := b.reachable_point(e.gunner_spot())
		if not near.is_finite() or near.distance_to(e.gunner_spot()) > 1.5:
			continue
		s.global_position = near + Vector3.UP * 0.1
		var yaw: float = e._rest_angles().x
		lead.global_position = e.gunner_spot() + Vector3(-sin(yaw), 0, -cos(yaw)) * 20.0
		if b._covers(lead.global_position, e):
			emp = e
			break
	check(emp != null, "freie Stellung mit Schussfeld gefunden")
	if emp == null:
		return
	b.home_pos = s.global_position
	b.perception.awareness = {lead: 1.0}
	b.perception.last_known[lead] = lead.global_position
	b.target = lead
	check(b._find_post() == emp, "Stellung gewählt")
	var at: Vector3 = lead.global_position
	b.perception.last_known[lead] = s.global_position + (at - s.global_position).normalized() * 8.0
	check(b._find_post() == null, "Feind näher als 12 m: keine Stellung")
	b.perception.last_known[lead] = at
	b.home_pos = s.global_position + Vector3(500, 0, 0)
	check(b._find_post() == null, "außerhalb des Postenradius: keine Stellung")
	b.home_pos = s.global_position
	Game.cli["post2"] = "0"
	b._post_cd = 0.0
	check(not b._post_tick(0.1) and b._post == null, "--post2=0: keine eigene Wahl")
	Game.cli["post2"] = "1"
	b.ai_mode = EnemyBrain.Mode.AGGRESSIVE
	b._post_cd = 0.0
	check(not b._post_tick(0.1), "aggressiv: keine Stellung")
	b.ai_mode = EnemyBrain.Mode.DEFENSIVE
	b._post_cd = 0.0
	for i in 5:
		if s.mounted == null:      # danach führt _mounted_tick
			b._post_tick(0.1)
	check(s.mounted == emp, "Gegner besetzt die Stellung")
	b.perception.awareness = {}
	b.target = null
	b._mounted_tick(44.0)
	check(s.mounted == emp, "44 s ohne Feind: bleibt")
	b._mounted_tick(2.0)
	check(s.mounted == null and b._post == null, "nach 45 s ohne Feind verlassen")
