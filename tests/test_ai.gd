extends "res://tests/test_gameplay.gd"
## B-020: Einzelspieler-KI nach dem Original in ARCTIC1 (a1_blizzard).
##   tools\godot.cmd --headless -- --mission=a1_blizzard --autoplay=test_ai
## Prüft: ruhende Akteure (HUMAN_Suspend) bleiben stehen, Patrouille startet bei Spielernähe (Whenever _PlayerInRange),
## Übergabe Zombie → Defensiv nach OnAlarm (Kampf statt Wache), Aktionsradius/Suchdauer/Moduswechsel aus hd2.exe,
## Hund mit Originalanimationen (folgt, greift an, beißt < 2,1 m, stirbt), niemand fällt durch die Welt.


func _run() -> void:
	for i in 2400:
		if mission() and mission().squad and mission().squad.leader() and mission().get("runtime"):
			break
		await get_tree().process_frame
	var m := mission()
	var rt: LsRuntime = m.runtime
	await seconds(2.0)
	if rt.in_cutscene:
		rt.end_cutscene()
	for i in 1200:
		if m.nav_ready:
			break
		await get_tree().process_frame
	for sm in m.squad.members:
		sm.max_health = 100000.0
		sm.health = sm.max_health
	var c: Soldier = m.squad.members[0]
	var space := m.get_viewport().world_3d.direct_space_state
	if String(Game.cli.get("phase", "")) == "fsm":
		await _run_fsm(m, rt, c, space)
		_finish()
		return
	if String(Game.cli.get("phase", "")) == "aim":
		await _run_aim(m, rt, c, space)
		_finish()
		return
	if String(Game.cli.get("phase", "")) == "fight":
		await _run_fight(m, rt, c, space)
		_finish()
		return
	if String(Game.cli.get("phase", "")) == "ap6":
		await _run_ap6(m, rt, c, space)
		_finish()
		return
	var start := {}
	for k in rt.actors:
		var n = rt.actors[k]
		if (n is Soldier and not m.squad.members.has(n)) or n is Dog:
			start[k] = (n as Node3D).global_position

	# 1) Ruhender Akteur bewegt sich nicht (Kanisternik lief früher mit eingefrorener Laufabsicht aus der Karte)
	var kan := rt.actors.get("KANISTERNIK") as Soldier
	var kb := kan.get_node("EnemyBrain") as EnemyBrain
	var k0 := kan.global_position
	await seconds(6.0)
	check(kb.suspended and kan.global_position.distance_to(k0) < 0.5 and kan.move_input == Vector3.ZERO,
		"HUMAN_Suspend: Kanisternik bleibt stehen", "susp=%s bewegt %.1f m" % [kb.suspended, kan.global_position.distance_to(k0)])

	# 2) Aktionsradius/Modus (hd2.exe 0x547AD0/0x547AF0/0x5484B0)
	var w1 := rt.actors.get("WALKER_GUARD_1") as Soldier
	var b1 := w1.get_node("EnemyBrain") as EnemyBrain
	var sight := float(w1.get_meta("orig_params", {}).get("sight_range", 0))
	# G-17 (0.13): Postenradius rand·10 + 20 m, getrennt von der Alarmweite max(Sicht/2; 50) m
	check(b1.ai_mode == EnemyBrain.Mode.DEFENSIVE and b1.leash_radius() >= 20.0 and b1.leash_radius() <= 30.0
		and b1.leash_radius() == b1.post_radius_def and is_equal_approx(b1.alert_range(), maxf(sight * 0.5, 50.0)),
		"Defensiv: Postenradius 20–30 m, Alarmweite max(Sicht/2, 50) m", "%.1f m / %.1f m bei Sicht %.0f" % [
		b1.leash_radius(), b1.alert_range(), sight])
	b1.ai_mode = EnemyBrain.Mode.AGGRESSIVE
	check(b1.leash_radius() == INF, "Aggressiv: Aktionsradius unbegrenzt")
	var h0 := w1.health
	w1.health = w1.max_health * 0.45
	b1._on_damaged(0.0, &"torso")
	check(b1.ai_mode == EnemyBrain.Mode.DEFENSIVE, "Aggressiv → defensiv unter 50 % Gesundheit (0x5484B0)")
	w1.health = h0
	check(not b1._in_leash(b1.home_pos + Vector3(60, 0, 0)) and b1._leash_clamp(b1.home_pos + Vector3(60, 0, 0)).distance_to(b1.home_pos) <= b1.leash_radius() + 0.01,
		"Defensiv: Ziele außerhalb des Radius werden auf den Radius zurückgeholt")
	# B-021/G-17: Zombie = Modus 0x400 (Opcode 0xCF): Postenradius rand·5 + 7 m, Alarmweite max(Sicht/3; 25) m
	b1.zombie_mode = true
	check(b1.leash_radius() >= 7.0 and b1.leash_radius() <= 12.0 and is_equal_approx(b1.alert_range(), maxf(sight / 3.0, 25.0)),
		"Zombie (0x400): Postenradius 7–12 m, Alarmweite max(Sicht/3, 25) m", "%.1f m / %.1f m" % [b1.leash_radius(), b1.alert_range()])
	b1.zombie_mode = false
	Game.cli["orig_fight"] = "0"
	check(is_equal_approx(b1.leash_radius(), minf(sight * 0.5, 50.0)), "--orig_fight=0: alte Leine min(Sicht/2, 50) m (0.12.10)")
	Game.cli.erase("orig_fight")
	# B-021: Wahrnehmungsformel 0x5A59E0 (Sichtbarkeitsweite) und Kegel ±50° (0x570280)
	var per := w1.get_node("Perception") as Perception
	var me := (get_tree().get_nodes_in_group("team_0")[0]) as Soldier
	await get_tree().physics_frame
	check(per.orig_formula, "Originalformel aktiv (Originalmission offline)")
	# AP-7: Grundwert nach Waffenhaltung (50 weg / 70 bereit / 100 Anschlag), nicht nach Körperhaltung
	var am0 := me.aiming
	me.aiming = false
	var vr := per.orig_visibility_distance(me)
	me.aiming = true
	var va := per.orig_visibility_distance(me)
	me.aiming = am0
	check(va > vr and vr <= 70.0 + 0.01 and va <= 100.0 + 0.01 or me.seconds_since_shot() < 8.0,
		"Sichtbarkeitsweite bereit ≤ 70 m < Anschlag ≤ 100 m (× Licht)", "bereit %.1f, Anschlag %.1f" % [vr, va])

	# 3) Spielernähe hebt HUMAN_Suspend auf, Patrouille (r_arc1a_walker1.scr) läuft
	var gp := w1.global_position + Vector3(0, 0, 80)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(gp + Vector3.UP * 200, gp + Vector3.DOWN * 200, 1))
	c.global_position = (hit.position as Vector3) + Vector3.UP * 0.3 if not hit.is_empty() else gp
	c.velocity = Vector3.ZERO
	c.stance_request = Soldier.Stance.PRONE
	var wp0 := w1.global_position
	await seconds(14.0)
	check(not b1.suspended, "Whenever _PlayerInRange(110): Wache wird aktiv", "susp=%s" % b1.suspended)
	check(w1.global_position.distance_to(wp0) > 2.0 or b1._alarm_notified, "Walker 1 patrouilliert (HUMAN_Move walker1_*)",
		"bewegt %.1f m, Zombie=%s, Alarm=%s" % [w1.global_position.distance_to(wp0), b1.script_control, b1._alarm_notified])

	# 4) Übergabe nach OnAlarm: Zombie → Defensiv + EndScript; die KI kämpft (vorher: blieb in „Wache“)
	var fwd := w1.aim_direction()
	fwd.y = 0.0
	var tp := w1.global_position + fwd.normalized() * 14.0
	hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(tp + Vector3.UP * 20, tp + Vector3.DOWN * 40, 1))
	c.global_position = (hit.position as Vector3) + Vector3.UP * 0.3 if not hit.is_empty() else tp
	c.stance_request = Soldier.Stance.STAND
	var engaged := false
	for i in 40:
		await seconds(0.25)
		if not w1.alive or (b1.state == EnemyBrain.State.COMBAT and not b1.script_control):
			engaged = true
			break
	check(engaged, "Nach OnAlarm übernimmt die eigene KI (Kampf)", "Zustand %s, Zombie %s, Alarm %s, aw %.2f" % [
		b1.state_name(), b1.script_control, b1._alarm_notified, b1.perception.awareness.get(c, 0.0)])

	# 5) Hund (PES_00, Besitzer walker_guard_4): Originalanimationen, Angriff, Biss, Tod
	var dog := rt.actors.get("PES_00") as Dog
	check(dog != null and dog._anim != null and dog._anim.has_animation("run") and dog._anim.has_animation("attack"),
		"Hund mit Originalanimationen (dog_anim.sav → characters/(pes.glb)")
	if dog and dog.alive:
		var dp := dog.global_position + Vector3(4, 0, 0)
		c.global_position = dp + Vector3.UP * 0.3
		c.velocity = Vector3.ZERO
		dog.raise(c)
		var hp0 := c.health
		var saw_attack := false
		var saw_run := false
		for i in 60:
			await seconds(0.1)
			saw_attack = saw_attack or dog._cur_anim == "attack"
			saw_run = saw_run or dog._cur_anim in ["run", "walk"]
		check(saw_attack and c.health < hp0, "Hund greift an: Angriffsclip und Biss", "Clip %s, Schaden %.1f" % [dog._cur_anim, hp0 - c.health])
		check(dog.BITE_RANGE == 2.1, "Bissreichweite 2,1 m (0x5C49A0)")
		dog.apply_hit(100000.0, &"torso", c, Vector3.ZERO)
		await seconds(0.3)
		check(not dog.alive and dog._cur_anim.begins_with("death"), "Hund stirbt mit Todesclip", dog._cur_anim)

	# 6) Niemand fällt durch die Welt
	var fell: Array = []
	for k in start:
		var n = rt.actors.get(k)
		if is_instance_valid(n) and (n as Node3D).global_position.y < (start[k] as Vector3).y - 5.0:
			fell.append("%s %.1f→%.1f" % [k, (start[k] as Vector3).y, (n as Node3D).global_position.y])
	check(fell.is_empty(), "Kein Akteur fällt durch die Welt", str(fell))

	# 7) DH2-T2c: abgeschaltetes Gehirn hinterlässt keine Laufabsicht (V-1); unter Kartenminimum − 50 m stirbt die Figur (V-2)
	var tg := rt.actors.get("TREEGUARD_2") as Soldier
	var tb := tg.get_node("EnemyBrain") as EnemyBrain if tg else null
	if tb and tg.alive:
		tb.enabled = false
		tg.move_input = Vector3(1, 0, 0)
		tg.trigger = true
		var t0 := tg.global_position
		await seconds(1.0)
		check(tg.move_input == Vector3.ZERO and not tg.trigger and tg.global_position.distance_to(t0) < 0.5,
			"V-1: Gehirn aus → keine stehengebliebene Laufabsicht/kein Abzug", "Absicht %s, bewegt %.1f m" % [
			tg.move_input, tg.global_position.distance_to(t0)])
		tb.enabled = true
	else:
		check(false, "V-1: TreeGuard_2 vorhanden und lebend")
	var low := rt.actors.get("TREEGUARD_3") as Soldier
	check(is_finite(m.kill_floor_y) and m.kill_floor_y < c.global_position.y - Mission.KILL_FLOOR_DEPTH,
		"V-2: Untergrenze aus der Kartengeometrie gesetzt", "kill_floor_y %.1f" % m.kill_floor_y)
	if low and low.alive and is_finite(m.kill_floor_y):
		var lp := low.global_position
		low.global_position = Vector3(lp.x, m.kill_floor_y + 1.0, lp.z)
		low.velocity = Vector3.ZERO
		await seconds(0.3)
		var above_ok := low.alive
		low.global_position = Vector3(lp.x, m.kill_floor_y - 1.0, lp.z)
		await seconds(0.3)
		check(above_ok and not low.alive and String(low.get_meta("last_cause", "")) == "fall",
			"V-2: unter Kartenminimum − 50 m stirbt die Figur wie bei einem Sturz", "über Grenze lebend %s, darunter lebend %s" % [
			above_ok, low.alive])
		var mate: Soldier = m.squad.members[1] if m.squad.members.size() > 1 else null
		if mate:
			var mp0 := mate.global_position
			mate.global_position = Vector3(lp.x + 2.0, m.kill_floor_y - 1.0, lp.z)
			await seconds(0.3)
			check(mate.alive, "V4: Truppsoldat unter der Grenze lebt offline weiter (Grenze nur für Gegner)")
			mate.global_position = mp0
			mate.velocity = Vector3.ZERO
	else:
		check(false, "V-2: TreeGuard_3 vorhanden und lebend")
	await _run_arc1(rt, c)
	_finish()


