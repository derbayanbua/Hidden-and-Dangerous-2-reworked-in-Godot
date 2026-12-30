extends "res://tests/test_gameplay.gd"
## DH2-FLEE1: Flucht im Kampf nach hd2.exe 0x54B8F0 (Auslöser, gesehener Feind, Fluchtziel, 6 s Warten, Panikende, Ergeben).
##   tools\godot.cmd --headless -- --mission=a1_blizzard --autoplay=test_flee1

var w: Soldier
var b: EnemyBrain
var foe: Soldier


func _see(on: bool) -> void:
	b.perception.visible_now[foe] = on
	b.perception.awareness[foe] = 1.0
	b.perception.last_known[foe] = foe.global_position
	b.target = foe


## Kampf ohne Feindsicht neu beginnen
func _fresh(morale: float) -> void:
	b.stop_moving()
	b.set_state(EnemyBrain.State.GUARD)
	# R-7: beim Ruhigwerden geht die Steuerung an das Skript zurück, daher erst danach freigeben
	b.script_control = false
	_see(false)
	b._panic = false
	b._flee_bad.clear()
	b.morale_initial = 60.0
	b.morale = morale
	b.set_state(EnemyBrain.State.COMBAT)


func _put_foe(at: Vector3) -> void:
	foe.global_position = at
	foe.velocity = Vector3.ZERO


