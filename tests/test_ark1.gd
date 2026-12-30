extends "res://tests/test_gameplay.gd"
## DH2-ARK1: Arktis-Verhalten nach Skript und Daten (docs/GAP: A3-1, A4-2, ARC-3, R-6, R-7, R-9).
##   tools\godot.cmd --headless -- --mission=a3_rendezvous --autoplay=test_ark1     (Tele_1–5)
##   tools\godot.cmd --headless -- --mission=a4_eisberg --autoplay=test_ark1        (alles Übrige)

var m: OrigMission
var rt: LsRuntime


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
	await seconds(3.0)
	if rt.actors.has("TELE_1"):
		await _teleport()
	else:
		_sleepers()
		_camera()
		await _guard()
		_death_cry()
		_handover()
		await _search_end()
		await _deck_edge()
		await _one_shot_kill()
	_finish()


func _brain_of(s: Soldier) -> EnemyBrain:
	return s.get_node("EnemyBrain") as EnemyBrain


## ARCTIC3: der Posten zieht mit dem Teleport um
func _teleport() -> void:
	var s := rt.actors["TELE_1"] as Soldier
	var b := _brain_of(s)
	var spawn := b.home_pos
	var goal: Node3D = null
	var goal_name := ""
	for w in rt.waypoints:
		var n := rt.waypoints[w] as Node3D
		if n and n.global_position.distance_to(spawn) > 15.0:
			goal = n
			goal_name = String(w)
			break
	check(goal != null, "Wegpunkt für den Teleport gefunden", goal_name)
	var vm := rt.vm_for(s)
	vm.vars["ARK1_ME"] = s
	rt.call_api(vm, "FRM_TELEPORTNEARCHECKPOINT", [["var", "ARK1_ME"], ["str", goal_name]])
	check(b.home_pos.is_equal_approx(goal.global_position), "Tele_1: Posten = Teleportziel, nicht mehr der Spawn",
		"%.1f m vom Ziel, Spawn %.1f m entfernt" % [b.home_pos.distance_to(goal.global_position), spawn.distance_to(b.home_pos)])
	vm.paused = true
	b.perception.set_physics_process(false)
	b.suspended = false
	b.script_control = false
	b.set_state(EnemyBrain.State.GUARD)
	await seconds(3.0)
	check(not b.has_move_target() or b._move_target.distance_to(goal.global_position) < 1.0, "Tele_1 läuft nach dem Wecken nicht zum Spawn",
		str(b._move_target))


## ARCTIC4: Skripthaltung gilt schon im Schlaf
func _sleepers() -> void:
	for i in [1, 2, 3]:
		var s := rt.actors.get("AG_IN_%d" % i) as Soldier
		var b := _brain_of(s) if s else null
		check(b != null and b.suspended and s.stance == Soldier.Stance.CROUCH, "AG_In_%d schläft in der Hocke" % i,
			"ruht %s, Haltung %d" % [b.suspended, s.stance] if b else "fehlt")


## SetCameraFrameSlide: schwenkt mit Argument 2 °/s, Lage bleibt, am Ziel folgt der Blick sofort
func _camera() -> void:
	var cam := Node3D.new()
	var goal := Node3D.new()
	m.add_child(cam)
	m.add_child(goal)
	cam.global_position = Vector3(0, 50, 0)
	goal.global_position = Vector3(10, 50, 0)        # 90° rechts vom Startblick (−Z)
	rt.auto_skip = true
	rt.in_cutscene = true
	rt._cam_frame = cam
	rt._cut_cam.global_transform = cam.global_transform
	var vm := rt.vms[0] as LsVM
	vm.vars["ARK1_SEE"] = goal
	rt.call_api(vm, "FRM_SETCAMERAFRAMESLIDE", [["var", "ARK1_SEE"], ["num", 25]])
	for i in 20:
		rt._process(0.05)
	var a1 := rad_to_deg((-rt._cut_cam.global_basis.z).angle_to(Vector3.FORWARD))
	check(absf(a1 - 25.0) < 1.0, "Kameraschwenk: 25° nach 1 s", "%.1f°" % a1)
	for i in 60:
		rt._process(0.05)
	var a2 := rad_to_deg((-rt._cut_cam.global_basis.z).angle_to(Vector3.RIGHT))
	check(a2 < 0.5 and rt._cam_turn < 0.0, "Kameraschwenk: Ziel nach 4 s erreicht, danach sofortiges Folgen", "%.2f° Rest" % a2)
	check(rt._cut_cam.global_position.is_equal_approx(cam.global_position), "Kamera fährt nicht")
	rt.in_cutscene = false
	rt._cam_frame = null
	rt._cam_target = null
	cam.queue_free()
	goal.queue_free()