const SRC_ARC1 := """
Integer x;
x = 1;
EndScript();
OnAlarm() { x = 2; }
OnUse() { x = 9; }
OnAlarmDone() { x = 3; }
OnCutsceneDone(4) { x = 5; }
"""


func _arc_x(vm: LsVM) -> int:
	return int(vm.vars.get("X", vm.vars.get("x", 0)))


## DH2-ARC1 (docs/GAP_MISSIONEN_KI.md §5.3): ARC-1 Stufe 1, ARC-4, ARC-5, ARC-6, A1-2
func _run_arc1(rt: LsRuntime, c: Soldier) -> void:
	var cc := LsCompiler.compile(SRC_ARC1, "arc1")
	check(cc.ok(), "ARC-1: Testskript kompiliert", str(cc.errors))
	var vm := LsVM.new(cc, null, rt)
	vm.tick(0.0)
	check(vm.terminated and _arc_x(vm) == 1, "ARC-1: EndScript beendet den Ablauf")
	check(not vm.fire("ONALARM") and not vm.fire("ONUSE"), "ARC-1: OnAlarm/OnUse nach EndScript stumm (0x41DA20/0x41D960)")
	check(vm.fire("ONALARMDONE"), "ARC-1: OnAlarmDone belebt das Skript (0x41DA80)")
	vm.tick(0.016)
	check(_arc_x(vm) == 3 and not vm.terminated and not vm.death_revived, "ARC-1: OnAlarmDone läuft, Skript führt wieder",
		"x=%d" % _arc_x(vm))
	var vc := LsVM.new(cc, null, rt)
	vc.tick(0.0)
	check(vc.fire("ONCUTSCENEDONE:4"), "ARC-1: OnCutsceneDone belebt das Skript (0x41DAE0)")
	vc.tick(0.016)
	check(_arc_x(vc) == 5, "ARC-1: OnCutsceneDone läuft", "x=%d" % _arc_x(vc))

	var es := rt.actors.get("PLANE_GUARD_3") as Soldier
	var eb := es.get_node("EnemyBrain") as EnemyBrain if es else null
	if eb == null or not es.alive:
		check(false, "ARC: Plane_guard_3 vorhanden und lebend")
		return
	var ve := LsVM.new(LsCompiler.new(), es, rt)
	# ARC-4: Suspend meldet ab, SETEVENTS(True) meldet an; angemeldet geht ein Reiz als OnAlarm ans Skript
	rt.call_api(ve, "HUMAN_SUSPEND", [["num", 1]])
	eb._alarm_notified = false
	eb.alarm_mask = 1023
	eb.script_alarm_enabled = true
	eb._on_heard(es.global_position + Vector3(5, 0, 0), &"gunshot", c)
	check(eb.suspended and not eb.stimuli_registered and not eb._alarm_notified, "ARC-4: suspendiert ohne Anmeldung kein Alarm")
	rt.call_api(ve, "HUMAN_SETEVENTS", [["num", 1]])
	eb._on_heard(es.global_position + Vector3(5, 0, 0), &"gunshot", c)
	check(eb.stimuli_registered and eb._alarm_notified and eb.last_alarm_type == EnemyBrain.AL_NEAR_SHOT
		and eb.state != EnemyBrain.State.COMBAT, "ARC-4: nach SETEVENTS(True) OnAlarm auch suspendiert, KI bleibt ruhig",
		"Art %d Zustand %s" % [eb.last_alarm_type, eb.state_name()])
	eb.stimuli_registered = false
	eb.suspended = true
	ve._call("ENDSCRIPT", [])
	check(not eb.suspended and eb.stimuli_registered, "ARC-4: EndScript hebt Suspend auf und meldet an (0x41984A)")
	# ARC-6: Rückgabe der KI → Moral +100 (Deckel); ARC-5: Skript-SetAlarm(False) ohne OnAlarmDone, ohne Moral
	eb.morale = 19.0
	eb._alarm_notified = true
	eb.state = EnemyBrain.State.COMBAT
	eb.set_state(EnemyBrain.State.GUARD)
	check(not eb._alarm_notified and is_equal_approx(eb.morale, eb.morale_initial), "ARC-6: Alarmende hebt die Moral um 100 (Deckel Grundmoral)",
		"%.0f" % eb.morale)
	eb.morale = 19.0
	eb._alarm_notified = true
	eb.state = EnemyBrain.State.COMBAT
	rt.call_api(ve, "HUMAN_SETALARM", [["num", 0]])
	check(not eb._alarm_notified and is_equal_approx(eb.morale, 19.0) and eb.state != EnemyBrain.State.COMBAT,
		"ARC-5: HUMAN_SetAlarm(False) gibt frei, ohne OnAlarmDone", "Moral %.0f" % eb.morale)
	# A1-2 [E]: BoardVehicle("", True, 0) sitzt nicht ab; ("", False) weiter Absitzen
	es.set_meta("mg_post", es)
	rt.call_api(ve, "HUMAN_BOARDVEHICLE", [["str", ""], ["num", 1], ["num", 0]])
	var kept := es.has_meta("mg_post")
	rt.call_api(ve, "HUMAN_BOARDVEHICLE", [["str", ""], ["num", 0], ["num", 0]])
	check(kept and not es.has_meta("mg_post"), "A1-2: leerer Name + einsteigen tut nichts, aussteigen bleibt")
	await _run_no2(rt, es, eb, c)


