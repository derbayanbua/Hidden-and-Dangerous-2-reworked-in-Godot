extends "res://tests/test_gameplay.gd"
## DH2-HIT1/HIT2: Alarmort bei Treffern (0x590400), Sicht (0x5900E0) und Geräusch (0x5902D0), Schütze aus Leiche/Todesschrei (0x574B24 → 0x5AE270), Waffe fällt bei
## Treffer in Armzone 3 (0x57488A). RE7: Suche nach abgebrochenem Skriptweg um den Alarmort.
##   tools\godot.cmd --headless -- --mission=a1_blizzard --autoplay=test_hit1


func _run() -> void:
	for i in 1200:
		if mission() and mission().squad and mission().squad.leader():
			break
		await get_tree().process_frame
	var m := mission()
	check(m != null, "Mission geladen")
	isolate_enemies([])
	for s in m.squad.members + m.enemies:
		for n in ["SquadBrain", "EnemyBrain", "Perception"]:
			var c: Node = s.get_node_or_null(n)
			if c:
				c.set_physics_process(false)
	var a := m.squad.leader()
	var e: Soldier = null
	for s: Soldier in m.enemies:
		if s.current_weapon() != null and (s.get_node("EnemyBrain") as EnemyBrain).is_armed():
			e = s
			break
	check(e != null, "Bewaffneter Gegner gefunden")
	if e == null:
		_finish()
		return
	var b := e.get_node("EnemyBrain") as EnemyBrain
	check(b._orig_rules(), "Gegner nach Originalregeln")
	_alarm(a, e, b)
	_killer(m, a, e, b)
	_weapon(a, e, b)
	for i in 1800:      # zuletzt: während des Wartens laufen die Skripte der übrigen Gegner weiter
		if m.nav_ready:
			break
		await get_tree().process_frame
	_way_search(a, e, b)
	Game.cli.erase("hit1")
	_finish()


func _alarm(a: Soldier, e: Soldier, b: EnemyBrain) -> void:
	var p1 := e.global_position + Vector3(12, 0, 0)
	var p2 := e.global_position + Vector3(0, 0, 12)
	for sleeping: bool in [true, false]:
		var how := "schlafend" if sleeping else "wach, Skriptführung"
		for sw in ["1", "0"]:
			Game.cli["hit1"] = sw
			_reset(b)
			b.suspended = sleeping
			b.script_control = not sleeping
			_hit(e, b, a, p1)
			check(b.alarm_pos.is_equal_approx(p1) and b._alarm_notified and b.last_alarm_type == EnemyBrain.AL_HURT,
				"--hit1=%s: erster Treffer → OnAlarm, Alarmort Schütze (%s)" % [sw, how], str(b.alarm_pos))
			b.last_alarm_type = 0      # nur ein erneutes OnAlarm setzt die Art wieder
			_hit(e, b, a, p2)
			check(b.last_alarm_type == 0, "--hit1=%s: zweiter Treffer ohne zweites OnAlarm (%s)" % [sw, how])
			check(b.alarm_pos.is_equal_approx(p1 if sw == "1" else p2),
				"--hit1=%s: Alarmort beim zweiten Treffer %s (%s)" % [sw, "bleibt" if sw == "1" else "wandert", how], str(b.alarm_pos))
	Game.cli["hit1"] = "1"
	_reset(b)
	b.script_control = true
	b.alarm_mask = EnemyBrain.AL_SEE
	_hit(e, b, a, p1)
	check(not b._alarm_notified and not b.alarm_pos.is_finite(), "Alarmart Treffer gesperrt: kein OnAlarm, kein Alarmort")
	_stimuli(a, e, b, p1, p2)