var _s: Soldier
var _b: EnemyBrain
var _vm: LsVM


## Skriptfigur mit OnAlarmDone, Skript angehalten, Wahrnehmung aus
func _pick() -> void:
	for e in m.enemies:
		var s := e as Soldier
		var vm := rt.vm_for(s)
		if s.alive and vm and vm.code.handlers.has("ONALARMDONE") and s.vehicle == null and s.mounted == null and s != rt.actors.get("AG_IN_1"):
			var b := _brain_of(s)
			if b.enabled and b.reachable_point(s.global_position + Vector3(4, 0, 0)).is_finite():
				_s = s
				_b = b
				_vm = vm
				break
	_vm.paused = true
	_b.perception.set_physics_process(false)
	_b.suspended = false
	_b.stationary = false
	_b.stimuli_registered = true
	_b.events_enabled = true
	_b.script_alarm_enabled = true
	_b.alarm_mask = 0x3FF
	print("ARK1 Figur ", _s.name)


func _calm() -> void:
	_b.perception.awareness.clear()
	_b.perception.visible_now.clear()
	_b.target = null
	_b._alarm_notified = false
	_b.script_control = true
	_b.set_state(EnemyBrain.State.GUARD)
	_b.stop_moving()
	_b.home_pos = _s.global_position


## ARC-3: Skriptblick, Umsehen und Liegen gelten in der eigenen Wache
func _guard() -> void:
	_pick()
	_calm()
	_b.script_control = false
	_b.home_yaw = _s.look_yaw
	var aim := _s.look_yaw + 2.0
	_b.script_look_at = _s.global_position + Vector3(-sin(aim), 0, -cos(aim)) * 20.0
	_b.script_stance = Soldier.Stance.PRONE
	await seconds(4.0)
	check(absf(angle_difference(_s.look_yaw, aim)) < 0.1, "Wache hält den Skriptblick", "%.2f rad daneben" % angle_difference(_s.look_yaw, aim))
	check(_s.stance == Soldier.Stance.PRONE, "Wache bleibt nach Skript liegen", str(_s.stance))
	Game.cli["arc3"] = "0"
	await seconds(4.0)
	check(_s.stance != Soldier.Stance.PRONE and absf(angle_difference(_s.look_yaw, aim)) > 0.5, "--arc3=0: Gegenprobe (steht auf, blickt zur Grundrichtung)")
	Game.cli.erase("arc3")
	_b.script_look_at = Vector3.INF
	_b.script_stance = Soldier.Stance.STAND


