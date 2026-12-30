extends "res://tests/test_gameplay.gd"
## DH2-ARK2 Gruppe 1: Skriptbefehle nach docs/GAP §12.6 (R-10, R-11, R-13, R-14, R-15, A2-2, A2-3).
##   tools\godot.cmd --headless -- --mission=a2_erkundung --autoplay=test_ark2
##   tools\godot.cmd --headless -- --mission=a3_rendezvous --autoplay=test_ark2     (Car_1–6 am DeAlarm-Punkt)

var m: OrigMission
var rt: LsRuntime
var lead: Soldier


func _run() -> void:
	for i in 6000:
		if mission() and mission().squad and mission().squad.leader() and mission().nav_ready:
			break
		await get_tree().process_frame
	m = mission() as OrigMission
	rt = m.runtime
	m.finished = true
	for s in m.squad.members:
		s.max_health = 100000.0
		s.health = s.max_health
	if rt.in_cutscene:
		rt.end_cutscene()
	await seconds(2.0)
	lead = m.squad.leader()
	lead.set_physics_process(false)
	if rt.actors.has("CAR_1"):
		await _cars()
	else:
		var s := rt.actors["STATIC_1"] as Soldier
		var b := _wake(s)
		await _slung(s, b)
		await _loop(s, b)
		await _wait(s, b)
		_random(s, b)
		_scientists()
		await _runner()
	_finish()


## Figur wach, eigenes Skript angehalten, blind
func _wake(s: Soldier) -> EnemyBrain:
	var b := s.get_node("EnemyBrain") as EnemyBrain
	rt.vm_for(s).paused = true
	b.perception.set_physics_process(false)
	b.enabled = true
	b.suspended = false
	b.script_control = true
	b.set_state(EnemyBrain.State.GUARD)
	b.stop_moving()
	s.set_physics_process(true)
	return b


## R-10: False hängt die Waffe weg, True nimmt sie in die Hand, beides ohne Anschlag
func _slung(s: Soldier, b: EnemyBrain) -> void:
	var vm := rt.vm_for(s)
	s.aiming = true
	rt.call_api(vm, "HUMAN_WEAPONONARM", [["num", 0]])
	await frames(5)
	check(s.weapon_slung and not s.aiming and Perception.weapon_hold(s) == Perception.WeaponHold.AWAY, "WeaponOnArm(False): Waffe weg, kein Anschlag")
	check(not s.model._weapon_mesh.visible, "Waffe nicht in der Hand")
	# Static_1 trägt nur eine Pistole; auf die Schulter gehört eine Langwaffe
	var rifle: Weapon = lead.weapons[WeaponData.Slot.PRIMARY]
	lead.select_slot(WeaponData.Slot.PRIMARY)
	lead.weapon_slung = true
	check(rifle != null and lead.current_weapon() == rifle and OrigHud.shoulder_weapon(lead) == rifle, "weggehängte Langwaffe hängt auf der Schulter")
	lead.weapon_slung = false
	check(bool(s.serialize()["slung"]), "steht im Spielstand")
	rt.call_api(vm, "HUMAN_WEAPONONARM", [["num", 1]])
	await frames(5)
	check(not s.weapon_slung and not s.aiming and s.model._weapon_mesh.visible, "WeaponOnArm(True): Waffe in der Hand, kein Anschlag")
	s.weapon_slung = true
	b.enabled = false
	s.aiming = true
	await frames(5)
	check(not s.weapon_slung, "Zielen holt die Waffe von der Schulter")
	s.aiming = false
	b.enabled = true


## Netzpunkt 8–25 m entfernt mit Weg dorthin
func _far(s: Soldier, b: EnemyBrain) -> Vector3:
	for w in rt.waypoints:
		var n := rt.waypoints[w] as Node3D
		var d := n.global_position.distance_to(s.global_position) if n else 0.0
		if d > 8.0 and d < 25.0:
			var p := b.reachable_point(n.global_position)
			if p.is_finite():
				return p
	return Vector3.INF