## HIT2: Sicht (0x5900E0), Geräusch (0x5902D0) und die übrigen Reize setzen den Alarmort nur bei neuem Alarm
func _stimuli(a: Soldier, e: Soldier, b: EnemyBrain, p1: Vector3, p2: Vector3) -> void:
	var noise := func(p: Vector3) -> void: b._on_heard(p, &"explosion", a)
	var sight := func(p: Vector3) -> void:
		a.global_position = p
		b._on_detected(a)
	for sw: String in ["1", "0"]:
		Game.cli["hit1"] = sw
		var want := p1 if sw == "1" else p2
		var word := "bleibt" if sw == "1" else "wandert"
		for c in [["Geräusch, Skriptführung", noise, true], ["Sicht, Skriptführung", sight, true], ["Geräusch, eigene KI", noise, false]]:
			_reset(b)
			b.script_control = c[2]
			c[1].call(p1)
			check(b._alarm_notified and b.alarm_pos.is_equal_approx(p1), "--hit1=%s: %s → OnAlarm mit Ort" % [sw, c[0]], str(b.alarm_pos))
			b.last_alarm_type = 0
			c[1].call(p2)
			check(b.last_alarm_type == 0 and b.alarm_pos.is_equal_approx(want),
				"--hit1=%s: %s, zweiter Reiz: Alarmort %s" % [sw, c[0], word], str(b.alarm_pos))
		# laufender Alarm: auch der eigene Alarmruf (Kampf > 6 s) verschiebt den Ort nicht
		b.local_alarm(e.global_position)
		check(b.alarm_pos.is_equal_approx(want if sw == "1" else e.global_position), "--hit1=%s: Alarmruf: Alarmort %s" % [sw, word], str(b.alarm_pos))
	Game.cli["hit1"] = "1"
	# neuer Alarm nach Freigabe (HUMAN_MoveToAlarm/Alarmende) setzt den Ort wieder; gesperrte Art nicht
	_reset(b)
	b.script_control = true
	noise.call(p1)
	b.calm_down(false)
	noise.call(p2)
	check(b._alarm_notified and b.alarm_pos.is_equal_approx(p2), "Alarm freigegeben: nächster Reiz setzt den Ort neu", str(b.alarm_pos))
	for own: bool in [false, true]:
		_reset(b)
		b.script_control = not own
		b.alarm_mask = EnemyBrain.AL_SEE
		noise.call(p1)
		check(not b._alarm_notified and not b.alarm_pos.is_finite(),
			"Alarmart Geräusch gesperrt: kein OnAlarm, kein Alarmort (%s)" % ("eigene KI" if own else "Skriptführung"), str(b.alarm_pos))


## RE7: Geräusch holt den Gegner vom Skriptweg → Lauf und Suche um den Alarmort ohne Postenleine; ohne Skriptweg, mit
## --hit1=0 und mit SetSniper bleibt die Leine
func _way_search(a: Soldier, e: Soldier, b: EnemyBrain) -> void:
	var near := Vector3.INF
	for k in 12:
		near = b.reachable_point(e.global_position + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 12.0) * 12.0)
		if near.is_finite() and b.distance_to(near) > 8.0:
			break
	check(near.is_finite(), "Erreichbarer Alarmort 12 m entfernt", str(near))
	if not near.is_finite():
		return
	var home := b.home_pos
	var mode := b.ai_mode
	b.ai_mode = EnemyBrain.Mode.DEFENSIVE
	for c in [["1", true, false, true], ["1", false, false, false], ["0", true, false, false], ["1", true, true, false]]:
		var how := "--hit1=%s, %s%s" % [c[0], "Skriptweg" if c[1] else "ohne Skriptweg", ", Sniper" if c[2] else ""]
		Game.cli["hit1"] = c[0]
		_reset(b)
		b.stop_moving()
		b.sniper_enabled = c[2]
		b.sniper_range = 5.0
		b.home_pos = near + Vector3(300, 0, 0)     # Posten weit weg wie bei der AFRICA1-Verstärkung
		b._script_target = near if c[1] else Vector3.INF
		b._on_heard(near, &"explosion", a)
		check(b.state == EnemyBrain.State.SEARCH and b.investigate_pos.is_equal_approx(near), "%s: Geräusch → Suche" % how, _state(b))
		if b._r6() and b.state == EnemyBrain.State.SEARCH:
			b._search(0.02)      # R-6: der Weg beginnt mit dem ersten Takt der Suche
		check((b.has_move_target() and b._move_target.distance_to(near) < 2.5) == c[3],
			"%s: läuft %s" % [how, "zum Alarmort" if c[3] else "nicht über die Leine hinaus"], str(b._move_target))
		check(b._in_leash(near) == c[3], "%s: Alarmort %s" % [how, "ohne Postenleine" if c[3] else "außerhalb der Leine"])
		if c[3]:
			var far := 0.0
			for i in 20:
				var p := b._search_point()
				if p.is_finite():
					far = maxf(far, Vector2(p.x - near.x, p.z - near.z).length())
			check(far > 0.0 and far < 26.0, "%s: Suchpunkte liegen um den Alarmort" % how, "%.1f m" % far)
			b.set_state(EnemyBrain.State.GUARD)
			check(not b._way_search, "%s: Suchende stellt die Leine wieder her" % how)
	Game.cli["hit1"] = "1"
	b.sniper_enabled = false
	b.home_pos = home
	b.ai_mode = mode
	_reset(b)
	b.stop_moving()


