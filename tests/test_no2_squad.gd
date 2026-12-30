extends "res://tests/test_gameplay.gd"
## DH2-NO2b: In NORMANDY2 lief der 3. Truppmann nach „Folgen“ aus dem Einsatzgebiet (Out-Zone 0x2000 → Mission gescheitert).
## Ursache: sein Formationsplatz (Pfeil, 5 m östlich) liegt hinter einem Hindernis; das Navmesh erreicht ihn nur über
## einen Umweg von ~93 m quer durch die Out-Zone. Geprüft: Umweg-Lage existiert, Plätze sind kurz erreichbar, nach 20 s
## Folgen steht niemand außerhalb und alle bleiben beim Anführer.
##   tools\godot.cmd --headless -- --mission=no2_schwerttaenzer --autoplay=test_no2_squad


func _nav_len(map: RID, a: Vector3, b: Vector3) -> float:
	var p := NavigationServer3D.map_get_path(map, a, b, true)
	var ln := 0.0
	for k in range(1, p.size()):
		ln += p[k - 1].distance_to(p[k])
	return ln


func _run() -> void:
	for i in 600:
		if mission() and mission().squad and mission().squad.leader():
			break
		await get_tree().process_frame
	var m := mission() as OrigMission
	check(m != null, "Mission geladen")
	for i in 3000:
		if m.nav_ready and not (m.runtime and m.runtime.in_cutscene):
			break
		await frames(1)
	# r_n2_face_assigner.scr verteilt 14 deutsche und 5 amerikanische Gesichter
	var faces := {}
	for e in m.enemies:
		faces[e.model.face_texture] = int(faces.get(e.model.face_texture, 0)) + 1
	check(faces.size() >= 14 and m.runtime.face_missing.is_empty(), "Gegner tragen verschiedene Gesichter",
		"%d Gesichter, %d Zuweisungen: %s; fehlend %s" % [faces.size(), m.runtime.face_switches, faces, m.runtime.face_missing])
	isolate_enemies([])
	var sq := m.squad
	var lead := sq.leader()
	var map := lead.get_world_3d().navigation_map
	# 1) Lage wie im Fehlerfall: ein ans Netz gehefteter Rohplatz ist nur über einen langen Umweg erreichbar
	var worst := 0.0
	var i := 1
	for f in sq._followers(lead):
		var raw := sq._snap(sq._raw_slot(i, lead), map)
		worst = maxf(worst, _nav_len(map, lead.global_position, raw) - lead.global_position.distance_to(raw))
		i += 1
	check(worst > 30.0, "Fehlerlage: ein Rohplatz am Start liegt hinter einem Hindernis (Umweg > 30 m)", "%.0f m" % worst)
	# 2) Formationsplätze sind kurz erreichbar (≤ 2 × Luftlinie + 3 m)
	var ok := true
	var info := []
	var slots := sq.formation_slots(lead)
	for f in slots:
		var p: Vector3 = slots[f]
		var air := lead.global_position.distance_to(p)
		var ln := _nav_len(map, lead.global_position, p)
		info.append("%.1f/%.1f" % [air, ln])
		ok = ok and ln <= air * 2.0 + 3.0 + 0.5
	check(ok, "Formationsplätze ohne Umweg erreichbar", ", ".join(info))
	# 3) 20 s Folgen am Start: niemand in der Out-Zone, alle nahe beim Anführer
	for f in sq._followers(lead):
		sq.brain_of(f).set_order(SquadBrain.Order.FOLLOW)
	var area: Node = m.find_child("MissionArea", true, false)
	var out := false
	for k in 20:
		await seconds(1.0)
		if area and int(area.team_flags()) & 0x2000:
			out = true
	var far := []
	for f in sq._followers(lead):
		if f.global_position.distance_to(lead.global_position) > 10.0:
			far.append("%s %.0f m" % [f.name, f.global_position.distance_to(lead.global_position)])
	check(area != null and not out and m.finished == false, "20 s Folgen: niemand verlässt das Einsatzgebiet")
	check(far.is_empty(), "20 s Folgen: alle Kameraden ≤ 10 m beim Anführer", ", ".join(far))
	_finish()
