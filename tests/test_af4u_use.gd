extends "res://tests/test_orig_complete.gd"
## AF4u: „Benutzen nicht angeboten“ im Menschenmodus des Lösers (AFRICA4). Kein Spielfehler:
##   tools\godot.cmd --headless -- --mission=af4_karawane --autoplay=test_af4u_use [--verbose=1]
## Teil 1 (Spiel): PlayerController bietet Schalter Switch_m_prist_a03b_01 und Schlüssel d_keyB von Standplätzen mit
## freier Sicht an; hinter den Hauswänden (mesita*/nadvori*) zu Recht nicht. Waffenhaufen w_antiman*/w_bazammo*:
## angeboten wird der vorderste Gegenstand. Teil 2 (Löser): orig_complete_human.use() erreicht alle vier Objekte von
## einer Stelle hinter der Wand bzw. vor dem Haufen (anderer Standplatz / erst den vorderen Gegenstand nehmen).

const SPOTS := {
	"Switch_m_prist_a03b_01": Vector3(21.56, 0.39, -15.01),
	"d_keyB": Vector3(31.57, 0.39, -15.61),
	"w_antiman5": Vector3(27.85, 0.59, -6.2),
	"w_bazammo": Vector3(27.44, 0.59, -6.39),
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run_af4u.call_deferred()


func _find(nm: String) -> Interactable:
	for n in get_tree().get_nodes_in_group("interactables"):
		if String(n.name) == nm:
			return n
	return null


func _run_af4u() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 300000:
		if mission() and mission().squad and mission().squad.leader() and mission().nav_ready:
			break
		await get_tree().process_frame
	m = mission()
	rt = m.runtime
	if rt.in_cutscene:
		rt.end_cutscene()
	await seconds(2.0)
	var pc = m.controller
	var s: Soldier = m.squad.leader()
	var map: RID = s.get_world_3d().navigation_map
	# --- Teil 1: echter Zielpfad des Spiels je Standplatz
	for nm in SPOTS:
		var it := _find(nm)
		check(it != null, "%s vorhanden" % nm)
		if it == null:
			continue
		var p := it.global_position
		var stats := {}
		for r in [0.7, 1.1, 1.6, 2.0]:
			for i in 8:
				var want := p + Basis(Vector3.UP, TAU * i / 8.0) * Vector3(0, 0, -r)
				var at := NavigationServer3D.map_get_closest_point(map, want)
				if Vector2(at.x - want.x, at.z - want.z).length() > 0.5:
					continue
				s.global_position = at
				s.velocity = Vector3.ZERO
				var d := p - s.eye_position()
				s.look_yaw = atan2(-d.x, -d.z)
				s.look_pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.2, 1.2)
				await frames(4)
				var got: Interactable = pc.interact_target
				var key := "angeboten" if got == it else ("Sicht blockiert" if not Interactable.sight_clear(s, it) else
					("Haufen" if got is OrigInteractive.OrigWorldItem and it is OrigInteractive.OrigWorldItem else
					"sonst %s" % (got.name if got else "-")))
				stats[key] = int(stats.get(key, 0)) + 1
		print("AF4U %s: %s" % [nm, stats])
		var other := stats.keys().any(func(k): return String(k).begins_with("sonst"))
		if nm.begins_with("w_"):
			check(not other and stats.has("Haufen"), "%s: nicht angeboten nur wegen Haufen/Wand" % nm, str(stats))
		else:
			check(stats.has("angeboten") and not other, "%s: angeboten, sonst nur Wand dazwischen" % nm, str(stats))
	# --- Teil 2: Löser (Menschenmodus) von der Problemstelle aus
	var h = preload("res://tests/orig_complete_human.gd").new()
	h.t = self
	h.m = m
	h.rt = rt
	h.pc = pc
	for nm in SPOTS:
		var it := _find(nm)
		if it == null:
			continue
		var hit := {"by": null}
		it.used.connect(func(by): hit["by"] = by, CONNECT_ONE_SHOT)
		s.global_position = SPOTS[nm]
		s.velocity = Vector3.ZERO
		await frames(4)
		var nb: int = h.blockers.size()
		await h.use(it, true)
		h._release_all()
		for f in 5:      # Benutzen-Ereignis (parse_input_event) wird erst im nächsten Prozessbild verarbeitet
			await get_tree().process_frame
		check(hit["by"] == s, "Löser benutzt %s von %s aus" % [nm, SPOTS[nm]],
			"Blocker: %s, Ende bei %s, angeboten %s, Sicht %s" % [str(h.blockers.slice(nb)), s.global_position,
			pc.interact_target.name if pc.interact_target else "-", Interactable.sight_clear(s, it)])
	_finish()
