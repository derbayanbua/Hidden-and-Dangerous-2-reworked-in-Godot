extends "res://tests/test_gameplay.gd"
## DH2-NAV2: ARCTIC4 – abbrechende Eisschollen Kra_1..3 nicht im Wegenetz, Kameraden folgen nach dem Abbruch.
##   tools\godot.cmd --headless -- --mission=a4_eisberg --autoplay=test_nav2

const FLOES := ["Kra_1", "Kra_2", "Kra_3"]
const WEST := Vector3(-184.8, 3.5, -32.2)     ## Westkante von Kra_3
const ICE := Vector3(-165.2, 0.2, -42.6)      ## Meereis unter Kra_3
const GOAL := Vector3(-18.7, 4.4, -1.2)       ## Offizier

var m: OrigMission


func _floe_at(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.8, p + Vector3.DOWN * 1.2, 1)
	var h := m.get_world_3d().direct_space_state.intersect_ray(q)
	var n: Node = h.collider if h else null
	while n != null and n != m:
		if String(n.name) in FLOES:
			return true
		n = n.get_parent()
	return false


## Netzfläche, die nach dem Abbruch in der Luft hinge: nur eine Scholle trägt sie, kein anderer Boden
func _only_floe(p: Vector3) -> bool:
	if not _floe_at(p):
		return false
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.8, p + Vector3.DOWN * 1.2, 1)
	var rids: Array[RID] = []
	for f: String in FLOES:
		for b: StaticBody3D in (m.orig.nodes[f] as Node).find_children("*", "StaticBody3D", true, false):
			rids.append(b.get_rid())
	q.exclude = rids
	var h := m.get_world_3d().direct_space_state.intersect_ray(q)
	print("NAV2: Netzfläche %s an einer Scholle, Boden darunter %s" % [p, h.position if h else "keiner"])
	return h.is_empty()


func _path(a: Vector3, b: Vector3) -> PackedVector3Array:
	var q := NavigationPathQueryParameters3D.new()
	q.map = m.nav_region.get_navigation_map()
	q.start_position = a
	q.target_position = b
	q.path_search_max_polygons = 0
	var r := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, r)
	return r.get_path()


func _put(s: Soldier, p: Vector3) -> void:
	s.global_position = NavigationServer3D.map_get_closest_point(m.nav_region.get_navigation_map(), p) + Vector3.UP * 0.3
	s.velocity = Vector3.ZERO


func _run() -> void:
	for i in 2400:
		if mission() and mission().squad and mission().squad.leader() and mission().get("runtime"):
			break
		await get_tree().process_frame
	m = mission() as OrigMission
	m.finished = true
	await seconds(2.0)
	if m.runtime.in_cutscene:
		m.runtime.end_cutscene()
	while not m.nav_ready:
		await seconds(0.5)
	isolate_enemies([])

	# --- Wegenetz bei noch stehenden Schollen ---
	var solid := 0
	for p: Vector3 in [Vector3(-163.3, 2.3, -40.6), Vector3(-177.7, 3.1, -33.4)]:
		solid += int(_floe_at(p))
	check(solid == 2, "Schollen tragen weiter (Physik unverändert)")
	var on := 0
	for reg: NavigationRegion3D in m.find_children("*", "NavigationRegion3D", true, false):
		var nm := reg.navigation_mesh
		if nm == null:
			continue
		var vs := nm.get_vertices()
		for i in nm.get_polygon_count():
			var c := Vector3.ZERO
			var pg := nm.get_polygon(i)
			for k in pg:
				c += vs[k]
			on += int(_only_floe(reg.global_transform * (c / pg.size())))
	check(on == 0, "Keine Netzfläche, die nur eine Scholle trägt", "%d Polygone" % on)
	for from: Vector3 in [WEST, ICE, m.squad.leader().global_position]:
		var path := _path(from, GOAL)
		var bad := 0
		for p in path:
			bad += int(_floe_at(p))
		check(path.size() > 1 and path[-1].distance_to(GOAL) < 2.0 and bad == 0, "Weg zum Offizier ab %s" % from.round(),
			"Ende %s, %d Punkte auf Schollen" % [path[-1] if path.size() > 0 else "-", bad])

	# --- Abbruch durch das Originalskript, danach folgen die Kameraden (oben an der Kante und unten auf dem Eis) ---
	var lead := m.squad.leader()
	for s in m.squad.members:
		s.max_health = 100000.0
		s.health = s.max_health
	_put(lead, WEST)
	for i in 60:
		if not _floe_at(Vector3(-163.3, 2.3, -40.6)):
			break
		await seconds(0.5)
	check(not _floe_at(Vector3(-163.3, 2.3, -40.6)), "Scholle Kra_3 bricht ab")
	await seconds(3.0)
	var mates: Array[Soldier] = []
	for s in m.squad.alive_members():
		if s != lead:
			mates.append(s)
	for i in mates.size():
		_put(mates[i], ICE if i == 0 else WEST + Vector3(-1.5 * i, 0, 1.5))
	var way := _path(WEST, GOAL)
	var ahead := way[0]
	var left := 60.0                    # 60 m weiter auf dem Weg zum Offizier
	for i in range(1, way.size()):
		left -= way[i].distance_to(way[i - 1])
		ahead = way[i]
		if left <= 0.0:
			break
	_put(lead, ahead)
	m.squad.order_all(SquadBrain.Order.FOLLOW)
	var t := 0.0
	var far := INF
	while t < 90.0 and far > 12.0:
		await seconds(1.0)
		t += 1.0
		far = 0.0
		for s in mates:
			far = maxf(far, s.global_position.distance_to(lead.global_position))
	check(not mates.is_empty() and far <= 12.0, "Kameraden folgen nach dem Abbruch",
		"%d Kameraden, größter Abstand %.1f m nach %.0f s" % [mates.size(), far, t])
	_finish()
