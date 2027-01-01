extends "res://tests/test_gameplay.gd"
## DH2-SND1: Truppfunk 94/96/100/106/108/110/112 mit Originalsperren, Moral bei Abschuss/Beschuss, Standard-KI-Modus.
##   tools\godot.cmd --headless -- --mission=a1_blizzard --autoplay=test_snd1


func _run() -> void:
	for i in 1200:
		if mission() and mission().squad and mission().squad.leader():
			break
		await get_tree().process_frame
	var m := mission()
	check(m != null and OrigAudio.available(), "Mission und Klangdaten geladen")
	isolate_enemies([])
	var mates: Array[Soldier] = []
	for s in m.squad.alive_members():
		if not s.is_player_controlled:
			mates.append(s)
	check(mates.size() >= 2, "Zwei KI-Kameraden", str(mates.size()))
	if mates.size() < 2:
		_finish()
		return
	# Nur die geprüften Aufrufe sollen sprechen
	for s in m.squad.members + m.enemies:
		for n in ["SquadBrain", "EnemyBrain", "Perception"]:
			var c: Node = s.get_node_or_null(n)
			if c:
				c.set_physics_process(false)
	var a := mates[0]
	var b := m.squad.brain_of(a)
	var e: Soldier = m.enemies[0]
	var eb := e.get_node("EnemyBrain") as EnemyBrain
	eb.suspended = false
	eb.events_enabled = true

	# --- 94 / 92 ---
	e.global_position = a.global_position + Vector3(10, 0, 0)
	_fresh(a)
	b._report_cooldown = 0.0
	b._on_detected(e)
	check(_spoke(94) == 1 and _spoke(92) == 0 and _lock(a, 94, 2.0), "94 „Feindkontakt“ unter 20 m, Sperre 2 s", _info(a))
	e.global_position = a.global_position + Vector3(30, 0, 0)
	_fresh(a)
	b._report_cooldown = 0.0
	b._on_detected(e)
	check(_spoke(92) == 1 and _spoke(94) == 0, "92 „Feind gesichtet“ ab 20 m", _info(a))

	# --- 96 ---
	for x in m.squad.members:
		m.squad.brain_of(x).perception.awareness.erase(e)
	var b2 := m.squad.brain_of(mates[1])
	_fresh(a)
	b2.perception.awareness[e] = 1.0
	b._contacts = {e: true}
	b._check_lost()
	check(_spoke(96) == 0 and b._contacts.is_empty(), "96 stumm, solange ein Kamerad den Feind noch kennt")
	b2.perception.awareness.erase(e)
	b._contacts = {e: true}
	b._check_lost()
	check(_spoke(96) == 1 and _lock(a, 96, 2.0), "96 „Feind verloren“, Sperre 2 s", _info(a))

	# --- 100: echtes Geschoss durch die Kapsel, an den Trefferzonen vorbei ---
	_fresh(a)
	var hp := a.health
	check(await _shoot_past(e, a), "Schusslinie durch die Kapsel ohne Trefferzone gefunden")
	check(_spoke(100) == 1 and is_equal_approx(a.health, hp) and _lock(a, 100, 5.0), "100 „Unter Beschuss“, Sperre 5 s", _info(a))
	_fresh(a)
	b.quiet = true
	a.under_fire.emit(e)
	b.quiet = false
	check(_spoke(101) == 1 and _spoke(100) == 0, "Leiser Befehl: geflüsterte Fassung 101", _info(a))

	# --- 110 ---
	_fresh(a)
	Events.emit_noise(a.global_position + Vector3(5, 0, 0), 12.0, e, e.team, &"impact")
	check(_spoke(110) == 0, "110 stumm bei Einschlag in 5 m")
	Events.emit_noise(a.global_position + Vector3(1, 0, 0), 12.0, e, e.team, &"impact")
	check(_spoke(110) == 1 and _lock(a, 110, 5.0), "110 „Das war knapp“, Sperre 5 s", _info(a))

	# --- 108: nach dem Schmerzlaut ---
	_fresh(a)
	a.apply_hit(5.0, &"torso", e, Vector3.FORWARD)
	await frames(2)
	check(_spoke(117) == 1 and _spoke(108) == 0, "108 schweigt, solange der Schmerzlaut 117 spricht", _info(a))
	_fresh(a)
	a.apply_hit(0.5, &"torso", e, Vector3.FORWARD)
	await frames(2)
	check(_spoke(108) == 1 and _lock(a, 108, 2.0), "108 „Getroffen“, Sperre 2 s", _info(a))

	# --- 106 / 112 ---
	_fresh(a)
	b._on_any_death(e, a)
	check(_spoke(106) == 1 and _lock(a, 106, 0.3), "106 „Feind getötet“, Sperre 0,3 s", _info(a))
	_fresh(a)
	var ahead := a.forward() * 3.0
	mates[1].global_position = a.global_position + ahead
	b._fl_t = -1.0
	check(b.friend_in_fire_line(a.eye_position() + ahead * 4.0) and _spoke(112) == 1 and _lock(a, 112, 7.0),
		"112 „In meiner Schusslinie“, Sperre 7 s", _info(a))

	# --- 114: im Trupp ohne Aufnahme ---
	check(range(1, 5).all(func(i: int) -> bool: return OrigAudio.speech_ids(i, 114).is_empty()),
		"114 „Keine Waffe“: Truppsätze ohne Aufnahme")

	# --- Moral ---
	check(eb._orig_rules(), "Gegner nach Originalregeln")
	eb.morale_initial = 80.0
	eb.morale = 50.0
	_fresh(e)
	eb._on_any_death(a, e)
	check(is_equal_approx(eb.morale, 60.0) and _spoke(118) == 1, "Abschuss: Moral +10 und Ruf 118", "%.0f" % eb.morale)
	eb.morale = 75.0
	eb._on_any_death(a, e)
	check(is_equal_approx(eb.morale, 80.0), "Moral höchstens Grundmoral, auch wenn der Ruf gesperrt ist", "%.0f" % eb.morale)
	_fresh(e)
	e.under_fire.emit(a)
	check(is_equal_approx(eb.morale, 78.0) and _spoke(122) == 1 and _lock(e, 122, 5.0), "Beschuss: Moral −2 und Ruf 122",
		"%.0f %s" % [eb.morale, _info(e)])
	eb.morale = 1.0
	e.under_fire.emit(a)
	check(is_equal_approx(eb.morale, 0.0), "Moral nicht unter 0", "%.0f" % eb.morale)

	# --- SND1b: Treffer −15, Todesschrei/Leiche −5 (beide Seiten, je Leiche einmal) ---
	eb.morale = 50.0
	e.apply_hit(0.5, &"torso", a, Vector3.FORWARD)
	check(is_equal_approx(eb.morale, 35.0), "Treffer: Moral −15", "%.0f" % eb.morale)
	var e2: Soldier = m.enemies[1]
	e2.set_suspended_hidden(false)   # suspendiert = aus der Welt; zurückholen, KI bleibt stumm
	e2.global_position = e.global_position + Vector3(4, 0, 0)
	eb.morale = 50.0
	e2.apply_hit(1000.0, &"torso", null, Vector3.FORWARD)
	check(not e2.alive and is_equal_approx(eb.morale, 45.0), "Todesschrei eines Kameraden gehört: Moral −5", "%.0f" % eb.morale)
	var e3: Soldier = m.enemies[2]
	e3.set_suspended_hidden(false)
	e3.global_position = e.global_position + Vector3(-4, 0, 0)
	e3.apply_hit(1000.0, &"head", null, Vector3.FORWARD)
	check(not e3.alive and is_equal_approx(eb.morale, 45.0), "Stummer Tod (Kopftreffer): Moral unverändert", "%.0f" % eb.morale)
	var dead := mates[1]
	dead.global_position = e.global_position + Vector3(0, 0.2, -3)
	dead.apply_hit(1000.0, &"torso", null, Vector3.FORWARD)
	check(not dead.alive and is_equal_approx(eb.morale, 40.0), "Todesschrei der Gegenseite zählt auch", "%.0f" % eb.morale)
	var per := eb.perception
	for c in get_tree().get_nodes_in_group("corpses"):
		per.known_corpses[c] = true
	per.known_corpses.erase(dead)
	e.look_yaw = 0.0
	eb.script_control = false      # sonst ginge der Leichenfund nur an das Skript
	eb.set_state(EnemyBrain.State.GUARD)
	eb.morale = 40.0
	await get_tree().physics_frame
	for i in 3:
		per._update_sight(0.1)
	check(per.known_corpses.has(dead) and is_equal_approx(eb.morale, 35.0), "Leiche der Gegenseite gesehen: einmal Moral −5",
		"%.0f" % eb.morale)
	check(eb._corpse_to_check == null and eb.state == EnemyBrain.State.GUARD, "Leiche der Gegenseite löst keinen Leichenalarm aus")
	eb._on_corpse(e2)
	check(is_equal_approx(eb.morale, 30.0) and eb._corpse_to_check == e2, "Leiche eines Kameraden: Moral −5 und Untersuchen",
		"%.0f" % eb.morale)

	# --- RE-7a ---
	var fresh := EnemyBrain.new()
	check(fresh.ai_mode == EnemyBrain.Mode.DEFENSIVE and not fresh.zombie_mode and not fresh.script_control,
		"RE-7a: ohne gesetzten KI-Modus defensiv")
	fresh.free()

	# --- Schalter ---
	Game.cli["snd1"] = "0"
	eb.morale = 50.0
	_fresh(e)
	eb._on_any_death(a, e)
	check(is_equal_approx(eb.morale, 50.0) and _spoke(118) == 1, "--snd1=0: Moral unverändert, Ruf 118 bleibt")
	e.apply_hit(0.5, &"torso", a, Vector3.FORWARD)
	eb._on_any_death(e2, null)
	eb._on_corpse(e2)
	per.known_corpses.erase(dead)
	per._update_sight(0.1)
	check(is_equal_approx(eb.morale, 50.0) and not per.known_corpses.has(dead), "--snd1=0: Treffer, Todesschrei und Leiche ohne Moral")
	_fresh(a)
	e.global_position = a.global_position + Vector3(10, 0, 0)
	b._report_cooldown = 0.0
	b._on_detected(e)
	check(_spoke(92) == 1 and _spoke(94) == 0, "--snd1=0: unter 20 m wieder 92")
	_fresh(a)
	a.under_fire.emit(e)
	Events.emit_noise(a.global_position + Vector3(1, 0, 0), 12.0, e, e.team, &"impact")
	check(_spoke(100) + _spoke(110) == 0, "--snd1=0: 100/110 stumm")
	b._on_any_death(e, a)
	check(_spoke(106) == 1 and _lock(a, 106, 3.0), "--snd1=0: 106 mit Sperre 3 s", _info(a))
	Game.cli.erase("snd1")
	_finish()


