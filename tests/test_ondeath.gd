extends "res://tests/test_gameplay.gd"
## OnDeath läuft je Figur genau einmal: Treffer + Tod im selben Takt, Tod lange nach EndScript, nach Speichern/Laden,
## erschossener Gefangener.
##   tools\godot.cmd --headless -- --mission=a4_eisberg --autoplay=test_ondeath

const SRC := "integer n = 0;\ninteger x = 0;\nHUMAN_SetOptimized(true);\nDelay(100000);\n" \
	+ "OnAlarm()\n{\n  EndScript();\n  x = 1;\n}\nOnSignal(5)\n{\n  x = 2;\n}\nOnDeath()\n{\n  n = n + 1;\n%s}\n"
const SLOT := "test_ondeath"

var rt: LsRuntime


func _run() -> void:
	await _wait(null)
	var m := mission() as OrigMission
	rt = m.runtime
	if rt.in_cutscene:
		rt.end_cutscene()
	await seconds(2.0)
	for end in ["", "  EndScript();\n"]:
		_vm_cases(end)
	await _actors(m)
	Game.delete_save(SLOT)
	_finish()


func _wait(old: Node) -> void:
	for i in 12000:
		var mm := mission()
		if mm and mm != old and mm.squad and mm.squad.leader() and mm.nav_ready:
			break
		await get_tree().process_frame
	await frames(5)


## VM mit Zählskript; me = Führer (kein EnemyBrain → EndScript ohne Übergabe)
func _vm(end: String) -> LsVM:
	var vm := LsVM.new(LsCompiler.compile(SRC % end, "ondeath"), mission().squad.leader(), rt, "ondeath")
	_ticks(vm, 3)
	return vm


func _ticks(vm: LsVM, k: int) -> void:
	for i in k:
		vm.tick(0.02)


func _vm_cases(end: String) -> void:
	var t := " (OnDeath %s EndScript)" % ("mit" if end != "" else "ohne")
	var vm := _vm(end)
	vm.fire("ONALARM")
	vm.fire("ONSIGNAL:5")
	vm.fire("ONDEATH")
	_ticks(vm, 1)
	check(vm.events == ["ONDEATH"] and int(vm.vars["X"]) == 0, "EndScript: nur das wartende OnDeath bleibt, dahinter läuft nichts" + t,
		"%s, x=%s" % [vm.events, vm.vars["X"]])
	_ticks(vm, 20)
	check(int(vm.vars["N"]) == 1 and int(vm.vars["X"]) == 0, "Treffer + Tod im selben Takt: OnDeath genau einmal" + t, "n=%s" % vm.vars["N"])
	vm = _vm(end)
	vm.fire("ONALARM")
	_ticks(vm, 500)
	check(vm.terminated and int(vm.vars["N"]) == 0, "EndScript ohne Tod: kein OnDeath" + t)
	vm.fire("ONDEATH")
	_ticks(vm, 20)
	check(int(vm.vars["N"]) == 1, "Tod lange nach EndScript: OnDeath genau einmal" + t, "n=%s" % vm.vars["N"])
	# Spielstand zwischen EndScript und OnDeath
	vm = _vm(end)
	vm.fire("ONALARM")
	vm.fire("ONDEATH")
	_ticks(vm, 1)
	var same := func(v): return v
	var d: Dictionary = JSON.parse_string(JSON.stringify(vm.save_state(same)))
	var vb := _vm(end)
	vb.load_state(d, same)
	_ticks(vb, 20)
	check(int(vb.vars["N"]) == 1, "Speichern vor dem wartenden OnDeath: nach dem Laden genau einmal" + t, "n=%s" % vb.vars["N"])
	d = JSON.parse_string(JSON.stringify(vb.save_state(same)))
	var vc := _vm(end)
	vc.load_state(d, same)
	_ticks(vc, 20)
	check(int(vc.vars["N"]) == 1, "Speichern nach OnDeath: läuft nicht noch einmal" + t, "n=%s" % vc.vars["N"])


## Echte Figuren: Offizier (Ziel 4) stirbt, sofort speichern und laden; Gefangener wird nach dem Laden erschossen
func _actors(m: OrigMission) -> void:
	var l := m.squad.leader()
	l.max_health = 100000.0
	l.health = l.max_health
	var off := rt.actors.get("MARINE_OFFICER_1") as Soldier
	var cap: Soldier = null      # irgendein Gegner mit OnDeath im Skript
	for e in m.enemies:
		if e != off and e.alive and e.vehicle == null and rt.vm_for(e) and rt.vm_for(e).code.handlers.has("ONDEATH") \
				and rt.actors.find_key(e) != null:
			cap = e
			break
	check(off != null and cap != null, "Offizier und Wache gefunden")
	var cb := cap.get_node("EnemyBrain") as EnemyBrain
	var cap_name = rt.actors.find_key(cap)
	cb.surrender(l)
	cb.capture(l)
	check(cb.captured and rt.vm_for(cap).events.count("ONDEATH") <= 1, "Wache gefangen")
	l.global_position = off.global_position + Vector3(6, 0.5, 0)
	l.velocity = Vector3.ZERO
	await seconds(1.0)
	off.apply_hit(500.0, &"head", l, Vector3.LEFT)
	off.apply_hit(500.0, &"head", l, Vector3.LEFT)
	check(rt.vm_for(off).events.count("ONDEATH") == 1, "Tod und Nachtreffer: ein OnDeath gemeldet", str(rt.vm_for(off).events))
	Game.saves_used = 0
	check(Game.save_game(SLOT), "gespeichert, während OnDeath noch wartet")
	Game.load_game(SLOT)
	await _wait(m)
	var m2 := mission() as OrigMission
	rt = m2.runtime
	await seconds(3.0)
	var o: Objective = m2.objective(m2.orig_objectives[4])
	check(o.state == Objective.State.DONE, "Ziel 4 nach dem Laden erfüllt", "Stand %d" % o.state)
	var off2 := rt.actors.get("MARINE_OFFICER_1") as Soldier
	check(not off2.alive and not rt.vm_for(off2).events.has("ONDEATH"), "Offizier bleibt tot, kein zweites OnDeath")
	var cap2 := rt.actors.get(cap_name) as Soldier
	check((cap2.get_node("EnemyBrain") as EnemyBrain).captured, "Wache nach dem Laden gefangen")
	cap2.apply_hit(500.0, &"head", m2.squad.leader(), Vector3.LEFT)
	check(not cap2.alive and not rt.vm_for(cap2).events.has("ONDEATH"), "Gefangener nach dem Laden erschossen: kein zweites OnDeath",
		str(rt.vm_for(cap2).events))