## DH2-NO2a (docs/GAP_MISSIONEN_KI.md §6): NO2-2, NO2-3 (ARC-2), NO2-4 (ARC-3/ARC-7 Einzelkorrektur), NO2-5
func _run_no2(rt: LsRuntime, es: Soldier, eb: EnemyBrain, c: Soldier) -> void:
	# NO2-2 [E]: Feuerauftrag im Schlaf verfällt, nach dem Wecken kein Nachschießen
	eb.suspended = true
	eb.script_attack_order(c, 5.0, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(eb.ill_fire_done() and eb.attack_done(), "NO2-2: Feuerauftrag an Suspendierten blockiert das Skript nicht")
	eb.suspended = false
	await get_tree().physics_frame
	check(eb._ill_fire_t <= 0.0 and eb.attack_left <= 0.0 and not es.trigger, "NO2-2: nach dem Wecken kein alter Auftrag")
	# NO2-3 (ARC-2): Skriptsicht bleibt bei Feindsicht (keine Anhebung auf 120 m)
	eb.alarm_mask = 1023
	eb.state = EnemyBrain.State.GUARD
	eb.perception.sight_range = 55.0
	eb._on_detected(c)
	check(eb.state == EnemyBrain.State.COMBAT and is_equal_approx(eb.perception.sight_range, 55.0),
		"NO2-3: Feindsicht hebt die Skriptsicht nicht an", "Sicht %.0f Zustand %s" % [eb.perception.sight_range, eb.state_name()])
	# NO2-4 (ARC-7): gesperrte Sicht-Alarmart → kein Kampf; (ARC-3) Skript-Hocken bleibt in Ruhe
	eb.state = EnemyBrain.State.GUARD
	eb.alarm_mask = 1023 & ~EnemyBrain.AL_SEE
	eb._on_detected(c)
	check(eb.state == EnemyBrain.State.GUARD, "NO2-4: gesperrte Alarmart Sicht → kein Kampf", eb.state_name())
	eb.alarm_mask = 1023
	eb.script_stance = Soldier.Stance.CROUCH
	eb._guard(0.016)
	var crouched := es.stance_request == Soldier.Stance.CROUCH
	eb.script_stance = Soldier.Stance.STAND
	eb._guard(0.016)
	check(crouched and es.stance_request == Soldier.Stance.STAND, "NO2-4: Skript-Hocken bleibt in Ruhe, Stehen ebenso")
	eb.script_stance = -1
	# NO2-5 [E]: ausgeblendet + HUMAN_Kill → kein Todesschrei, keine Blutlache
	var v := rt.actors.get("PLANE_GUARD_4") as Soldier
	if v == null or not v.alive:
		check(false, "NO2-5: Plane_guard_4 vorhanden und lebend")
		return
	var vk := LsVM.new(LsCompiler.new(), es, rt)
	vk.vars["V"] = v
	var n115 := OrigAudio.played_count("speech", -1, OrigAudio.EV_DEATH)
	rt.call_api(vk, "FRM_SETON", [["var", "V"], ["num", 0]])
	rt.call_api(vk, "HUMAN_KILL", [["var", "V"]])
	check(not v.alive and v.has_meta("_blood_pool") and OrigAudio.played_count("speech", -1, OrigAudio.EV_DEATH) == n115,
		"NO2-5: ausgeblendete Figur stirbt ohne Laut und ohne Lache", "lebend %s Lache-Sperre %s" % [v.alive, v.has_meta("_blood_pool")])
	await _run_afa(es, eb, c)


## DH2-AFa (docs/GAP_MISSIONEN_KI.md §7): AF-7 (ARC-7 für Bordschützen/Stellungen), AF-4 (Warnschüsse), AF-6 (= ARC-2)
func _run_afa(es: Soldier, eb: EnemyBrain, c: Soldier) -> void:
	# AF-7: Sitz-/Stellungstakt mit gesperrter Sicht-Alarmart → kein Kampf; offene Maske → Kampf (Gegenprobe)
	eb.state = EnemyBrain.State.GUARD
	eb.script_control = false
	eb.target = c
	eb.perception.awareness[c] = 1.0
	eb.perception.visible_now[c] = true
	eb.alarm_mask = 1023 & ~EnemyBrain.AL_SEE
	eb._mounted_tick(0.016)
	var blocked := eb.state == EnemyBrain.State.GUARD
	eb.alarm_mask = 1023
	eb._mounted_tick(0.016)
	check(blocked and eb.state == EnemyBrain.State.COMBAT, "AF-7: Bordschütze mit gesperrter Sicht-Alarmart kämpft nicht, offen schon",
		"gesperrt Wache %s, offen %s" % [blocked, eb.state_name()])
	eb.cease_fire()
	eb.state = EnemyBrain.State.GUARD
	# AF-6 (= ARC-2, mit NO2-3 erledigt): Alarm hebt die Skriptsicht nicht an
	eb.perception.sight_range = 80.0
	eb._on_alarm(es.global_position + Vector3(20, 0, 0), null)
	check(is_equal_approx(eb.perception.sight_range, 80.0), "AF-6: Alarm lässt die Skriptsicht 80 m stehen",
		"%.0f" % eb.perception.sight_range)
	eb.state = EnemyBrain.State.GUARD
	# AF-4 [E]: HUMAN_Attack(Frame, 200) mit der Handwaffe gibt mindestens einen Schuss ab
	var w := es.current_weapon()
	if w == null:
		check(false, "AF-4: Plane_guard_3 hat eine Handwaffe")
		return
	var fr := Node3D.new()
	es.get_parent().add_child(fr)
	fr.global_position = es.global_position + Vector3(0, 8, 12)
	w.in_mag = maxi(w.in_mag, 5)
	var before := w.total_ammo()
	eb.suspended = false
	eb.script_attack_order(fr, 0.2, false)
	for k in 240:
		await get_tree().physics_frame
		if eb.ill_fire_done():
			break
	check(eb.ill_fire_done() and w.total_ammo() < before, "AF-4: Warnschüsse auf einen Frame (0,2 s) geben einen Schuss ab",
		"Munition %d → %d" % [before, w.total_ammo()])
	fr.queue_free()


## 0.13 (--phase=fight): Gefecht 0x548840 – Wache 0x548B00, Angriff 0x54AC40, Feuerfenster 0x547DA0, Stoß/Pause,
## Schalter --orig_fight=0 (docs/GAP_SPEC_gefecht_0.13.md).
func _run_fight(m, rt: LsRuntime, c: Soldier, space: PhysicsDirectSpaceState3D) -> void:
	var w1 := rt.actors.get("WALKER_GUARD_1") as Soldier
	var b1 := w1.get_node("EnemyBrain") as EnemyBrain
	var vm = rt.vm_for(w1)
	if vm:
		vm.paused = true
	b1.suspended = false
	b1.script_control = false
	await get_tree().physics_frame
	check(b1.orig_fight_on(), "Gefecht 0x548840 aktiv (Originalmission offline)")
	var r := RandomNumberGenerator.new()
	r.seed = 1312

	# 1) Stoß/Pause je Waffenart bei 5/50/100 m [B, ±10 %]
	var near := func(v: float, want: float) -> bool: return v >= want * 0.9 - 0.01 and v <= want * 1.1 + 0.01
	check(near.call(OrigFight.burst_ms(2, 5.0, r), 110.0) and near.call(OrigFight.burst_ms(2, 50.0, r), 50.0)
		and near.call(OrigFight.burst_ms(3, 5.0, r), 380.0) and near.call(OrigFight.burst_ms(3, 50.0, r), 95.0)
		and near.call(OrigFight.burst_ms(4, 50.0, r), 93.0) and near.call(OrigFight.burst_ms(5, 100.0, r), 380.0)
		and near.call(OrigFight.burst_ms(12, 5.0, r), 480.0), "Feuerstoß je Art: Pistole/MP/Gewehr/lMG/BAR")
	check(near.call(OrigFight.pause_ms(3, 5.0, r), 580.0) and near.call(OrigFight.pause_ms(3, 50.0, r), 1480.0)
		and near.call(OrigFight.pause_ms(4, 5.0, r), 480.0) and near.call(OrigFight.pause_ms(4, 100.0, r), 1780.0)
		and near.call(OrigFight.pause_ms(5, 100.0, r), 2520.0) and near.call(OrigFight.pause_ms(2, 50.0, r), 1000.0),
		"Pause je Art bei 5/50/100 m")
	var mid := OrigFight.burst_ms(3, 27.5, RandomNumberGenerator.new())
	var lin := lerpf(380.0, 95.0, (27.5 * 27.5 - 25.0) / (2500.0 - 25.0))
	check(near.call(mid, lin), "Stoß linear über das Abstandsquadrat (MP 27,5 m)", "%.0f ≈ %.0f" % [mid, lin])
	var bp_ok := OrigFight.brain_pause_ms(3.0, false, r) == 0.0
	for i in 50:
		var s := OrigFight.brain_pause_ms(100.0, false, r)
		var mv := OrigFight.brain_pause_ms(100.0, true, r)
		bp_ok = bp_ok and s >= 2000.0 and s <= 6000.0 and mv >= 700.0 and mv <= 1800.0
	check(bp_ok, "Gehirnpause: < 6 m 0, fern im Stand d·20–60 ms, unterwegs 700–1800 ms")

	# 2) Entfernungsbänder und Kampfpunktwahl: MP gegen Gewehr [B]
	check(OrigFight.band_of(3) == Vector2(6, 30) and OrigFight.band_of(4) == Vector2(10, 60) and OrigFight.band_of(-1) == Vector2(20, 60)
		and OrigFight.min_dist_of(6) == 4.0 and OrigFight.range_of(3) == 70.0 and OrigFight.range_of(4) == 250.0,
		"Bänder/Mindestabstand/Reichweite aus den Tabellen")
	check(OrigFight.point_kind(40.0, 3) == "approach" and OrigFight.point_kind(40.0, 4) == "band"
		and OrigFight.point_kind(8.0, 4) == "retreat" and OrigFight.point_kind(8.0, 3) == "band",
		"Kampfpunkt: 40 m MP nähert sich, Gewehr bleibt im Band; 8 m Gewehr weicht zurück, MP im Band")
	check(OrigFight.walk_fire(3) and OrigFight.walk_fire(2) and not OrigFight.walk_fire(4) and not OrigFight.walk_fire(5),
		"Im Gehen feuerbar: Pistole/MP, nicht Gewehr/lMG")

	# 3) Feuerfenster (Alarmzeit) 0x547DA0: Alarmweite, „Feind blickt auf mich“, Zombie
	var a_in := OrigFight.alert_load(0.0, false, true, 30.0, 50.0, false, r)
	var a_out := OrigFight.alert_load(0.0, false, true, 80.0, 50.0, false, r)
	var a_look := OrigFight.alert_load(0.0, false, true, 80.0, 50.0, true, r)
	var a_zom := OrigFight.alert_load(0.0, true, true, 20.0, 25.0, false, r)
	var a_full := OrigFight.alert_load(5000.0, false, true, 30.0, 50.0, false, r)
	check(a_in >= 7000.0 and a_in <= 12000.0 and a_out == 0.0 and a_look >= 7000.0 and a_zom >= 5000.0 and a_zom <= 9000.0
		and a_full == 5000.0, "Feuerfenster: innerhalb Alarmweite oder angeblickt laden (7–12 s, Zombie 5–9 s), sonst 0",
		"%.0f %.0f %.0f %.0f %.0f" % [a_in, a_out, a_look, a_zom, a_full])

	# 4) Wache (defensiv): Ziel → Deckung/Halten 6000 ms (Feind ≥ 10 m) → Feuern → neue Stellung
	for sm in m.squad.members:
		if sm != c:
			sm.global_position += Vector3(0, 0, 400)
	var fwd := w1.aim_direction()
	fwd.y = 0.0
	fwd = fwd.normalized()
	var tp := w1.global_position + fwd * 16.0
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(tp + Vector3.UP * 20, tp + Vector3.DOWN * 40, 1))
	c.global_position = (hit.position as Vector3) + Vector3.UP * 0.3 if not hit.is_empty() else tp
	c.velocity = Vector3.ZERO
	c.stance_request = Soldier.Stance.STAND
	b1.ai_mode = EnemyBrain.Mode.DEFENSIVE
	b1.alert_ms = 0.0
	b1.perception.awareness[c] = 1.0
	b1.look_at_point(c.global_position + Vector3.UP * 1.2, 1.0, 100.0)
	b1.target = c
	b1.state = EnemyBrain.State.GUARD
	b1.set_state(EnemyBrain.State.COMBAT)
	var shots := [0]
	var cb := func(_w): shots[0] += 1
	w1.shot_fired.connect(cb)
	var f: OrigFight = null
	for i in 80:
		await seconds(0.25)
		if b1.orig_fight != null:
			f = b1.orig_fight
		if f and f.history.count(OrigFight.W_PICK) >= 2 and f.history.has(OrigFight.W_FIRE):
			break
	check(f != null and f.task == OrigFight.TASK_GUARD, "Defensiv → Aufgabe 1 Wache", str(f.history if f else []))
	if f:
		check(f.history.has(OrigFight.W_FIRE), "Wache erreicht Feuern", str(f.history.slice(0, 16)))
		if f.history.has(OrigFight.W_HOLD):
			check(f.last_hold_ms == (OrigFight.HOLD_NEAR_MS if f.last_hold_dist < 10.0 else OrigFight.HOLD_FAR_MS),
				"Halten 6000 ms (Feind ≥ 10 m) bzw. 3000 ms (< 10 m)", "%.0f ms bei %.1f m" % [f.last_hold_ms, f.last_hold_dist])
		else:
			print("Wache ohne Halten (Postendeckung leer → sofort Feuern): %s" % str(f.history.slice(0, 16)))
		check(f.history.count(OrigFight.W_PICK) >= 2, "Wache: nach Ablauf der Haltezeit neue Stellung (Ziel wählen erneut)",
			str(f.history.slice(0, 24)))
		check(b1.alert_ms > 0.0 and shots[0] > 0, "Feind innerhalb der Alarmweite: Feuerfenster offen, Wache schießt",
			"A %.0f ms, Schüsse %d, Stöße %d" % [b1.alert_ms, shots[0], f.bursts])
	w1.shot_fired.disconnect(cb)

	# 5) Angriff (aggressiv): erste 2 s in Sicht → Bleiben und Feuern ohne Ortswechsel (2-s-Regel) [B]
	b1.ai_mode = EnemyBrain.Mode.AGGRESSIVE
	b1.state = EnemyBrain.State.GUARD
	b1.set_state(EnemyBrain.State.COMBAT)
	var af := OrigFight.new(b1)
	af.rng.seed = 77
	b1.orig_fight = af
	af.start()
	for i in 6:
		await get_tree().physics_frame
	check(af.task == OrigFight.TASK_ATTACK and af.history.slice(0, 3) == [OrigFight.A_PICK, OrigFight.A_MOVE, OrigFight.A_FIRE]
		and af.sight_ms < OrigFight.STAY_SIGHT_MS, "Angriff: S < 2000 ms → Bleiben, Feuern ohne Ortswechsel",
		str(af.history.slice(0, 8)))
	check(b1.alert_ms == OrigFight.ALERT_AGGR_MS, "Aggressiv: Feuerfenster fest 10000 ms")
	for i in 40:
		await seconds(0.25)
		if af.last_point_kind != "" or b1.orig_fight != af:
			break
	var kind := OrigFight.weapon_kind(w1.current_weapon())
	check(af.last_point_kind == OrigFight.point_kind(w1.global_position.distance_to(c.global_position), kind)
		or af.last_point_kind == "" and b1.orig_fight != af, "Nach 2 s Sicht: Kampfpunkt nach Entfernungsband der Waffe",
		"Art %d, %s, Folge %s" % [kind, af.last_point_kind, str(af.history.slice(0, 16))])

	# 6) Schalter --orig_fight=0: Stand 0.12.10 (nur Automat 0x549AE0)
	Game.cli["orig_fight"] = "0"
	b1.state = EnemyBrain.State.GUARD
	b1.set_state(EnemyBrain.State.COMBAT)
	for i in 4:
		await get_tree().physics_frame
	check(b1.orig_fight == null and b1.orig_fsm != null and not b1.orig_fight_on(), "--orig_fight=0: Kampf über 0x549AE0 wie 0.12.10")
	Game.cli.erase("orig_fight")

	# 7) [E] T2b: Knoten > 0,8 m über/unter der Wache bzw. ohne Navmesh-Weg fallen aus der Punktwahl
	# (a1 walker_guard_2 stand auf Podest-Knoten 2911 ohne Sicht). Wache dazu an den Start von walker_guard_2 (Boden).
	var net7 := OrigCombatFsm.walk_net(b1)
	var keep7 := w1.global_position
	b1.suspended = true
	w1.global_position = Vector3(6.57, 1.75, -87.85)
	w1.velocity = Vector3.ZERO
	for i in 4:
		await get_tree().physics_frame
	var f7 := OrigFight.new(b1)
	var me7 := w1.global_position
	var n2911: Vector3 = net7.base_pos[2911]
	var high7 := 0
	var low_ok := false
	for k in f7.reach_nodes(net7, 30.0):
		var q: Vector3 = net7.base_pos[k]
		if absf(q.y - me7.y) > OrigFight.MAX_RISE:
			high7 += 1
		elif not low_ok and absf(q.y - me7.y) < 0.3 and q.distance_to(me7) > 2.0:
			low_ok = f7.node_reachable(q)
	f7.target_pos = me7 + Vector3(25, 0, 0)
	var bp7 := f7._band_point(net7, 30.0, false)
	var rp7 := f7._retreat_point(net7, 5.0, 3)
	var flat := func(p: Vector3) -> bool: return not p.is_finite() or absf(p.y - me7.y) <= OrigFight.MAX_RISE
	check(absf(n2911.y - me7.y) > OrigFight.MAX_RISE and not f7.node_reachable(n2911) and low_ok,
		"Podest-Knoten 2911 nicht wählbar, Bodenknoten daneben schon",
		"Wache y %.2f, Knoten y %.2f, Bodenknoten %s" % [me7.y, n2911.y, low_ok])
	check(high7 > 0 and flat.call(bp7) and flat.call(rp7), "Punktwahl Band/Rückzug ohne erhöhte Knoten",
		"%d erhöhte Knoten in 30 m, Band %s, Rückzug %s" % [high7, bp7, rp7])
	w1.global_position = keep7
	b1.suspended = false
	b1.ai_mode = EnemyBrain.Mode.DEFENSIVE
	b1.calm_down()