func _tracks_of(s: Soldier) -> int:
	return rt.anim._tracks.filter(func(t): return t["target"] == s).size()


## R-13: Schleife läuft beim Skriptweg weiter, Einmalclip endet beim Gehen, leerer Name beendet
func _loop(s: Soldier, b: EnemyBrain) -> void:
	var vm := rt.vm_for(s)
	var home := s.global_position
	for loop in [1, 0]:
		s.global_position = home
		var goal := _far(s, b)
		check(goal.is_finite(), "Ziel für den Skriptweg gefunden", str(goal))
		b.script_move(goal)
		rt.call_api(vm, "HUMAN_SETANIM", [["str", "%%vedecjde"], ["num", 250], ["num", 250], ["num", loop]])
		check(_tracks_of(s) == 1, "SetAnim gestartet (Schleife %d)" % loop)
		await seconds(1.5)
		var v := Vector2(s.velocity.x, s.velocity.z).length()
		check(v > 0.4 and (_tracks_of(s) == 1) == (loop == 1), "beim Gehen läuft %s" % ("die Schleife weiter" if loop else "der Einmalclip nicht weiter"),
			"%.1f m/s, %d Spuren" % [v, _tracks_of(s)])
		rt.call_api(vm, "HUMAN_SETANIM", [["str", ""], ["num", 250], ["num", 250], ["num", 1]])
		check(_tracks_of(s) == 0, "SetAnim mit leerem Namen beendet")
	b.stop_moving()
	s.global_position = home


## R-15: beim Warten zum aktiven Soldaten drehen
func _wait(s: Soldier, b: EnemyBrain) -> void:
	var vm := rt.vm_for(s)
	lead.global_position = s.global_position + Vector3(30, 0, 0)
	for turn in [0, 1]:
		s.look_yaw = PI * 0.5        # Blick nach Westen, Spieler steht im Osten
		rt.call_api(vm, "HUMAN_SETWAITFORPLAYER", [["num", 1], ["num", 12], ["num", 8], ["num", turn]])
		b.script_move(_far(s, b))
		await seconds(2.0)
		var err := b.facing_error(lead.global_position)
		check(b._waiting_player and (err < 0.2) == (turn == 1), "SetWaitForPlayer Argument 4 = %d: %s" % [turn, "dreht zum Spieler" if turn else "dreht nicht"],
			"%.2f rad" % err)
	rt.call_api(vm, "HUMAN_SETWAITFORPLAYER", [["num", 0], ["num", 12], ["num", 8], ["num", 0]])
	b.stop_moving()


## R-11: Zufallsknoten nach Weglänge ab dem aktuellen Knoten, ohne Knoten geht es sofort weiter
func _random(s: Soldier, b: EnemyBrain) -> void:
	var cp := rt.checkpoints
	var start := cp.nearest_node(s.global_position, LsRuntime.CHECKPOINT_SNAP)
	var near := cp.nodes_within(start, 12.0)
	check(start >= 0 and not near.is_empty(), "Wegknoten in 12 m Weglänge", "%d ab Knoten %d" % [near.size(), start])
	var worst := 0.0
	for n in near:
		var ids: Array = cp.route_nodes(start, n).get("nodes", [])
		var ln := 0.0
		for i in ids.size() - 1:
			ln += (cp.base_pos[ids[i]] as Vector3).distance_to(cp.base_pos[ids[i + 1]])
		worst = maxf(worst, ln)
	check(worst <= 12.01, "kein Knoten weiter als 12 m Weg", "%.1f m" % worst)
	b.home_pos = s.global_position + Vector3(200, 0, 0)       # der Posten darf keine Rolle spielen
	var r = rt.call_api(rt.vm_for(s), "HUMAN_MOVERANDOMRADIUS", [["num", 12]])
	check(r is Dictionary and near.any(func(n): return b._script_target.is_equal_approx(cp.base_pos[n])), "MoveRandomRadius läuft einen dieser Knoten an")
	b.stop_moving()
	check(rt.call_api(rt.vm_for(s), "HUMAN_MOVERANDOMRADIUS", [["num", 0.01]]) == null, "ohne Knoten im Radius wartet das Skript nicht")
	b.home_pos = s.global_position


