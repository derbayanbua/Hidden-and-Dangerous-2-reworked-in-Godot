extends "res://tests/test_gameplay.gd"
## DH2-NOa (GAP §8 NO-1/NO2-6, NO-3) in NORMANDY „Leuchtturm“:
##  1) Granatenwerfer N42 (einzige Waffe Stielhandgranate 39): HUMAN_Attack(N42_attack01, 1000) → wirft er?
##  2) N24 im Blutbad: Whenever player hebt Suspend auf, ohne HUMAN_SETEVENTS(true) → nicht für Reize angemeldet,
##     sieht den Spieler und bleibt ruhig (Gegenprobe --noa=0: kämpft wie vorher).
##  3) Treffer an N24 ohne Ereignisse → OnAlarm (schlafend und wach), Gegenprobe --noa=0 ohne.
##   tools\godot.cmd --headless -- --mission=no1_leuchtturm --autoplay=test_noa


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
	isolate_enemies(["N42", "N24"])
	await _grenade(m)
	await _calm(m)
	await _hit(m)
	_no_climb_through_ceiling(m.squad.leader())
	_finish()


## Vorkragende Kanten sind erkletterbar, aber nicht durch den Balken über dem Kopf (Tunnel m_mist → Raum F_room17)
func _no_climb_through_ceiling(s: Soldier) -> void:
	var through := 0
	for i in 72:
		s.global_position = Vector3(-4.8, 5.6, -92.3)
		s.look_yaw = TAU * i / 72.0
		s.rotation.y = s.look_yaw
		if s.try_climb() and s._climb_to.y > 7.0:
			through += 1
		s._climb_t = 0.0
	check(through == 0, "Kein Klettern durch die Decke", "%d von 72 Winkeln" % through)


## 3) Treffer trotz HUMAN_SETEVENTS(false) → OnAlarm (0x590400 [B], ALPS1 ge_12–15_car: SetAlarmType(64,1) → EndScript),
##    schlafend ohne Anmeldung (ARC-4-Weg) und wach unter Skriptführung; Gegenprobe --noa=0: kein OnAlarm (Stand davor).
func _hit(m: OrigMission) -> void:
	var s := m.runtime.find_frame("N24") as Soldier
	var lead := m.squad.leader()
	if s == null or not s.alive:
		check(false, "N24 lebt für die Trefferprobe")
		return
	var b := s.get_node("EnemyBrain") as EnemyBrain
	b.alarm_mask |= EnemyBrain.AL_HURT      # Art „verwundet“ erlaubt wie bei ge_12_car
	b.events_enabled = false
	for c in [[true, false, "schlafend, abgemeldet"], [false, true, "wach, Skriptführung"]]:
		for noa in ["0", "1"]:                 # Gegenprobe zuerst: das Skript reagiert nur auf den ersten OnAlarm
			Game.cli["noa"] = noa
			b.suspended = c[0]
			b.stimuli_registered = false
			b.script_control = c[1]
			b.calm_down(false)
			b.last_alarm_type = 0
			s.last_attacker = lead
			b._on_damaged(1.0, &"body")
			var got: bool = b.last_alarm_type == EnemyBrain.AL_HURT
			var info := "Art %d, susp %s, Skript %s, ev %s" % [b.last_alarm_type, b.suspended, b.script_control, b.events_enabled]
			if noa == "1":
				check(got, "Treffer ohne Ereignisse → OnAlarm (%s)" % c[2], info)
			else:
				check(not got, "Gegenprobe --noa=0: Treffer ohne Ereignisse ohne OnAlarm (%s)" % c[2], info)
			await frames(2)
	Game.cli.erase("noa")


func _grenade(m: OrigMission) -> void:
	var s := m.runtime.find_frame("N42") as Soldier
	var tgt := m.runtime.find_frame("N42_attack01")
	check(s != null and tgt != null, "N42 und N42_attack01 gefunden")
	if s == null or tgt == null:
		return
	var b := s.get_node("EnemyBrain") as EnemyBrain
	var nade: Weapon = s.weapons[WeaponData.Slot.GRENADE] if s.weapons.size() > WeaponData.Slot.GRENADE else null
	var slots := []
	for w in s.weapons:
		slots.append(String(w.data.id) if w else "-")
	var n0 := nade.total_ammo() if nade else 0
	check(nade != null and n0 > 0, "N42 trägt nur Granaten", "Plätze %s, aktuell %d, Granaten %d" % [slots, s.current_slot, n0])
	var thrown := [0]
	s.grenade_released.connect(func(_g): thrown[0] += 1)
	b.suspended = false
	# wie ls_runtime HUMAN_ATTACK: Ziel = Frame, 1000 ms, kein IllFire-Flag
	b.script_attack_order(tgt, 1.0, false)
	for k in 360:
		await frames(1)
		if thrown[0] > 0:
			break
	await seconds(0.5)
	check(thrown[0] >= 1, "N42 wirft beim Angriffsbefehl eine Granate", "geworfen %d, Granaten %d → %d, Abstand %.1f m" % [
		thrown[0], n0, nade.total_ammo() if nade else 0, s.global_position.distance_to(tgt.global_position)])
	check(b.ill_fire_done(), "Angriffsbefehl beendet (Skript wartet nicht)")
	# danach ruhig: N42 aus dem Weg
	b.enabled = false
	s.global_position = Vector3(-120, 30, -100)
	s.set_physics_process(false)