func _killer(m: Mission, a: Soldier, e: Soldier, b: EnemyBrain) -> void:
	var mates: Array[Soldier] = []
	for s: Soldier in m.enemies:
		if s != e and s.alive and s.team == e.team:
			s.set_suspended_hidden(false)   # suspendiert = aus der Welt; zurückholen, KI bleibt stumm
			mates.append(s)
	check(mates.size() >= 3, "Drei weitere Gegner", str(mates.size()))
	if mates.size() < 3:
		return
	a.global_position = e.global_position + Vector3(25, 0, 0)
	Game.cli["hit1"] = "1"
	# Todesschrei in Hörweite
	_reset(b)
	mates[0].global_position = e.global_position + Vector3(4, 0, 0)
	mates[0].apply_hit(1000.0, &"torso", a, Vector3.FORWARD)
	check(_fights(b, a), "Todesschrei gehört → Kampf gegen den Schützen, Zustand Anvisieren", _state(b))
	# stummer Tod: erst die Leiche verrät den Schützen
	_reset(b)
	mates[1].global_position = e.global_position + Vector3(-4, 0, 0)
	mates[1].apply_hit(1000.0, &"head", a, Vector3.FORWARD)
	check(b.state == EnemyBrain.State.GUARD, "Stummer Tod: keine Reaktion", _state(b))
	b._on_corpse(mates[1])
	check(_fights(b, a), "Leiche gesehen → Kampf gegen den Schützen", _state(b))
	# nach 50 s bzw. ohne bekannten Schützen: untersuchen wie bisher
	_reset(b)
	mates[1].set_meta("_death_ms", Time.get_ticks_msec() - 50001)
	b._on_corpse(mates[1])
	check(b.state == EnemyBrain.State.INVESTIGATE, "Leiche nach mehr als 50 s: nur untersuchen", _state(b))
	_reset(b)
	mates[2].global_position = e.global_position + Vector3(0, 0, 4)
	mates[2].apply_hit(1000.0, &"torso", null, Vector3.FORWARD)
	check(b.state == EnemyBrain.State.GUARD, "Todesschrei ohne Schützen: keine Reaktion", _state(b))
	Game.cli["hit1"] = "0"
	_reset(b)
	mates[1].set_meta("_death_ms", Time.get_ticks_msec())
	b._on_corpse(mates[1])
	check(b.state == EnemyBrain.State.INVESTIGATE, "--hit1=0: Leiche nur untersuchen", _state(b))


func _weapon(a: Soldier, e: Soldier, b: EnemyBrain) -> void:
	# 200 Treffer je Fall: 1/20 → Wahrscheinlichkeit ohne einen Fall 0,00004
	for c in [["1", "l", false, false], ["1", "m", true, false], ["0", "m", false, false], ["1", "m", false, true]]:
		Game.cli["hit1"] = c[0]
		_reset(b)
		b.script_control = c[2]
		check(_shots_until_drop(a, e, b, c[1]) < 0 if not c[3] else _shots_until_drop(a, e, b, c[1]) >= 0,
			"--hit1=%s, Gelenk %s%s: Waffe %s" % [c[0], c[1], ", Skriptführung" if c[2] else "", "fällt" if c[3] else "bleibt"])
	var piles := get_tree().get_nodes_in_group("field_piles").filter(func(n: Node3D) -> bool:
		return n.global_position.distance_to(e.global_position) < 1.5 and not FieldInventory.is_empty(n))
	check(piles.size() == 1, "Waffe liegt als Ablagestapel bei der Figur", str(piles.size()))


func _shots_until_drop(a: Soldier, e: Soldier, b: EnemyBrain, bone: String) -> int:
	var w := e.current_weapon()
	for i in 200:
		e.health = e.max_health
		e.last_attacker = a
		e.set_meta("_rd_hit", [e.global_position, bone])
		e.set_meta("_rd_hit_ms", Time.get_ticks_msec())
		b._on_damaged(1.0, &"arm")
		if not e.weapons.has(w):
			return i
	return -1


func _reset(b: EnemyBrain) -> void:
	b.suspended = false
	b.script_control = false
	b.zombie_mode = false
	b.stimuli_registered = true
	b.events_enabled = true
	b.script_alarm_enabled = true
	b.alarm_mask = 1023
	b.morale_initial = 100.0
	b.morale = 100.0
	b.target = null
	b._corpse_to_check = null
	b._alarm_notified = false      # vorher, sonst liefe OnAlarmDone
	b.set_state(EnemyBrain.State.GUARD)
	# R-7: beim Ruhigwerden geht die Steuerung an das Skript zurück, daher erst danach freigeben
	b.script_control = false
	b.last_alarm_type = 0
	b.alarm_pos = Vector3.INF


func _hit(e: Soldier, b: EnemyBrain, a: Soldier, from: Vector3) -> void:
	a.global_position = from
	e.last_attacker = a
	b._on_damaged(1.0, &"torso")


func _fights(b: EnemyBrain, a: Soldier) -> bool:
	return b.state == EnemyBrain.State.COMBAT and b.target == a and b.orig_fsm != null \
		and b.orig_fsm.state == OrigCombatFsm.S_AIM and b.orig_fsm.target == a


func _state(b: EnemyBrain) -> String:
	return "%s, Ziel %s, %s" % [b.state_name(), b.target, b.orig_fsm.state_name() if b.orig_fsm else "-"]