## ARC-4: Ein Todesschrei mit bekanntem Schützen weckt einen Ruhenden nicht; angemeldet wartet der Reiz bis nach dem Wecken.
func _death_cry() -> void:
	var lead := m.squad.leader()
	var mate := m.enemies.filter(func(e): return e != _s and e.alive and e.team == _s.team)[0] as Soldier
	var range0 := _b.perception.hear_range
	var attacker0: Node = mate.last_attacker
	_b.perception.hear_range = 100000.0
	mate.set_meta("_death_cry", true)
	mate.set_meta("_death_ms", Time.get_ticks_msec())
	mate.last_attacker = lead
	for reg in [false, true]:
		var how := "angemeldet" if reg else "abgemeldet"
		_calm()
		_b.script_control = false
		_b.suspended = true
		_b.stimuli_registered = reg
		_b._on_any_death(mate, lead)
		check(_b.suspended and _b.state == EnemyBrain.State.GUARD and _b.target == null, "Todesschrei, ruhend, %s: bleibt ruhend" % how, _b.state_name())
		_b.suspended = false
		_b.script_control = true
		rt.on_end_script(_vm)
		if reg:
			check(_b.last_alarm_type == EnemyBrain.AL_DEATHCRY and _b.state == EnemyBrain.State.SEARCH \
				and _b.alarm_pos.distance_to(mate.global_position) < 0.1, "nach dem Wecken: geht dem Todesschrei nach", _b.state_name())
		else:
			check(_b.state == EnemyBrain.State.GUARD, "nach dem Wecken ohne Anmeldung: keine Reaktion", _b.state_name())
	_b.stimuli_registered = true
	_calm()
	_b._on_any_death(mate, lead)
	check(_b._alarm_notified and _b.last_alarm_type == EnemyBrain.AL_DEATHCRY and _b.state == EnemyBrain.State.GUARD, "wach mit Skript: OnAlarm Todesschrei", _b.state_name())
	_calm()
	_b.script_control = false
	_b._on_any_death(mate, lead)
	check(_b.state == EnemyBrain.State.COMBAT and _b.target == lead, "wach ohne Skript: Kampf gegen den Schützen", _b.state_name())
	mate.remove_meta("_death_cry")
	mate.remove_meta("_death_ms")
	mate.last_attacker = attacker0
	_b.perception.hear_range = range0
	_calm()

## R-7: vor EndScript handelt nur das Skript, der Modusbefehl übergibt nicht
func _handover() -> void:
	var lead := m.squad.leader()
	# ARC-4: ruhend und abgemeldet weckt auch der Todesschrei nicht (Schwerttaenzer Red_26 ff.)
	var mate := m.enemies.filter(func(e): return e != _s and e.team == _s.team)[0] as Soldier
	var range0 := _b.perception.hear_range
	_b.perception.hear_range = 100000.0
	for reg in [false, true]:
		_calm()
		_b.suspended = true
		_b.stimuli_registered = reg
		_b._on_any_death(mate, null)
		check(_b._alarm_notified == reg, "Todesschrei, ruhend, Reize %s: OnAlarm %s" % ["an" if reg else "ab", "ja" if reg else "nein"])
	_b.suspended = false
	_b.stimuli_registered = true
	_b.perception.hear_range = range0
	for sw in ["0", "1"]:
		Game.cli["r7"] = sw
		_calm()
		_b.zombie_mode = true
		_b.perception.awareness[lead] = 1.0
		_b._on_detected(lead)
		var fights := _b.state == EnemyBrain.State.COMBAT
		check(fights == (sw == "0"), "--r7=%s: Zombie mit Feind in Sicht %s" % [sw, "kämpft sofort" if sw == "0" else "überlässt es dem Skript"], _b.state_name())
	check(_b._alarm_notified and _b.last_alarm_type == EnemyBrain.AL_SEE, "OnAlarm mit Art Sicht gemeldet")
	rt._set_ai_mode(_b, "HUMAN_SETAIMODE_DEFENSIVE")
	check(_b.script_control and _b.ai_mode == EnemyBrain.Mode.DEFENSIVE and not _b.zombie_mode, "HUMAN_SETAIMODE_* speichert nur den Modus")
	rt.on_end_script(_vm)
	check(not _b.script_control and _b.state == EnemyBrain.State.COMBAT, "EndScript übergibt den offenen Alarm an die KI", _b.state_name())
	Game.cli.erase("r7")


