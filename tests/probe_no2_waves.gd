extends "res://tests/probe_b044_stuck.gd"
## NORMANDY2 Endverteidigung: Trupp im Endhaus (Ally2_1), Wellenorganisator bekommt Signal 1 (wie ally2_start),
## dann `dwell` s beobachten. Meldet Stillstände (wie B-044) und je 20 s den Abstand jedes Wellengegners zum Trupp.
##   tools\godot.cmd --headless -- --mission=no2_schwerttaenzer --autoplay=probe_no2_waves [--dwell=240] [--tag=]


func _run() -> void:
	for i in 2400:
		if mission() and mission().squad and mission().squad.leader() and mission().get("runtime"):
			break
		await get_tree().process_frame
	var m := mission()
	_rt = m.runtime
	m.finished = true
	_still_s = float(Game.cli.get("still_s", "10"))
	await seconds(2.0)
	if _rt.in_cutscene:
		_rt.end_cutscene()
	for i in 3600:
		if m.nav_ready:
			break
		await get_tree().process_frame
	await seconds(1.0)
	for k in _rt.actors:
		_names[_rt.actors[k]] = k
	var house := _rt.find_frame("Ally2_1")
	var org := _rt.find_frame("dummy_waves_organizer")
	check(house != null and org != null, "Endhaus/Wellenorganisator gefunden")
	var p := NavigationServer3D.map_get_closest_point(_map(), house.global_position)
	var i := 0
	for sm in m.squad.members:
		sm.global_position = p + Vector3.UP * 0.3 + Vector3(i % 2, 0, i / 2) * 1.0
		sm.velocity = Vector3.ZERO
		i += 1
	_log("== Trupp im Endhaus %s" % p.snapped(Vector3.ONE * 0.1))
	var vm: LsVM = _rt.vm_of.get(org)
	if vm:
		vm.signal_received(1)
	var dwell := float(Game.cli.get("dwell", "240"))
	var start := {}
	for e in _enemies():
		start[e] = e.global_position
	var steps := int(dwell / 20.0)
	for s in steps:
		await _observe(20.0)
		var row := PackedStringArray()
		for e in _enemies():
			var b := e.get_node("EnemyBrain") as EnemyBrain
			if not _relevant(b) or e.global_position.distance_to(start[e]) < 2.0 and b.suspended:
				continue
			row.append("%s:%.0fm/%s" % [_names.get(e, e.name), e.global_position.distance_to(p), b.state_name()])
		_log("T=%.0f aktiv %d: %s" % [_t, row.size(), " ".join(row)])
	_log("== STILLSTÄNDE (≥ %.0f s)" % _still_s)
	var bad := 0
	for st in _stalls:
		_log("  %-20s %-18s %5.0f s  %s" % [st["name"], st["cause"], st["dur"], st["detail"]])
		if not ALLOWED.has(st["cause"]):
			bad += 1
	var f := FileAccess.open("res://test_output/no2_waves_%s.txt" % Game.cli.get("tag", "messung"), FileAccess.WRITE)
	if f:
		f.store_string("\n".join(_lines))
	check(true, "Messung", "fehler=%d" % bad)
	_finish()