func _calm(m: OrigMission) -> void:
	var s := m.runtime.find_frame("N24") as Soldier
	var lead := m.squad.leader()
	check(s != null, "N24 gefunden")
	if s == null:
		return
	for f in m.squad.members:
		if f != lead:
			f.global_position = Vector3(-110, 30, -110)
			f.set_physics_process(false)
	var b := s.get_node("EnemyBrain") as EnemyBrain
	check(b.suspended and not b.stimuli_registered and not b.events_enabled, "N24 schläft, abgemeldet, ohne Ereignisse",
		"susp %s reg %s ev %s" % [b.suspended, b.stimuli_registered, b.events_enabled])
	var spot := _seen_spot(s, lead)
	check(spot.is_finite(), "Standplatz mit freier Sicht vor N24", "N24 bei %s, Platz %s" % [s.global_position, spot])
	if not spot.is_finite():
		return
	Game.cli["r7"] = "0"          # hier geht es nur um die Reizanmeldung, nicht um die Skriptführung (R-7)
	for run in [["1", false], ["0", true]]:
		Game.cli["noa"] = run[0]
		b.calm_down()
		b.script_control = false
		b.target = null
		b.perception.awareness.clear()
		lead.global_position = spot
		lead.velocity = Vector3.ZERO
		var to := spot - s.global_position
		s.look_yaw = atan2(-to.x, -to.z)     # Spieler im Sichtkegel
		b.suspended = false          # Blutbad: Whenever player → HUMAN_Suspend(false), kein SETEVENTS(true)
		var w := s.current_weapon()
		var a0 := w.total_ammo() if w else 0
		var seen := false
		for k in 240:
			lead.health = lead.max_health     # unverwundbar wie im Löser, sonst sieht die zweite Runde niemanden
			await frames(1)
			seen = seen or b.perception.visible_now.get(lead, false)   # ruhig dreht er sich zum Posten zurück
		var fought: bool = b.state == EnemyBrain.State.COMBAT or (w != null and w.total_ammo() < a0)
		var info := "Zustand %s, Munition %d → %d, Abstand %.1f m, sichtbar %s, Spieler lebt %s" % [EnemyBrain.State.keys()[b.state],
			a0, w.total_ammo() if w else 0, s.global_position.distance_to(lead.global_position), seen, lead.alive]
		check(seen, "N24 sieht den Spieler (noa=%s)" % run[0], info)
		if run[1]:
			check(fought, "Gegenprobe --noa=0: N24 kämpft selbst (Stand davor)", info)
		else:
			check(not fought, "N24 ohne SETEVENTS(true) bleibt ruhig, obwohl der Spieler vor ihm steht", info)
		b.suspended = true
		b.calm_down()
		lead.global_position = spot + Vector3(0, 0, 60)
		await seconds(0.5)
	Game.cli.erase("noa")
	Game.cli.erase("r7")


## Navmesh-Punkt 8–12 m vor N24 mit freier Sicht (Augenhöhe), sonst INF
func _seen_spot(s: Soldier, lead: Soldier) -> Vector3:
	var map: RID = s.get_world_3d().navigation_map
	var space := s.get_world_3d().direct_space_state
	var fwd := Vector3(-sin(s.look_yaw), 0, -cos(s.look_yaw))
	for r in [10.0, 8.0, 6.0, 12.0, 4.0, 15.0]:
		for i in 16:
			var a := TAU * (i if i < 8 else 8 - i) / 16.0     # erst nach vorn, dann seitlich/hinten
			var want: Vector3 = s.global_position + fwd.rotated(Vector3.UP, a) * r
			var p := NavigationServer3D.map_get_closest_point(map, want)
			if Vector2(p.x - want.x, p.z - want.z).length() > 1.0:
				continue
			var q := PhysicsRayQueryParameters3D.create(s.global_position + Vector3.UP * 1.6, p + Vector3.UP * 1.5, 1)
			var ex: Array[RID] = s.exclude_rids()
			ex.append_array(lead.exclude_rids())
			q.exclude = ex
			if space.intersect_ray(q).is_empty():
				return p + Vector3.UP * 0.1
	return Vector3.INF