func _fresh(x: Node3D) -> void:
	OrigAudio.history.clear()
	x.set_meta("_speech_until", -1.0)
	x.remove_meta("_speech_locks")


func _spoke(ev: int) -> int:
	return OrigAudio.played_count("speech", -1, ev)


## Ereignissperre beträgt noch annähernd `want` Sekunden
func _lock(x: Node3D, ev: int, want: float) -> bool:
	var left := float((x.get_meta("_speech_locks", {}) as Dictionary).get(ev, 0.0)) - Time.get_ticks_msec() / 1000.0
	return left <= want and left > want - 0.25


func _info(x: Node3D) -> String:
	return str(x.get_meta("_speech_locks", {}))


## Sucht seitlich versetzte Linien, die nur die Kapsel (Ebene 2) schneiden, und schießt dort ein echtes Geschoss.
func _shoot_past(shooter: Soldier, t: Soldier) -> bool:
	await get_tree().physics_frame
	var space := t.get_world_3d().direct_space_state
	for h: float in [0.2, 0.4, 0.6, 1.0, 1.3, 1.6]:
		for side: float in [0.28, -0.28, 0.24, -0.24, 0.2, -0.2]:
			var at := t.global_position + Vector3(side, h, 0)
			var from := at + Vector3(0, 0, 1.5)
			var to := at - Vector3(0, 0, 1.5)
			var q := PhysicsRayQueryParameters3D.create(from, to, 1 | Hitbox.LAYER)
			q.collide_with_areas = true
			var body := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1 << 1))
			if not space.intersect_ray(q).is_empty() or body.is_empty() or body.collider != t:
				continue
			Ballistics.fire(shooter, from, Vector3(0, 0, -1), WeaponDB.get_weapon(&"kar98k"), shooter.exclude_rids(), shooter.team)
			await get_tree().physics_frame
			await get_tree().physics_frame
			return true
	return false