func _run() -> void:
	for i in 2400:
		if mission() and mission().squad and mission().squad.leader() and mission().get("runtime"):
			break
		await get_tree().process_frame
	var m := mission()
	var rt: LsRuntime = m.runtime
	m.finished = true
	await seconds(2.0)
	if rt.in_cutscene:
		rt.end_cutscene()
	for i in 1800:
		if m.nav_ready:
			break
		await get_tree().process_frame
	w = rt.actors.get("WALKER_GUARD_1") as Soldier
	b = w.get_node("EnemyBrain") as EnemyBrain
	isolate_enemies([w.persistent_id])
	foe = m.squad.leader()
	for s in m.squad.members:
		s.max_health = 100000.0
		s.health = s.max_health
		s.set_physics_process(false)      # steht, wo der Test ihn hinstellt
	if rt.vm_for(w):
		rt.vm_for(w).paused = true
	b.suspended = false
	b.script_control = false
	b.stationary = false
	b.perception.set_physics_process(false)
	w.max_health = 100000.0
	w.health = w.max_health
	await frames(2)
	var net := OrigCombatFsm.walk_net(b)
	check(b._flee1() and net != null, "FLEE1 aktiv, Fußwegenetz geladen")

	# --- Auslöser ---
	var kept: Array = w.weapons.duplicate()
	_fresh(60.0)
	for g in w.weapons:
		if g:
			g.in_mag = 0
			g.reserve = 0
	check(b.has_gun() and not b.is_armed() and not b._in_panic(), "Leeres Gewehr ist kein Fluchtgrund")
	Game.cli["flee1"] = "0"
	check(not b.has_gun() and b._in_panic(), "--flee1=0: leeres Gewehr gilt wieder als unbewaffnet")
	Game.cli.erase("flee1")
	b._panic = false
	for i in w.weapons.size():
		if w.weapons[i] and w.weapons[i].data.action not in [WeaponData.Action.MELEE, WeaponData.Action.THROWN]:
			w.weapons[i] = null
	check(not b.has_gun() and b._in_panic(), "Ohne Schusswaffe: Panik")
	for i in w.weapons.size():
		w.weapons[i] = kept[i]
	b._panic = false

	# --- Leeres Gewehr: Deckung statt Dauerzielen, Munition vom Toten (nur Munition) ---
	var spot := w.global_position
	_put_foe(spot + Vector3(25, 0, 0))
	_fresh(60.0)
	_see(true)
	await seconds(1.0)
	check(b.orig_fight == null and not w.aiming and (b._empty_goal.is_finite() or w.stance == Soldier.Stance.CROUCH),
		"Leeres Gewehr, Feind gesehen: Deckung/ducken statt Dauerzielen", str(b._empty_goal))
	var dead: Soldier
	for e in m.enemies:
		if e != w and e.alive and e.weapons.any(func(g): return g and g.data.caliber == w.current_weapon().data.caliber):
			dead = e
			break
	if dead:
		dead.set_meta("orig_loot", [229])
		var q := b.reachable_point(w.global_position + Vector3(-6, 0, 0))
		dead.global_position = q if q.is_finite() else w.global_position
		dead.die()
		dead.global_position = q if q.is_finite() else w.global_position
		_fresh(60.0)
		_see(true)
		var t := 0.0
		while t < 25.0 and not b.is_armed():
			await seconds(0.25)
			t += 0.25
	check(dead != null and b.is_armed() and dead.get_meta("orig_loot", []) == [229],
		"Leeres Gewehr: holt Munition vom Toten, Dokumente bleiben dort")
	w.global_position = spot
	w.current_weapon().in_mag = w.current_weapon().data.magazine_size

	# --- Hysterese 20/40 ---
	var seq := []
	for v: float in [20.0, 19.0, 30.0, 40.0, 41.0, 30.0]:
		b.morale = v
		seq.append(b._in_panic())
	check(seq == [false, true, true, true, false, false], "Panik ab Moral < 20, Ende erst über 40", str(seq))
	b.morale_initial = 95.0
	b.morale = 5.0
	check(not b._in_panic(), "Grundmoral ≥ 90: nie Panik durch Moral")

	# --- ohne gesehenen Feind keine Flucht ---
	var home := net.base_pos[net.nearest_node(w.global_position, 100.0)] as Vector3
	w.global_position = home + Vector3.UP * 0.1
	_put_foe(home + Vector3(25, 0, 0))
	_fresh(10.0)
	await seconds(1.0)
	check(not b._flee_goal.is_finite() and not b.has_move_target() and b.state == EnemyBrain.State.COMBAT,
		"Panik ohne gesehenen Feind: bleibt stehen")

	# --- Flucht vor gesehenem Feind, Etappe, Wartezeit ---
	_see(true)
	await frames(3)
	var goal := b._flee_goal
	check(goal.is_finite() and goal.distance_to(foe.global_position) >= 39.8 and b._flee_running(),
		"Feind in 25 m gesehen: Fluchtziel ≥ 40 m vom Feind", "%.1f m" % goal.distance_to(foe.global_position))
	var node := net.nearest_node(goal, 0.5)
	var flags = net.base_flags[node]
	net.base_flags[node] = int(flags) | 0x100
	var other := b._flee_path()
	check(node >= 0 and not other.has(goal), "Gesperrter Knoten (Flag 0x100) ist kein Fluchtziel", str(other.back() if other else "kein Weg"))
	net.base_flags[node] = flags
	_see(false)
	await seconds(0.5)
	check(b._flee_goal == goal, "Feind verloren: Etappe läuft weiter")
	var t0 := 0.0
	while t0 < 60.0 and b._flee_running():
		await seconds(0.25)
		t0 += 0.25
	await frames(2)
	check(w.global_position.distance_to(goal) <= 3.0 and b._flee_wait > 5.0, "Etappe erreicht, danach 6 s Wartezeit",
		"%.1f s, Rest %.1f m, warten %.1f s" % [t0, w.global_position.distance_to(goal), b._flee_wait])
	var stop := w.global_position
	_see(true)
	await seconds(2.0)
	check(not b._flee_goal.is_finite(), "Wartezeit: gesehener Feind über 20 m löst nichts aus")
	_see(false)
	await seconds(6.0)
	check(not b._flee_goal.is_finite() and w.global_position.distance_to(stop) < 1.0, "Nach der Wartezeit ohne Sicht: bleibt dort")
	_see(true)
	await frames(3)
	check(b._flee_goal.is_finite(), "Nach der Wartezeit bei Sicht: nächste Etappe")

	# --- Feind unter 20 m in der Wartezeit: sofort weiter, kein Ergeben ---
	_fresh(10.0)
	b._flee_wait = 5.0
	_put_foe(w.global_position + Vector3(10, 0, 0))
	_see(true)
	await seconds(0.5)
	check(b._flee_goal.is_finite() and not b.surrendered, "Wartezeit, Feind in 10 m: sofort neue Etappe")

	# --- Panikende ---
	b.morale = 45.0
	await frames(3)
	check(not b._flee_goal.is_finite() and not b._panic, "Moral über 40: Flucht endet")

	# --- Feind < 15 m bzw. kein Weg: ergeben ---
	_fresh(10.0)
	_put_foe(w.global_position + Vector3(10, 0, 0))
	_see(true)
	await seconds(1.0)
	check(b.surrendered, "Panik, Feind in 10 m: ergibt sich")
	b._end_surrender(null)
	var island := LsCheckpoints.new()
	island.load_base({"nodes": [{"pos": [w.global_position.x, w.global_position.y, w.global_position.z], "links": []}]})
	var real = rt.checkpoints
	rt.checkpoints = island
	_fresh(10.0)
	_put_foe(w.global_position + Vector3(25, 0, 0))
	_see(true)
	await seconds(1.0)
	check(b.surrendered, "Kein Fluchtweg im Netz: ergibt sich")
	rt.checkpoints = real

	# --- Spielstand ---
	b._end_surrender(null)
	b._panic = true
	var d := b.serialize()
	b._panic = false
	b.deserialize(d)
	check(b._panic, "Panik steht im Spielstand")
	_finish()