## A2-3: Static_11–13 bleiben bei gesehenem Spieler beim Skript und schießen nicht
func _scientists() -> void:
	for i in [11, 12, 13]:
		var s := rt.actors["STATIC_%d" % i] as Soldier
		var b := _wake(s)
		b.stimuli_registered = true
		b.events_enabled = true
		b.script_alarm_enabled = true
		b.alarm_mask = 0x3FF
		b._on_detected(lead)
		for k in 30:
			b._physics_process(1.0 / 60.0)
		check(b.script_control and b.state == EnemyBrain.State.GUARD and not s.trigger, "Static_%d kämpft nicht selbst" % i, b.state_name())


## A2-2: echter Ablauf von Static_1 – Alarm, Knopf 7, EndScript, danach sucht die KI
func _runner() -> void:
	var s := rt.actors["STATIC_1"] as Soldier
	var b := _wake(s)
	var vm := rt.vm_for(s)
	lead.global_position = s.global_position + Vector3(0, 60, 0)
	b.stimuli_registered = true
	b.events_enabled = true
	b.script_alarm_enabled = true
	b.alarm_mask = 0x3FF
	b._alarm_notified = false
	vm.paused = false
	b._script_alarm(EnemyBrain.AL_SHOT, s.global_position + Vector3(3, 0, 0))
	var t := 0.0
	while b.script_control and t < 90.0:
		await seconds(0.5)
		t += 0.5
	var knob := (rt.waypoints.get("ALARM_7", rt.waypoints.get("alarm_7")) as Node3D)
	check(not b.script_control, "Static_1 gibt nach dem Knopf an die KI ab", "nach %.0f s" % t)
	check(knob != null and s.global_position.distance_to(knob.global_position) < 3.0, "Übergabe am Knopf",
		"%.1f m" % (s.global_position.distance_to(knob.global_position) if knob else -1.0))
	check(b.state == EnemyBrain.State.SEARCH, "die KI sucht am Alarmort", b.state_name())


## ARCTIC3: OnAlarmDone führt Car_1–6 zu CarN_DeAlarm mit Blick zu dummy_CarN_see
func _cars() -> void:
	var list := []
	for i in range(1, 7):
		var s := rt.actors["CAR_%d" % i] as Soldier
		var at := rt.find_frame("Car%d_DeAlarm" % i)
		var see := rt.find_frame("dummy_Car%d_see" % i)
		check(s != null and at != null and see != null, "Car_%d: Figur, DeAlarm-Punkt und Blickziel vorhanden" % i)
		if s == null or at == null or see == null:
			continue
		var b := _wake(s)
		if s.vehicle:
			(s.vehicle as Vehicle).leave(s)
		s.global_position = b.reachable_point(at.global_position + Vector3(4, 0, 0)) if b.reachable_point(at.global_position + Vector3(4, 0, 0)).is_finite() \
			else at.global_position
		var vm := rt.vm_for(s)
		vm.paused = false
		vm.fire("ONALARMDONE")
		list.append([i, s, b, at, see])
	await seconds(25.0)
	for e in list:
		var d: float = (e[1] as Soldier).global_position.distance_to((e[3] as Node3D).global_position)
		var err: float = (e[2] as EnemyBrain).facing_error((e[4] as Node3D).global_position)
		check(d < 1.6 and err < 0.4, "Car_%d steht am DeAlarm-Punkt und blickt zum Ziel" % e[0], "%.1f m, %.2f rad" % [d, err])