## AP-6 (--phase=ap6): Uniformtarnung (Tarnwert), HUMAN_Attack als Kampfauftrag, HUMAN_SetSniper als Leine am Posten.
func _run_ap6(m, rt: LsRuntime, c: Soldier, space: PhysicsDirectSpaceState3D) -> void:
	var w1 := rt.actors.get("WALKER_GUARD_1") as Soldier
	var b1 := w1.get_node("EnemyBrain") as EnemyBrain
	var per := w1.get_node("Perception") as Perception
	var vm = rt.vm_for(w1)
	if vm:
		vm.paused = true
	b1.suspended = false
	b1.script_control = false
	await get_tree().physics_frame
	check(per.orig_formula, "Originalregeln aktiv")

	# 1) Formel [B]: −1 je Beobachter, +0,5 bei Feindkleidung, 0 bei Leiche/eigener Kleidung
	check(is_equal_approx(OrigDisguise.step(100.0, 0, true, false), 100.0), "Tarnwert bleibt bei 100 (Obergrenze)")
	check(is_equal_approx(OrigDisguise.step(50.0, 1, true, false), 49.5), "Ein Beobachter: netto −0,5 je Update")
	check(is_equal_approx(OrigDisguise.step(50.0, 3, true, false), 47.5), "Drei Beobachter: netto −2,5 je Update")
	check(OrigDisguise.step(80.0, 0, false, false) == 0.0, "Eigene Kleidung → 0")
	check(OrigDisguise.step(80.0, 0, true, true) == 0.0, "Leiche tragen → 0")
	check(OrigDisguise.step(0.4, 1, true, false) == 0.0, "Untergrenze 0")

	# 2) Anziehen → 100; Spieler vor der Wache: wahrgenommen, aber kein Ziel, Wert sinkt; bei 0 erkannt
	for sm in m.squad.members:
		if sm != c:
			sm.global_position += Vector3(0, 0, 400)     # andere Kameraden aus dem Blick
	# Nur WALKER_GUARD_1 beobachtet: andere Gegner (Patrouillen, die zufällig in Sicht laufen) blind schalten, sonst
	# zählt die Messung 2+ Beobachter (Abschluss 0.9.8: 2,5 s statt ≈ 6 s gemessen = zweiter Beobachter, kein Formelfehler)
	var _blinded: Array = []
	for node in get_tree().get_nodes_in_group("soldiers"):
		var o := node as Soldier
		if o and o != w1 and o.team != c.team:
			var op: Perception = o.get_node_or_null("Perception")
			if op and op.is_physics_processing():
				op.set_physics_process(false)
				op.disguise_seen.clear()
				op.visible_now.clear()
				_blinded.append(op)
	# 0.10.8 [D]: Tarnung nur mit sichtbarer Feindausrüstung – britische Waffe verrät, deutsche Waffe passt
	c.put_on_uniform(Color(0.36, 0.38, 0.33), "cap")
	check(not OrigDisguise.gear_matches(c), "Feinduniform mit britischer Waffe: Tarnung wirkt nicht",
		str(OrigDisguise.visible_items(c)))
	TestKit.german_kit(c)
	check(OrigDisguise.gear_matches(c), "Feinduniform mit deutscher Waffe (ohne Rucksack der eigenen Seite): Tarnung wirkt",
		str(OrigDisguise.visible_items(c)))
	c.disguise_value = 100.0
	check(c.disguised and c.disguise_value == 100.0, "Anziehen: Tarnwert sofort 100")
	var fwd := w1.aim_direction()
	fwd.y = 0.0
	fwd = fwd.normalized()
	var tp := w1.global_position + fwd * 12.0
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(tp + Vector3.UP * 20, tp + Vector3.DOWN * 40, 1))
	c.global_position = (hit.position as Vector3) + Vector3.UP * 0.3 if not hit.is_empty() else tp
	c.velocity = Vector3.ZERO
	per.awareness.erase(c)
	b1.calm_down()
	await seconds(1.0)
	check(per.disguise_seen.get(c, false) and not per.visible_now.get(c, false) and b1.state != EnemyBrain.State.COMBAT,
		"Getarnt: wahrgenommen, aber nicht als Feind erkannt", "seen=%s vis=%s state=%d wert=%.1f" % [per.disguise_seen.get(c, false), per.visible_now.get(c, false), b1.state, c.disguise_value])
	check(c.disguise_value < 100.0 and c.disguise_value > 70.0, "Tarnwert sinkt unter Beobachtung", "%.1f" % c.disguise_value)
	var t_end := 0.0
	while c.disguise_value > 0.0 and t_end < 15.0:
		await seconds(0.25)
		t_end += 0.25
	check(c.disguise_value <= 0.0 and t_end > 4.0 and t_end < 10.0, "Ein Beobachter: Tarnung nach ≈ 6–7 s aufgebraucht (30 Hz)", "%.2f s" % t_end)
	await seconds(0.6)
	check(per.awareness.get(c, 0.0) >= 1.0, "Bei Tarnwert 0 enttarnt und erkannt")
	for op in _blinded:
		if is_instance_valid(op):
			op.set_physics_process(true)
	c.disguised = false
	c.disguise_value = 0.0

	# 3) HUMAN_SetSniper(true, 5): Leine 5 m um die Postenlage, kein Anmarsch
	b1.calm_down()
	b1.set_sniper(true, 5.0)
	check(b1.leash_radius() == 5.0 and b1.home_pos.distance_to(w1.global_position) < 0.01, "SetSniper: Leine = Argument 2 m um die Postenlage")
	var post := w1.global_position
	var far := w1.global_position + fwd * 35.0
	var hit2 := space.intersect_ray(PhysicsRayQueryParameters3D.create(far + Vector3.UP * 20, far + Vector3.DOWN * 40, 1))
	c.global_position = (hit2.position as Vector3) + Vector3.UP * 0.3 if not hit2.is_empty() else far
	b1.script_attack(c)
	var maxd := 0.0
	for i in 40:
		await seconds(0.25)
		maxd = maxf(maxd, Vector2(w1.global_position.x - post.x, w1.global_position.z - post.z).length())
	check(maxd <= 5.0 + 1.5, "Scharfschütze verlässt den Posten nicht (≤ 5 m)", "max %.1f m" % maxd)
	b1.set_sniper(false, 5.0)
	check(b1.leash_radius() != 5.0, "SetSniper(false): Leine wieder nach KI-Modus")

	# 4) HUMAN_Attack(Ziel, ms): Kampfauftrag mit Rückmeldung nach Ablauf
	b1.calm_down()
	b1.script_attack_order(c, 1.5, false)
	await get_tree().physics_frame
	check(b1.state == EnemyBrain.State.COMBAT and b1.target == c and not b1.attack_done(), "HUMAN_Attack: Kampfauftrag auf das Ziel")
	await seconds(0.5)
	check(b1.orig_fsm != null or b1.orig_fight != null, "HUMAN_Attack: Kampfautomat läuft",
		"fsm=%s fight=%s" % [b1.orig_fsm, b1.orig_fight])
	await seconds(1.5)
	check(b1.attack_done(), "HUMAN_Attack: Rückmeldung nach Ablauf der Dauer")
	b1.script_attack_order(c, 0.6, true)
	check(b1._ill_fire_t > 0.0 and not b1.attack_done(), "HUMAN_IllFire: gezieltes Feuern (blockiert)")
	await seconds(1.0)
	check(b1.attack_done(), "HUMAN_IllFire: Rückmeldung nach Ablauf")
	check(not rt.stubbed.has("HUMAN_ATTACK") and not rt.stubbed.has("HUMAN_SETSNIPER"), "Attack/SetSniper nicht stumm")