## R-6: Suchpunkt → 15–25 s → Heimweg → 2–5 s → OnAlarmDone, Steuerung zurück an das Skript
func _search_end() -> void:
	_calm()
	_vm.events.clear()
	_b.script_control = false
	_b._alarm_notified = true
	_b.investigate_pos = _b.reachable_point(_s.global_position + Vector3(4, 0, 0))
	_b.set_state(EnemyBrain.State.SEARCH)
	_b._alarm_move(_b.investigate_pos)
	var at := {}
	var order := []
	var t := 0.0
	while t < 90.0 and _b.state == EnemyBrain.State.SEARCH:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if _b.orig_fsm and not at.has(_b.orig_fsm.state):
			at[_b.orig_fsm.state] = t
			order.append(_b.orig_fsm.state)
	print("ARK1 Suche ", at, " Ende ", t)
	check(order.slice(-3) == [2, 13, 12], "Suche läuft Verloren → Heimweg → Ruhe", str(order))
	var wait: float = at.get(13, 0.0) - at.get(2, 0.0)
	var rest: float = t - at.get(12, 0.0)
	check(wait >= 14.9 and wait <= 25.2, "15–25 s am Suchpunkt", "%.1f s" % wait)
	check(rest >= 1.9 and rest <= 5.2, "2–5 s Ruhe am Posten", "%.1f s" % rest)
	check(_vm.events.has("ONALARMDONE"), "Suchende meldet OnAlarmDone", str(_vm.events))
	check(_b.script_control, "nach OnAlarmDone führt wieder das Skript")
	var f := OrigCombatFsm.new(_b)
	f.start_search(Vector3.INF)
	f.tick(0.0)
	check(f.state == OrigCombatFsm.S_LOST and is_equal_approx(f.timer_ms, 5000.0), "ohne gemerkten Ort 5 s Wartezeit", "%.0f ms" % f.timer_ms)


## U-Boot-Deck: vorkragende Kante (nur 0,9–1,0 und 1,5 m hoch getroffen) ist erkletterbar; Falltempo bleibt begrenzt
func _deck_edge() -> void:
	var s: Soldier = m.squad.leader()
	s.stance_request = Soldier.Stance.STAND
	var ok := 0
	for a in [290, 300, 310]:
		s.global_position = Vector3(28.9, 1.05, 50.2)
		s.velocity = Vector3.ZERO
		s.look_yaw = deg_to_rad(a)
		s.rotation.y = s.look_yaw      # sofort prüfen: die Spielersteuerung setzt den Blick im nächsten Bild zurück
		if s.try_climb():
			ok += 1
		s._climb_t = 0.0
	check(ok == 3, "Deckkante des U-Boots aus drei Winkeln erkletterbar", "%d/3" % ok)
	s.global_position = Vector3(28.9, 80.0, 50.2)
	await frames(5)      # erst Bodenkontakt verlieren
	s.velocity = Vector3(0, -500, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(s.velocity.y >= -Soldier.MAX_FALL_SPEED - 0.1 and s.velocity.y < -10.0, "Falltempo begrenzt", "%.0f m/s" % s.velocity.y)


## Ein tödlicher Treffer aus < 20 m löst OnAlarm (→ EndScript) und OnDeath im selben Takt aus: der Tod muss trotzdem zählen (Ziel 4)
func _one_shot_kill() -> void:
	var s := rt.actors.get("MARINE_OFFICER_1") as Soldier
	var l: Soldier = m.squad.leader()
	var b := _brain_of(s)
	l.global_position = s.global_position + Vector3(6, 0.5, 0)
	l.velocity = Vector3.ZERO
	await seconds(1.0)
	var vm := rt.vm_for(s)
	b._alarm_notified = false
	b.script_alarm_enabled = true
	var before := "beendet %s, Abstand %.1f m, geweckt %s" % [vm.terminated, l.global_position.distance_to(s.global_position), not b.suspended]
	s.apply_hit(500.0, &"head", l, Vector3.LEFT)
	await seconds(3.0)
	var o: Objective = m.objective(m.orig_objectives[4])
	check(not s.alive and o.state == Objective.State.DONE, "Offizier mit einem Schuss getötet: Ziel 4 erfüllt", "%s, Zielstand %d" % [before, o.state])