## 0.11.7 AP-48e (--phase=aim): KI-Zielfehler 0x5722B0/0x572120 [B] – Formelgrenzen, Schwierigkeit, waagrechter Versatz,
## Granatziel, Einbau in die Schussroutine (Gegner trifft den Spieler mit Original-Fehler, keine Zusatzstreuung).
const _AIM := preload("res://src/ai/orig_ai_aim.gd")


func _run_aim(m, rt: LsRuntime, c: Soldier, space: PhysicsDirectSpaceState3D) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1234
	# Grenzen der Formel: Schießen 100, liegend, steht, lange verfolgt, Gewehr → 0..0,4+0,5 = 0..0,9
	var lo := INF
	var hi := -INF
	for i in 500:
		var s: float = _AIM.deviation(100.0, 2, -1, 5000.0, 0, r)
		lo = minf(lo, s); hi = maxf(hi, s)
	check(lo >= 0.0 and hi <= 0.9 and hi - lo > 0.6, "0x572120 Bestwert (Schießen 100, liegend, ruhig): 0–0,9", "%.3f–%.3f" % [lo, hi])
	lo = INF; hi = -INF
	for i in 500:
		var s: float = _AIM.deviation(40.0, 0, 5, 1000.0, 2, r)
		lo = minf(lo, s); hi = maxf(hi, s)
	# 1,2 + 0,7..1,0 + 0,5..0,8 + 0,4..1,0 + 1,0..1,4 = 3,8..5,4
	check(lo >= 3.8 - 1e-4 and hi <= 5.4 + 1e-4, "0x572120 Schlechtwert (Schießen 40, stehend, Sprint, frisch, Pistole): 3,8–5,4",
		"%.3f–%.3f" % [lo, hi])
	check(is_equal_approx(_AIM.difficulty_k(1), 2.0) and is_equal_approx(_AIM.difficulty_k(2), 1.5) and _AIM.difficulty_k(3) == 1.0
		and _AIM.difficulty_k(4) == 1.0, "Schwierigkeit 1 ×2, 2 ×1,5, sonst ×1 (0x5722B0)")
	# Versatz nur waagrecht, Betrag ≤ s/100
	var ok_h := true
	var max_off := 0.0
	var dir := Vector3(0.3, -0.1, -0.95).normalized()
	for i in 500:
		var d2: Vector3 = _AIM.apply(dir, 2.0, r)
		var off := (d2 - dir)
		var cross := dir.cross(Vector3.UP).normalized()
		var lateral := absf(off.dot(cross))
		max_off = maxf(max_off, atan2(lateral, 1.0))
		if absf(atan2(d2.y, Vector2(d2.x, d2.z).length()) - atan2(dir.y, Vector2(dir.x, dir.z).length())) > 0.002:
			ok_h = false
	check(ok_h and max_off <= atan(2.0 / 100.0) + 0.002 and max_off > atan(1.5 / 100.0),
		"0x5722B0 Versatz waagrecht, bis ±s m auf 100 m", "max %.3f° (Grenze %.3f°)" % [rad_to_deg(max_off), rad_to_deg(atan(0.02))])
	var gmax := 0.0
	for i in 400:
		var g: Vector3 = _AIM.grenade_target(Vector3.ZERO, 70.0, r)
		gmax = maxf(gmax, maxf(absf(g.x), maxf(absf(g.y), absf(g.z))))
	check(gmax <= 3.0 + 1e-4 and gmax > 2.5, "Granatziel ±(10 − Schießen·0,1) m je Achse", "Schießen 70: max %.2f m" % gmax)

	# Einbau: Wache feuert auf den Spieler, Haken aktiv, keine Zusatzstreuung, Fehler im erwarteten Bereich
	var w1 := rt.actors.get("WALKER_GUARD_1") as Soldier
	var b1 := w1.get_node("EnemyBrain") as EnemyBrain
	var vm = rt.vm_for(w1)
	if vm:
		vm.paused = true
	b1.suspended = false
	b1.script_control = false
	check(b1.orig_aim_enabled(), "Original-Zielfehler aktiv (Originalmission offline)")
	# 0x5584B0: Zeitgeber 40 s / N (mind. 10 s), Vorhaltepunkt 10–50 m, kein Wurf im Liegen
	if true:
		while w1.weapons.size() <= WeaponData.Slot.GRENADE:
			w1.weapons.append(null)
		var keep_g: Weapon = w1.weapons[WeaponData.Slot.GRENADE]
		w1.weapons[WeaponData.Slot.GRENADE] = Weapon.new(WeaponDB.get_weapon(&"m24"))
		var keep_a: Dictionary = b1.perception.awareness.duplicate()
		var keep_l: Dictionary = b1.perception.last_known.duplicate()
		b1.perception.awareness = {c: 1.0}
		c.velocity = Vector3.ZERO
		b1.perception.last_known = {c: w1.global_position + Vector3(0, 0, 25)}
		b1._gren_ms = 39000.0
		var g1: Vector3 = b1._orig_grenade_target(0.5)
		var g2: Vector3 = b1._orig_grenade_target(0.6)
		b1.perception.last_known = {c: w1.global_position + Vector3(0, 0, 6)}
		b1._gren_ms = 60000.0
		var g3: Vector3 = b1._orig_grenade_target(0.1)
		check(not g1.is_finite() and g2.is_finite() and not g3.is_finite() and b1._gren_ms == 0.0,
			"0x5584B0 Granate: erst nach 40 s bei 1 Feind, 25 m ja, 6 m nein (Zeitgeber 0)", "%s %s %s" % [g1, g2, g3])
		b1.perception.awareness = keep_a
		b1.perception.last_known = keep_l
		b1._gren_ms = 0.0
		w1.weapons[WeaponData.Slot.GRENADE] = keep_g
	# 0x524A30 / 0x552970: Sektor (Godot −z = Original +z) und Haltungswahl aus den Knotenmasken
	var sec := [OrigCombatFsm.sector_bit(Vector3(0, 0, -1)), OrigCombatFsm.sector_bit(Vector3(1, 0, 0)),
		OrigCombatFsm.sector_bit(Vector3(0, 0, 1)), OrigCombatFsm.sector_bit(Vector3(-1, 0, -1))]
	var S := Soldier.Stance
	check(sec == [0x01, 0x04, 0x10, 0x80]
		and OrigCombatFsm.pick_stance([0, 0, 0], 1, true, S.STAND) == S.PRONE
		and OrigCombatFsm.pick_stance([0, 0, 0], 1, false, S.STAND) == S.CROUCH
		and OrigCombatFsm.pick_stance([1, 0, 1], 1, true, S.CROUCH) == S.STAND
		and OrigCombatFsm.pick_stance([1, 1, 1], 1, true, S.CROUCH) == S.CROUCH
		and OrigCombatFsm.pick_stance([1, 1, 1], 2, false, S.STAND) == S.CROUCH,
		"0x552970 Haltungswahl: Sektoren und Reihenfolge liegen/hocken/stehen", str(sec))
	var net := OrigCombatFsm.walk_net(b1)
	check(net != null and net.base_stance.size() == net.base_pos.size() and net.base_stance[0] is Array,
		"Fußwegenetz liefert Haltungsmasken je Knoten")
	# G-18 (0.13) 0x552200: Waffenarten nach Tabelle 0x5525DC, keine Bedingung „Ziel = Spielerfigur“
	var kinds_ok := true
	for k in [-1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 12]:
		if EnemyBrain.prone_kind_ok(k) != (k in [1, 3, 4, 5, 8, 12]):
			kinds_ok = false
	check(kinds_ok, "G-18: Hinlegen nur mit Waffenart ≠ 0/2/6/7/9 (Arten > 9 erlaubt), ohne Waffe nie")
	var pc0 := c.is_player_controlled
	var tgt0 := b1.target
	b1.target = c
	var found := ""
	for i in 16:
		var pdir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
		var pt := w1.global_position + pdir * 25.0 + Vector3.UP * 0.5
		c.is_player_controlled = false
		if b1.prone_allowed(pt):
			c.is_player_controlled = true
			var as_player := b1.prone_allowed(pt)
			c.is_player_controlled = false
			Game.cli["orig_fight"] = "0"
			var old := b1.prone_allowed(pt)
			Game.cli.erase("orig_fight")
			found = "Richtung %d: Spieler %s, alt %s, Art %d, frei %s" % [i, as_player, old,
				OrigFight.weapon_kind(w1.current_weapon()), b1.outdoors()]
			check(as_player and not old, "G-18: Hinlegen auch gegen Nicht-Spieler (--orig_fight=0: nur Spielerfigur)", found)
			break
	if found == "":
		var up := w1.global_position + Vector3.UP
		var uh := space.intersect_ray(PhysicsRayQueryParameters3D.create(up, up + Vector3.UP * 30.0, 1))
		check(false, "G-18: Richtung mit freiem Hinlegen gefunden", "Art %d, im Freien %s, Dach %s bei +%.1f m" % [
			OrigFight.weapon_kind(w1.current_weapon()), b1.outdoors(),
			(uh.collider as Node).get_path() if not uh.is_empty() else "-", (uh.position.y - up.y) if not uh.is_empty() else 0.0])
	c.is_player_controlled = pc0
	b1.target = tgt0
	var fwd := w1.aim_direction()
	fwd.y = 0.0
	fwd = fwd.normalized()
	# 0.13: Ziel in die erste Richtung (ab Blickrichtung) mit freier Sichtlinie auf 15 m – die zufällige Blickrichtung der
	# Wache lag sonst gelegentlich hinter Gelände/Mauer (Wache sah das Ziel nie, Messung ohne Schuss)
	var tp := w1.global_position + fwd * 15.0
	for i in 16:
		var cand := w1.global_position + fwd.rotated(Vector3.UP, TAU * i / 16.0) * 15.0
		var gh := space.intersect_ray(PhysicsRayQueryParameters3D.create(cand + Vector3.UP * 20, cand + Vector3.DOWN * 40, 1))
		if gh.is_empty():
			continue
		var feet: Vector3 = gh.position
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(w1.eye_position(), feet + Vector3.UP * 1.5, 1)).is_empty():
			tp = feet
			break
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(tp + Vector3.UP * 20, tp + Vector3.DOWN * 40, 1))
	c.global_position = (hit.position as Vector3) + Vector3.UP * 0.3 if not hit.is_empty() else tp
	c.velocity = Vector3.ZERO
	b1.look_at_point(c.global_position + Vector3.UP * 1.2, 1.0, 100.0)
	# Prüft nur den Zielfehler: Wache am Posten halten (Stellungswechsel der Wache 0x548B00 prüft --phase=fight; eine
	# Deckungsstellung kann im Nachbau die Sicht verlieren, Messung lief dann ohne Schuss in die Suche)
	var stat0 := b1.stationary
	b1.stationary = true
	var shots := [0]
	var cb := func(_w): shots[0] += 1
	w1.shot_fired.connect(cb)
	# 0.13: Wache 0x548B00 bezieht erst Deckung (Gewehr läuft ohne Feuer) und hält 3/6 s → Messfenster 30 s statt 10 s
	var trace := {"vis": 0, "best": 0, "fight": 0, "fsm": ""}
	for i in 1800:
		await get_tree().physics_frame
		if b1.perception.visible_now.get(c, false):
			trace["vis"] += 1
		if b1.perception.best_target() != null:
			trace["best"] += 1
		if b1.orig_fight != null:
			trace["fight"] += 1
		if i % 300 == 0:
			trace["fsm"] += " %d:%s/%s/aw%.1f/d%.1f" % [i, b1.state_name(), b1.orig_fsm.state_name() if b1.orig_fsm else "-",
				b1.perception.awareness.get(c, 0.0), w1.global_position.distance_to(c.global_position)]
		if shots[0] >= 3:
			break
	w1.shot_fired.disconnect(cb)
	b1.stationary = stat0
	var fh: Array = b1.orig_fight.history.slice(0, 16) if b1.orig_fight else [trace]
	var shooting: float = _AIM.shooting_of(w1)
	var smax := 2.0 * (1.0 - shooting * 0.01) + 1.0 + 0.8 + 1.0 + 1.4
	smax *= _AIM.difficulty_k(Net.difficulty_level())
	check(shots[0] > 0 and w1.aim_dir_hook.is_valid() and w1.extra_spread == 0.0 and b1.orig_aim_last > 0.0
		and b1.orig_aim_last <= smax, "Wache schießt mit Original-Zielfehler",
		"Schüsse %d, s=%.2f (≤ %.2f), Schießen %.0f, Zustand %s, A %.0f, Gefecht %s" % [shots[0], b1.orig_aim_last, smax,
		shooting, b1.state_name(), b1.alert_ms, str(fh)])


## AP-3 (--phase=fsm): Kampfautomat 0x549AE0, Deckungswahl 0x553EB0/0x5541F0, Wahrnehmung AP-7 (feste Zufallssamen).
func _run_fsm(m, rt: LsRuntime, c: Soldier, space: PhysicsDirectSpaceState3D) -> void:
	var w1 := rt.actors.get("WALKER_GUARD_1") as Soldier
	var b1 := w1.get_node("EnemyBrain") as EnemyBrain
	var per := w1.get_node("Perception") as Perception
	var vm = rt.vm_for(w1)
	if vm:
		vm.paused = true
	b1.suspended = false
	b1.script_control = false
	# 0.13: diese Phase prüft den Automaten 0x549AE0 als Gefecht = Stand 0.12.10 (Gefecht 0x548840 → --phase=fight)
	Game.cli["orig_fight"] = "0"
	await get_tree().physics_frame
	check(b1._orig_rules() and per.orig_formula, "Originalregeln aktiv (Originalmission offline)")

	# 1) Feuerpausen Zustand 5 [B]: aggressiv rand·600+200, sonst rand·2000+500 ms
	var r := RandomNumberGenerator.new()
	r.seed = 4711
	var lo_a := INF
	var hi_a := -INF
	var lo_d := INF
	var hi_d := -INF
	for i in 400:
		var a := OrigCombatFsm.fire_pause_ms(true, r)
		var d := OrigCombatFsm.fire_pause_ms(false, r)
		lo_a = minf(lo_a, a); hi_a = maxf(hi_a, a); lo_d = minf(lo_d, d); hi_d = maxf(hi_d, d)
	check(lo_a >= 200.0 and hi_a <= 800.0 and hi_a - lo_a > 500.0, "Feuerpause aggressiv 200–800 ms", "%.0f–%.0f" % [lo_a, hi_a])
	check(lo_d >= 500.0 and hi_d <= 2500.0 and hi_d - lo_d > 1700.0, "Feuerpause sonst 500–2500 ms", "%.0f–%.0f" % [lo_d, hi_d])

	# Spieler 14 m vor die Wache (wie Teil 4 der Grundphase)
	var fwd := w1.aim_direction()
	fwd.y = 0.0
	fwd = fwd.normalized()
	var tp := w1.global_position + fwd * 14.0
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(tp + Vector3.UP * 20, tp + Vector3.DOWN * 40, 1))
	c.global_position = (hit.position as Vector3) + Vector3.UP * 0.3 if not hit.is_empty() else tp
	c.velocity = Vector3.ZERO
	c.stance_request = Soldier.Stance.STAND
	await seconds(0.5)

	# 2) Flankenpunkt 0x553EB0: 5-m-Raster um das Ziel, nur abgewandte Seite, Navmesh + Sicht
	var ok_f := 0
	var bad_f := ""
	for i in 12:
		var p := OrigCombatFsm.pick_flank_point(b1, c.global_position, w1.global_position, r)
		if not p.is_finite():
			continue
		var dp := p - c.global_position
		var ds := w1.global_position - c.global_position
		dp.y = 0.0; ds.y = 0.0
		if dp.dot(ds) >= 0.0 and dp.length() <= 10.0 + 1.6:
			ok_f += 1
		else:
			bad_f += " %s" % p
	check(ok_f >= 6 and bad_f == "", "AP-48a: Flankenpunkt auf der eigenen Seite des Ziels im 5-m-Raster (0x553EB0)", "%d/12 gültig%s" % [ok_f, bad_f])

	# 3) Nachrückpunkt 0x5541F0: 10–20 m von sich, ±60° zum Ziel
	var far := w1.global_position + fwd * 40.0
	var ok_a := 0
	var bad_a := ""
	for i in 12:
		var p := OrigCombatFsm.pick_advance_point(b1, w1.global_position, far, r)
		if not p.is_finite():
			continue
		var d := p - w1.global_position
		d.y = 0.0
		if d.length() >= 10.0 - 0.01 and d.length() <= 20.0 + 0.01 and d.normalized().dot(fwd) > 0.5:
			ok_a += 1
		else:
			bad_a += " %.1f m/cos %.2f" % [d.length(), d.normalized().dot(fwd)]
	check(ok_a >= 6 and bad_a == "", "Nachrückpunkt 10–20 m, ±60° (0x5541F0)", "%d/12 gültig%s" % [ok_a, bad_a])

	# 4) AP-7 Sichtbarkeitsweite: Waffenhaltung 50/70/100, Gangfaktoren (Verhältnisse, Licht kürzt sich)
	var am0 := c.aiming
	var tool0 := c.tool
	c.aiming = true
	var v_aim := per.orig_visibility_distance(c)
	c.aiming = false
	var v_ready := per.orig_visibility_distance(c)
	c.tool = "binoculars"
	var v_away := per.orig_visibility_distance(c)
	c.tool = tool0
	c.aiming = am0
	if c.seconds_since_shot() >= 8.0 and v_ready > 0.0:
		check(is_equal_approx(v_aim / v_ready, 100.0 / 70.0) and is_equal_approx(v_away / v_ready, 50.0 / 70.0),
			"Grundwert nach Waffenhaltung 50/70/100 m", "weg %.1f bereit %.1f Anschlag %.1f" % [v_away, v_ready, v_aim])
	var mm0 := c.move_mode
	var st0 := c.stance
	c.move_mode = Soldier.MoveMode.RUN
	var g_sprint := Perception.orig_gait_factor(c)
	c.move_mode = Soldier.MoveMode.JOG
	var g_run := Perception.orig_gait_factor(c)
	c.move_mode = Soldier.MoveMode.WALK
	var g_walk := Perception.orig_gait_factor(c)
	c.stance = Soldier.Stance.CROUCH
	var g_crouch := Perception.orig_gait_factor(c)
	c.move_mode = Soldier.MoveMode.SNEAK
	var g_sneak := Perception.orig_gait_factor(c)
	c.move_mode = mm0
	c.stance = st0
	check(g_sprint == 1.8 and g_run == 1.6 and g_walk == 1.6 and g_crouch == 1.3 and g_sneak == 1.05,
		"Gangfaktoren Sprint 1,8 / Laufen 1,6 / geduckt 1,3 / Schleichen 1,05",
		"%.2f %.2f %.2f %.2f %.2f" % [g_sprint, g_run, g_walk, g_crouch, g_sneak])

	# 5) Sofortige Erkennung (keine Rampe): ein Wahrnehmungstakt genügt
	per.awareness.erase(c)
	b1.state = EnemyBrain.State.GUARD
	b1.look_at_point(c.global_position + Vector3.UP * 1.2, 1.0, 100.0)
	var instant := false
	var t0 := Time.get_ticks_msec()
	for i in 30:
		await get_tree().physics_frame
		if per.awareness.get(c, 0.0) >= 1.0:
			instant = true
			break
	var reach := minf(per.sight_range, per.orig_visibility_distance(c))
	check(instant or w1.global_position.distance_to(c.global_position) > reach,
		"Sofortige Erkennung im Kegel und in Reichweite (0x570280)",
		"aw %.2f nach %d ms, Abstand %.1f, Reichweite %.1f" % [per.awareness.get(c, 0.0), Time.get_ticks_msec() - t0,
			w1.global_position.distance_to(c.global_position), reach])

	# 6) Zustandsfolge 0 → 4 → 5 → 6 → 7 → 8 (aggressiv, Ziel = Spieler < 20 m)
	b1.ai_mode = EnemyBrain.Mode.AGGRESSIVE
	b1.target = c
	b1.state = EnemyBrain.State.GUARD
	b1.set_state(EnemyBrain.State.COMBAT)
	var fsm := OrigCombatFsm.new(b1)
	fsm.rng.seed = 20261031
	b1.orig_fsm = fsm
	fsm.start(c)
	var want := [0, 4, 5, 6, 7, 8]
	for i in 160:
		await seconds(0.25)
		if fsm.history.size() >= want.size() or b1.orig_fsm != fsm:
			break
	var head := fsm.history.slice(0, want.size())
	check(head == want, "Zustandsfolge 0→4→5→6→7→8", "Folge %s" % str(fsm.history))
	check(fsm.history.size() > 2 and fsm.history[2] == OrigCombatFsm.S_FIRE, "Feuerzustand nach Anvisieren erreicht")
	check(fsm.last_pause_ms >= 0.0 and fsm.last_pause_ms <= 800.0, "Gezogene Feuerpause aggressiv ≤ 800 ms", "%.0f ms" % fsm.last_pause_ms)
	if fsm.history.size() > 4 and fsm.history[4] == OrigCombatFsm.S_MOVE:
		check(fsm.move_point.is_finite(), "Zustand 7 läuft zu einem Flankenpunkt", str(fsm.move_point))
	# Nach 8 (aggressiv) → 9 Nachrücken
	for i in 80:
		await seconds(0.25)
		if fsm.history.has(OrigCombatFsm.S_ADVANCE) or b1.orig_fsm != fsm:
			break
	check(fsm.history.has(OrigCombatFsm.S_ADVANCE), "Aggressiv: Bewerten → Nachrücken (Zustand 9)", str(fsm.history))
	# Nachrücken endet in 10/11 → 9 (60/80 %) oder 2 → 13 → 12 (zurück zum Posten)
	var tails_ok := true
	for i in range(1, fsm.history.size()):
		var a: int = fsm.history[i - 1]
		var b: int = fsm.history[i]
		if a == OrigCombatFsm.S_ADV_ARRIVED and not (b in [OrigCombatFsm.S_ADVANCE, OrigCombatFsm.S_LOST]):
			tails_ok = false
		if a == OrigCombatFsm.S_CLOSE and not (b in [OrigCombatFsm.S_ADVANCE, OrigCombatFsm.S_LOST]):
			tails_ok = false
		# 0.12.1: aus 2/13 auch Neustart 0 bei Sichtkontakt (Kopfzweig 0x549AE0)
		if a == OrigCombatFsm.S_LOST and not (b in [OrigCombatFsm.S_HOME, OrigCombatFsm.S_OPEN]):
			tails_ok = false
		if a == OrigCombatFsm.S_HOME and not (b in [OrigCombatFsm.S_REST, OrigCombatFsm.S_OPEN]):
			tails_ok = false
	check(tails_ok, "Übergänge 10/11 → 9 oder 2, 2 → 13 → 12", str(fsm.history))
	# Statistik der Fortsetzung (60 %/80 %) mit festem Samen über die Zufallsquelle des Automaten
	var rs := RandomNumberGenerator.new()
	rs.seed = 99
	var n60 := 0
	for i in 2000:
		if rs.randf() < OrigCombatFsm.CONT_ADVANCE:
			n60 += 1
	check(absf(n60 / 2000.0 - 0.6) < 0.04 and OrigCombatFsm.CONT_CLOSE == 0.8, "Fortsetzung Nachrücken 60 %/80 %",
		"%.3f" % (n60 / 2000.0))
	# AP-48b: Feuern nicht nur in Zustand 5, sondern auch beim Anvisieren/Laufen (0x58C330 in 3/4/5/7)
	check(fsm.shots_allowed > 0, "AP-48b: Gegner feuert im Automaten", "Feuerbilder je Zustand %s" % str(fsm.fire_states))
	var moving_fire := 0
	for st in [OrigCombatFsm.S_APPROACH, OrigCombatFsm.S_AIM, OrigCombatFsm.S_MOVE, OrigCombatFsm.S_EVAL]:
		moving_fire += int(fsm.fire_states.get(st, 0))
	check(moving_fire > 0, "AP-48b: Feuer außerhalb von Zustand 5 (Anvisieren/Laufen/Bewerten)", str(fsm.fire_states))
	# AP-48c: Gaußgang Zustand 7 (0x549AE0) – Sprint wird nahe am Ziel zu hockend laufen, sehr nah zu geduckt schleichen
	var rg := RandomNumberGenerator.new()
	rg.seed = 5
	var g_far := OrigCombatFsm.gait_step(Soldier.Stance.STAND, Soldier.MoveMode.RUN, 400.0, rg)
	var g_mid := OrigCombatFsm.gait_step(Soldier.Stance.STAND, Soldier.MoveMode.RUN, 60.0, rg)
	var g_near := OrigCombatFsm.gait_step(Soldier.Stance.CROUCH, Soldier.MoveMode.RUN, 16.0, rg)
	check(g_far == Vector2i(Soldier.Stance.STAND, Soldier.MoveMode.RUN) and g_mid == Vector2i(Soldier.Stance.CROUCH, Soldier.MoveMode.RUN)
		and g_near == Vector2i(Soldier.Stance.CROUCH, Soldier.MoveMode.SNEAK), "AP-48c: Gaußgang Sprint → hockend → schleichen",
		"%s %s %s" % [g_far, g_mid, g_near])
	check(OrigCombatFsm.LOST_MS == Vector2(15000, 25000) and OrigCombatFsm.EVAL_MS == Vector2(1500, 3500)
		and OrigCombatFsm.REST_MS == Vector2(2000, 5000), "AP-48c: Zeitgeber aus 0x549AE0 (2: 15–25 s, 8: 1,5–3,5 s, 12: 2–5 s)")
	var b_rt := b1.reaction_time
	check(not b1.skip_reaction, "AP-48b: Reaktionssperre nur während des Automatenschusses ausgesetzt", "rt %.2f" % b_rt)
	check(OrigCombatFsm.APPROACH_MIN == 20.0 and OrigCombatFsm.CLOSE_DIST == 6.0 and OrigCombatFsm.REPORT_DIST == 30.0,
		"Schwellen 20 m / 6 m / 30 m")

	# 6b) 0.12.1 KI-Stillstand: Zustand 2/13/12 mit sichtbarem Feind → Neustart Zustand 0 (vorher 15–25 s geduckt stehen)
	var per2 := b1.perception
	for mode in ["1", "0"]:
		Game.cli["b0121"] = mode
		for st in [OrigCombatFsm.S_LOST, OrigCombatFsm.S_HOME, OrigCombatFsm.S_REST]:
			var lf := OrigCombatFsm.new(b1)
			lf.rng.seed = 3
			lf.target = c
			lf._enter(st, 20000.0)
			if st == OrigCombatFsm.S_HOME:
				b1.move_to(b1.home_pos + Vector3(8, 0, 0), Soldier.MoveMode.RUN)
			per2.visible_now[c] = true
			per2.awareness[c] = 1.0
			lf.tick(0.016)
			var restarted := lf.history.has(OrigCombatFsm.S_OPEN)
			if mode == "1":
				check(restarted and lf.reacquires == 1, "0.12.1: Zustand %d + Sicht → Neustart 0" % st, str(lf.history))
			else:
				check(not restarted, "0.12.1: --b0121=0 bleibt in Zustand %d" % st, str(lf.history))
		# ohne Sicht: Zustand 2 wartet weiter (Zeitgeber [B])
		if mode == "1":
			var wf := OrigCombatFsm.new(b1)
			wf.target = c
			wf._enter(OrigCombatFsm.S_LOST, 20000.0)
			per2.visible_now[c] = false
			wf.tick(0.016)
			check(wf.state == OrigCombatFsm.S_LOST and wf.reacquires == 0, "0.12.1: Zustand 2 ohne Sicht wartet (15–25 s)", str(wf.history))
	Game.cli.erase("b0121")
	b1.stop_moving()

	# 7) Defensiv: Zustand 8 ohne sichtbares Ziel → 2 → Heimweg; MP-/Übungs-KI unberührt (Regel nur mit LsRuntime offline)
	var d1 := OrigCombatFsm.new(b1)
	d1.rng.seed = 7
	b1.ai_mode = EnemyBrain.Mode.DEFENSIVE
	check(not d1.aggressive(), "Defensiv: Automat nicht aggressiv")
	b1.runtime = null
	check(not b1._orig_rules(), "Ohne LsRuntime (Übungseinsatz/MP): eigene Kampflogik")
	b1.runtime = rt
	# AP-48f: Stellungsposten über den Automaten, ohne Ortswechsel
	b1.ai_mode = EnemyBrain.Mode.AGGRESSIVE
	b1.stationary = true
	var p0 := w1.global_position
	var sf := OrigCombatFsm.new(b1)
	sf.rng.seed = 11
	b1.orig_fsm = sf
	b1.target = c
	b1.set_state(EnemyBrain.State.COMBAT)
	sf.start(c)
	for i in 24:
		await seconds(0.25)
	var moved := w1.global_position.distance_to(p0)
	check(sf.hold_post() and not sf.history.has(OrigCombatFsm.S_MOVE) and not sf.history.has(OrigCombatFsm.S_APPROACH)
		and moved < 0.6, "AP-48f: Stellungsposten bleibt am Platz (Automat ohne 3/7)", "Folge %s, %.2f m" % [str(sf.history.slice(0, 12)), moved])
	check(sf.history.has(OrigCombatFsm.S_FIRE), "AP-48f: Stellungsposten erreicht Feuerzustand", str(sf.history.slice(0, 12)))
	b1.stationary = false
	b1.orig_fsm = null
	# AP-48d: Fußwegenetz als Quelle der Flankenpunkte (falls in a1 geladen)
	var net := OrigCombatFsm.walk_net(b1)
	if net:
		var fp := OrigCombatFsm.pick_flank_point(b1, c.global_position, w1.global_position, r)
		var on_node := false
		for q in net.base_pos:
			if fp.is_finite() and (q as Vector3).distance_to(fp) < 0.01:
				on_node = true
				break
		check(not fp.is_finite() or on_node or net.nearest_node(c.global_position, OrigCombatFsm.FLANK_GRID) < 0,
			"AP-48d: Flankenpunkt = Knoten des Fußwegenetzes", str(fp))
	print("FSM-Folge: %s, Aktion7 %d" % [str(fsm.history), fsm.action7_count])
	Game.cli.erase("orig_fight")
