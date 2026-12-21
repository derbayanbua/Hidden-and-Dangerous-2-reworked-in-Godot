class_name OrigFight
extends RefCounted
## Gefecht der Mensch-KI nach hd2.exe 0x548840 (Aufgabenverteiler) [B]: Feind in Sicht → aggressiv Aufgabe 3 „Angriff“
## (0x54AC40), sonst Aufgabe 1 „Wache“ (0x548B00); ohne Feind in Sicht übernimmt die Suche (OrigCombatFsm, 0x549AE0).
## Nur Originalmissionen offline (EnemyBrain.orig_fight_on, `--orig_fight=0` = Stand 0.12.10).
## Belege: docs/GAP_SPEC_gefecht_0.13.md §2–5 und „Gegenprüfung“. Stufen [B]/[P]/[E] wie dort.
## Wie OrigCombatFsm setzt der Ablauf nur Absichten über das EnemyBrain (move_to, stance_request, engage …).
## Status/Abweichungen: docs/status/dh2_t2_gefecht.md. Bewusste Abweichungen vom Original (0.13):
##  [E] Stoß/Pause (0x558110) als Zeitfenster hier in `_attack`, nicht in AIBrain._handle_bursts; Einzelfeuer-Takt bleibt dort.
##  [E] Granate: nur Bedingung A ≠ 0 (EnemyBrain._combat); Startwert rand·8000 und „Granatzeit läuft immer“ fehlen.
##  [E] Postenpunkte/-deckung = Knoten im Postenradius um home_pos (EnemyBrain.leash_nodes), nicht um den Heimatknoten ≤ 5 m.
##  [P] Zielwahl (G-10 offen): nächster sichtbarer Feind (Perception.best_target).
##  [E] Fahrzeug-Zweig (Werfer, Werferpunkt 15–40 m, Verstecken) und Stand-MG besetzen fehlen (eigenes Paket).
##  [E] Kein Spielstand: wie OrigCombatFsm wird ein laufendes Gefecht nach dem Laden zur Suche.
##  [E] Ergänzungen gegen Nachbau-Fehlbilder: Entscheidungszustände im selben Takt, Drehen zum Ziel bei Ankunft,
##      Sichtverlust erst nach 0,5 s, Deckungsknoten nur mit Sichtlinie im Stehen.
##  [E] Punktwahl ohne Knoten > 0,8 m über/unter der Wache und ohne Knoten, die das Navmesh nicht erreicht (`node_reachable`;
##      a1 walker_guard_2 stand sonst auf Podest-Knoten 2911 ohne Sicht, für den Spieler unerreichbar).

const TASK_GUARD := 1
const TASK_ATTACK := 3
## Zustände Wache (Nummern = 0x548B00) [B]
const W_PICK := 1          ## Ziel wählen
const W_COVER := 3         ## Deckung wählen (0x5579E0) + Laufart (0x553D10)
const W_RUN_FIRE := 5      ## Lauf, feuernd
const W_RUN := 6           ## Lauf, ohne Feuer
const W_HOLD := 7          ## Halten: Zeit 3000/6000 ms, Haltung
const W_FIRE := 8          ## Feuern
## Zustände Angriff (Nummern = 0x54AC40) [B]
const A_PICK := 0
const A_MOVE := 1          ## Bewegen: Bleiben oder Kampfpunkt
const A_TO_BAND := 2       ## zum Band, geduckt gehend, feuernd
const A_TO_COVER := 3      ## zur Deckung, rennend, ohne Feuer
const A_FIRE := 4
const A_APPROACH := 6      ## Anmarsch geradewegs zum Ziel
const LOOK := 20           ## „Schauen“ ohne Ziel, T = 200 ms [B Zeit, E Nummer]
const NAMES := {1: "W-Ziel", 3: "W-Deckung", 5: "W-Lauf feuernd", 6: "W-Lauf", 7: "W-Halten", 8: "W-Feuern",
	0: "A-Ziel", 2: "A-zum Band", 4: "A-Feuern", 20: "Schauen"}

## Zeiten/Abstände [B]
const LOOK_MS := 200.0
const HOLD_NEAR_MS := 3000.0          ## nächster Feind < 10 m
const HOLD_FAR_MS := 6000.0
const HOLD_NEAR_DIST := 10.0
const FIRE_MS := 3000.0
const STAY_SIGHT_MS := 2000.0         ## Angriff: Bleiben, solange Feind < 2 s in Sicht
const STAY_COVER_MS := 7000.0         ## Angriff: Bleiben in liegend deckender Stellung bis D > 7000
const COVER_MIN_TARGET := 6.0         ## Deckung ≥ 6 m vom Ziel (Knotenradius 0 [E])
const RETREAT_REACH := 20.0
const RETREAT_NO_WALK := 12.0
const BAND_REACH := 15.0
const BAND_COVER_REACH := 10.0
const APPROACH_NEAR := 10.0           ## Anmarsch endet unter Mindestabstand + 10 m
const MOVE_ABORT_S := 12.0            ## Lauf ohne Ankunft abbrechen [E, wie OrigCombatFsm]
const MAX_RISE := 0.8                 ## Punktwahl: Höhenunterschied zur Wache höchstens [E]
const REACH_TOL := 1.0                ## Punktwahl: Navmesh-Punkt höchstens so weit vom Knoten [E]
## Alarmzeit (0x547DA0) [B]
const LOOK_COS := 0.98481
const ALERT_AGGR_MS := 10000.0

## Waffenart (WeaponDB.orig_weapon_kind) [B]: 0 Nahkampf, 2 Pistole, 3 MP, 4 Gewehr, 5 lMG, 6 Werfer, 7 Art 7, 9 Wurf,
## 12 Sturmgewehr/BAR; −1 = ohne Waffe. Entfernungsband des Kampfpunkts min–max m.
const BAND := {-1: Vector2(20, 60), 2: Vector2(5, 20), 3: Vector2(6, 30), 4: Vector2(10, 60), 5: Vector2(15, 70),
	6: Vector2(8, 35), 7: Vector2(5, 15), 9: Vector2(12, 45), 12: Vector2(10, 70)}
const BAND_OTHER := Vector2(0, 2)
const MIN_DIST := {6: 4.0, 7: 3.0, 9: 12.0, 12: 5.0, -1: 20.0}
## Reichweite; Arten 1/8 nicht in der Tabelle → 250 bzw. 300 m [E]
const RANGE := {0: 2.0, 2: 30.0, 3: 70.0, 4: 250.0, 5: 300.0, 12: 300.0, 6: 50.0, 7: 25.0, 9: 45.0, 8: 300.0}
const RANGE_OTHER := 250.0
const WALK_FIRE := [0, 2, 3, 7, 9]
## Feuerstoß/Pause in ms [B]: [nah ms, nah m, fern ms, fern m], linear über das Abstandsquadrat, Streuung ±10 %
const BURST := {2: [110, 5, 50, 25], 3: [380, 5, 95, 50], 4: [280, 5, 93, 50], 5: [480, 10, 380, 100], 12: [480, 10, 380, 100]}
const PAUSE := {2: [480, 5, 1000, 20], 3: [580, 5, 1480, 50], 4: [480, 10, 1780, 100], 5: [1400, 10, 2520, 100],
	12: [1400, 10, 2520, 100]}

var brain: EnemyBrain
var rng := RandomNumberGenerator.new()
var task := TASK_GUARD
var state := W_PICK
var timer_ms := 0.0        ## T
var counter_ms := 0.0      ## Z
var fire_wait_ms := 0.0    ## F
var sight_ms := 0.0        ## S
var cover_ms := 0.0        ## D (Angriff)
var target: Soldier
var target_pos := Vector3.INF
var move_point := Vector3.INF
var finished := false
var face_move := true
var history: Array[int] = []
var last_hold_ms := 0.0          ## Test
var last_hold_dist := INF        ## Test
var fire_frames := 0             ## Bilder mit gedrücktem Abzug (Test)
var bursts := 0                  ## abgeschlossene Feuerstöße (Test)
var last_point_kind := ""        ## "retreat" | "approach" | "band" | "" (Test)
var _burst_ms := 0.0
var _approach_ms := 0.0
var _state_s := 0.0
var _stance := Soldier.Stance.STAND


func _init(b: EnemyBrain = null) -> void:
	brain = b
	rng.randomize()


## Aufgabe nach 0x548840 [B]: aggressiv → Angriff, sonst Wache.
func start() -> void:
	finished = false
	history.clear()
	task = TASK_ATTACK if brain.ai_mode == EnemyBrain.Mode.AGGRESSIVE and not brain.zombie_mode else TASK_GUARD
	_enter(A_PICK if task == TASK_ATTACK else W_PICK)


func state_name() -> String:
	return NAMES.get(state, str(state))


func _enter(s: int, t_ms := -1.0) -> void:
	state = s
	if t_ms >= 0.0:
		timer_ms = t_ms
	_state_s = 0.0
	if history.size() < 400:
		history.append(s)
	if Game.cli.has("debug_fsm") and brain and brain.soldier:
		print("FIGHT %s -> %d %s (%.0f ms)" % [brain.soldier.name, s, state_name(), timer_ms])


# --- Hilfen ------------------------------------------------------------------------------

func _ok(t: Soldier) -> bool:
	return is_instance_valid(t) and t.alive and t.team != brain.soldier.team and t.team != Soldier.TEAM_NEUTRAL


func _in_sight(t: Soldier) -> bool:
	return _ok(t) and brain.perception.visible_now.get(t, false) and brain.perception.awareness.get(t, 0.0) >= 1.0


func _enemies_in_sight() -> Array:
	var out: Array = []
	for t in brain.perception.visible_now:
		if _in_sight(t):
			out.append(t)
	return out


func _nearest_enemy_dist() -> float:
	var best := INF
	for t: Soldier in _enemies_in_sight():
		best = minf(best, brain.distance_to(t.global_position))
	return best


static func weapon_kind(w: Weapon) -> int:
	if w == null:
		return -1
	var item := WeaponDB.orig_item_of(w.data.id)
	var k := WeaponDB.orig_weapon_kind(item) if item >= 0 else -1
	if k >= 0:
		return k
	# ohne Originalgegenstand nach Platz/Feuerart [E]
	match w.data.slot:
		WeaponData.Slot.MELEE: return 0
		WeaponData.Slot.SIDEARM: return 2
		WeaponData.Slot.LAUNCHER: return 6
		WeaponData.Slot.GRENADE: return 9
	return 3 if w.data.action == WeaponData.Action.AUTO else 4


func _kind() -> int:
	return weapon_kind(brain.soldier.current_weapon())


static func band_of(kind: int) -> Vector2:
	return BAND.get(kind, BAND_OTHER)


static func min_dist_of(kind: int) -> float:
	return float(MIN_DIST.get(kind, 0.0))


static func range_of(kind: int) -> float:
	return float(RANGE.get(kind, RANGE_OTHER))


static func walk_fire(kind: int) -> bool:
	return kind in WALK_FIRE


## Kampfpunkt-Art nach Entfernungsband [B]: "retreat" (näher als min), "approach" (weiter als max), sonst "band".
static func point_kind(d: float, kind: int) -> String:
	var b := band_of(kind)
	if d < b.x:
		return "retreat"
	if d > b.y:
		return "approach"
	return "band"


static func _lerp_d2(row: Array, d: float) -> float:
	var n2 := float(row[1]) * float(row[1])
	var f2 := float(row[3]) * float(row[3])
	var t := clampf((d * d - n2) / maxf(f2 - n2, 0.001), 0.0, 1.0)
	return lerpf(float(row[0]), float(row[2]), t)


## Stoßdauer ms [B]
static func burst_ms(kind: int, d: float, r: RandomNumberGenerator) -> float:
	if BURST.has(kind):
		return _lerp_d2(BURST[kind], d) * r.randf_range(0.9, 1.1)
	return r.randf() * 300.0 + 100.0


## Pause nach dem Stoß ms [B]
static func pause_ms(kind: int, d: float, r: RandomNumberGenerator) -> float:
	if PAUSE.has(kind):
		return _lerp_d2(PAUSE[kind], d) * r.randf_range(0.9, 1.1)
	return r.randf() * 400.0 + 300.0


## Gehirnpause F nach jedem Stoß (0x558110) [B]
static func brain_pause_ms(d: float, moving: bool, r: RandomNumberGenerator) -> float:
	if d < r.randf() * 4.0 + 6.0:
		return 0.0
	if d < r.randf() * 5.0 + 15.0:
		return r.randf() * 500.0 + 300.0
	if moving:
		return r.randf() * 1100.0 + 700.0
	return r.randf_range(d * 20.0, d * 60.0)


## Laderegel der Alarmzeit (0x547DA0) [B]: nur defensiv/Zombie, Feinde in Sicht und A < 1000; nächster Feind ≤ Alarmweite
## oder ein Feind in Sicht blickt auf mich → A = rand·5000 + 7000 (Zombie rand·4000 + 5000). Rückgabe: neues A.
static func alert_load(a_ms: float, zombie: bool, in_sight: bool, nearest: float, alert_range: float, looked_at: bool,
		r: RandomNumberGenerator) -> float:
	if not in_sight or a_ms >= 1000.0 or not (nearest <= alert_range or looked_at):
		return a_ms
	return r.randf() * 4000.0 + 5000.0 if zombie else r.randf() * 5000.0 + 7000.0


func _looked_at() -> bool:
	var me := brain.soldier.eye_position()
	for t: Soldier in _enemies_in_sight():
		var to_me := me - t.eye_position()
		if to_me.length() > 0.01 and t.aim_direction().dot(to_me.normalized()) > LOOK_COS:
			return true
	return false


func aggressive() -> bool:
	return task == TASK_ATTACK


# --- Takt --------------------------------------------------------------------------------

## Ein Physikschritt. false = Gefecht beendet (kein Feind mehr in Sicht nach „Schauen“) → Suche.
func tick(delta: float) -> bool:
	if finished or brain == null:
		return false
	var ms := delta * 1000.0
	var seen := _enemies_in_sight()
	timer_ms = maxf(timer_ms - ms, 0.0)
	counter_ms += ms
	fire_wait_ms = maxf(fire_wait_ms - ms, 0.0)
	sight_ms = sight_ms + ms if not seen.is_empty() else 0.0
	if not brain.has_move_target():
		cover_ms += ms
	_state_s += delta
	# Alarmzeit A (0x547E70/0x547DA0) [B]
	if aggressive():
		brain.alert_ms = ALERT_AGGR_MS
	else:
		brain.alert_ms = maxf(brain.alert_ms - ms, 0.0)
		brain.alert_ms = alert_load(brain.alert_ms, brain.zombie_mode, not seen.is_empty(), _nearest_enemy_dist(),
			brain.alert_range(), _looked_at(), rng)
	if _ok(target) and _in_sight(target):
		target_pos = target.global_position
		brain.perception.last_known[target] = target_pos
	brain.soldier.stance_request = _stance
	# Entscheidungszustände (Ziel wählen, Bewegen, Deckung, Halten) laufen im selben Takt weiter, damit Feuern → Ziel wählen
	# → Feuern ohne Lücke bleibt [E: im Original je Zustand ein Takt].
	for i in 5:
		var s0 := state
		_dispatch(delta)
		if finished or state == s0 or not (state in [A_PICK, A_MOVE, W_PICK, W_COVER, W_HOLD]):
			break
	brain.soldier.stance_request = _stance
	return not finished


func _dispatch(delta: float) -> void:
	if state == LOOK:
		_st_look(delta)
	elif aggressive():
		match state:
			A_PICK: _st_pick()
			A_MOVE: _a_move()
			A_TO_BAND, A_TO_COVER: _a_run(delta)
			A_FIRE: _st_fire(delta)
			A_APPROACH: _a_approach(delta)
	else:
		match state:
			W_PICK: _st_pick()
			W_COVER: _w_cover()
			W_RUN_FIRE, W_RUN: _w_run(delta)
			W_HOLD: _w_hold()
			W_FIRE: _st_fire(delta)


func _st_pick() -> void:
	# Zielwahl G-10 offen [P] → bis dahin nächster sichtbarer Feind (EnemyBrain.perception.best_target)
	var t := brain.perception.best_target()
	if t == null or not _in_sight(t):
		_cease()
		_enter(LOOK, LOOK_MS)
		return
	target = t
	brain.target = t
	target_pos = t.global_position
	# Stand-MG am Posten besetzen [P] – eigenes Paket, nicht in 0.13
	_enter(A_MOVE if aggressive() else W_COVER)


func _st_look(delta: float) -> void:
	brain.stop_moving()
	_cease()
	if target_pos.is_finite():
		brain.look_at_point(target_pos + Vector3.UP * 1.3, delta, 6.0)    # „Schauen“ zur letzten Zielposition [E]
	if timer_ms > 0.0:
		return
	if brain.perception.best_target() != null:
		_enter(A_PICK if aggressive() else W_PICK)
	else:
		finished = true


## Abbruchregel [B]: Ziel tot, nicht mehr in Sicht oder T == 0 → Feuer aus, Ziel wählen.
func _st_fire(delta: float) -> void:
	brain.stop_moving()
	face_move = false
	_attack(delta)
	# Sichtverlust erst nach 0,5 s im Zustand werten: nach Lauf/Drehung meldet die Wahrnehmung das Ziel einen Takt später [E]
	var lost := not _ok(target) or (not _in_sight(target) and _state_s > 0.5)
	if lost or timer_ms <= 0.0:
		if lost:
			_cease()      # T == 0 bei sichtbarem Ziel: laufender Stoß bleibt (neue Stellung, gleiches Ziel) [E]
		_enter(A_PICK if aggressive() else W_PICK)


# --- Wache 0x548B00 ----------------------------------------------------------------------

func _w_cover() -> void:
	var net := OrigCombatFsm.walk_net(brain)
	var post: Array = []
	if net:
		for k in brain.leash_nodes(net):      # [E] Postenpunkte um home_pos statt um den Heimatknoten
			if _is_cover(net, k):
				post.append(k)
	if post.is_empty():
		# Postendeckung leer → sofort Feuern, ohne Zeit zu setzen [B]
		_enter(W_FIRE)
		return
	var me_d := brain.distance_to(target_pos)
	var cand: Array = []
	for k in post:
		var p: Vector3 = net.base_pos[k]
		if _cover_filter(net, k, true, me_d) and p.distance_to(target_pos) >= COVER_MIN_TARGET and node_reachable(p):
			cand.append(p)
	if cand.is_empty():
		_w_enter_hold()
		return
	move_point = cand[rng.randi() % cand.size()]
	_run_to(move_point)


## Laufart 0x553D10 [B]: Feind < Mindestabstand → stehend, bereit, feuernd; > Reichweite → stehend, Waffe gesenkt, gehen;
## in Reichweite und im Gehen feuerbar → geduckt gehen, feuernd; sonst rennen (im Gebäude gehen) ohne Feuer.
func _run_to(p: Vector3) -> void:
	var kind := _kind()
	var near := _nearest_enemy_dist()
	if near < min_dist_of(kind):
		_go(p, Soldier.Stance.STAND, Soldier.MoveMode.JOG)    # Gang 0x2008 [P Zuordnung]
		_enter(W_RUN_FIRE)
	elif near > range_of(kind):
		_cease()
		_go(p, Soldier.Stance.STAND, Soldier.MoveMode.WALK)   # 0x4008 = gehen [B]
		_enter(W_RUN)
	elif walk_fire(kind):
		_go(p, Soldier.Stance.CROUCH, Soldier.MoveMode.WALK)
		_enter(W_RUN_FIRE)
	else:
		_go(p, Soldier.Stance.STAND, Soldier.MoveMode.RUN if brain.outdoors() else Soldier.MoveMode.WALK)
		_enter(W_RUN)


func _w_run(delta: float) -> void:
	if state == W_RUN_FIRE and _in_sight(target):
		face_move = false
		_attack(delta)
	else:
		face_move = true
		_cease()
	if _arrived():
		brain.stop_moving()
		_face_target()
		_w_enter_hold()


func _w_enter_hold() -> void:
	last_hold_dist = _nearest_enemy_dist()
	last_hold_ms = HOLD_NEAR_MS if last_hold_dist < HOLD_NEAR_DIST else HOLD_FAR_MS
	_enter(W_HOLD, last_hold_ms)
	_pick_stance()


func _w_hold() -> void:
	brain.stop_moving()
	_enter(W_FIRE)


# --- Angriff 0x54AC40 --------------------------------------------------------------------

func _a_move() -> void:
	if not _ok(target):
		_enter(A_PICK)
		return
	var net := OrigCombatFsm.walk_net(brain)
	var own := net.nearest_node(brain.soldier.global_position, 2.0) if net else -1
	var covers_prone := own >= 0 and net.base_stance[own] is Array \
		and int(net.base_stance[own][2]) & OrigCombatFsm.sector_bit(target_pos - (net.base_pos[own] as Vector3)) != 0
	if sight_ms < STAY_SIGHT_MS or (covers_prone and cover_ms <= STAY_COVER_MS):
		if covers_prone and cover_ms > STAY_COVER_MS:
			cover_ms = 0.0
		_pick_stance()
		_enter(A_FIRE)        # ohne neue Zeit [B]
		return
	if covers_prone:
		cover_ms = 0.0
	var kind := _kind()
	var d := brain.distance_to(target_pos)
	last_point_kind = point_kind(d, kind)
	var p := Vector3.INF
	if net:
		match last_point_kind:
			"retreat": p = _retreat_point(net, d, kind)
			"approach": p = _approach_point(net, d)
			_: p = _band_point(net, BAND_REACH, false)
	if p.is_finite():
		move_point = p
		if d <= range_of(kind) and walk_fire(kind):
			_go(p, Soldier.Stance.CROUCH, Soldier.MoveMode.WALK)
			_enter(A_TO_BAND)
		else:
			_cease()
			_go(p, Soldier.Stance.STAND, Soldier.MoveMode.RUN if brain.outdoors() else Soldier.MoveMode.WALK)
			_enter(A_TO_COVER)
	elif last_point_kind == "approach" and not brain.stationary:
		_cease()
		move_point = target_pos
		_go(target_pos, Soldier.Stance.STAND, Soldier.MoveMode.RUN)
		counter_ms = 0.0
		_approach_ms = rng.randf() * 3000.0 + 4000.0
		_enter(A_APPROACH, 1000.0)
	else:
		_pick_stance()
		_enter(A_FIRE, FIRE_MS)


func _a_run(delta: float) -> void:
	if state == A_TO_BAND and _in_sight(target):
		face_move = false
		_attack(delta)
	else:
		face_move = true
		_cease()
	if _arrived():
		brain.stop_moving()
		_face_target()
		_pick_stance()
		_enter(A_FIRE, FIRE_MS)


func _a_approach(_delta: float) -> void:
	face_move = true
	if not _ok(target):
		brain.stop_moving()
		_enter(A_PICK)
		return
	brain.move_to(target_pos, Soldier.MoveMode.RUN)
	if timer_ms > 0.0:
		return
	var kind := _kind()
	var d := brain.distance_to(target_pos)
	if d < min_dist_of(kind) + APPROACH_NEAR:
		brain.stop_moving()
		_pick_stance()
		_enter(A_FIRE, FIRE_MS)
		return
	if d > band_of(kind).y:
		timer_ms = 2000.0
		return
	var net := OrigCombatFsm.walk_net(brain)
	var p := _band_point(net, BAND_COVER_REACH, true) if net else Vector3.INF
	if p.is_finite():
		move_point = p
		_cease()
		_go(p, Soldier.Stance.STAND, Soldier.MoveMode.RUN)
		_enter(A_TO_COVER)
	elif counter_ms >= _approach_ms:
		brain.stop_moving()
		_pick_stance()
		_enter(A_FIRE, 1000.0)
	else:
		timer_ms = 1000.0


# --- Punktwahl (PickCoverPoint 0x520A30) [B] ---------------------------------------------

## Deckungsknoten = mindestens eine Maske ≠ 0
static func _is_cover(net: LsCheckpoints, k: int) -> bool:
	var m = net.base_stance[k] if k < net.base_stance.size() else null
	return m is Array and (int(m[0]) != 0 or int(m[1]) != 0 or int(m[2]) != 0)


## Masken [hocken, stehen, liegen] im Sektor zum Ziel. must_crouch: muss hockend decken (sonst liegend);
## immer: darf stehend nicht decken; nicht weiter vom Ziel als ich (max_target_d).
func _cover_filter(net: LsCheckpoints, k: int, must_crouch: bool, max_target_d: float) -> bool:
	if not _is_cover(net, k):
		return false
	var p: Vector3 = net.base_pos[k]
	var m: Array = net.base_stance[k]
	var bit := OrigCombatFsm.sector_bit(target_pos - p)
	var must := int(m[0]) if must_crouch else int(m[2])
	if must & bit == 0 or int(m[1]) & bit != 0:
		return false
	if p.distance_to(target_pos) > max_target_d + 0.01:
		return false
	# [E] Nachbau-Kollision weicht von den Originalmasken ab: Knoten ohne Sichtlinie im Stehen fallen weg (sonst verliert
	# die Figur dort das Ziel und geht in die Suche)
	return OrigCombatFsm._sees(brain, p, target_pos)


## [E] Knoten taugt nur, wenn höchstens MAX_RISE über/unter mir und das Navmesh ihn erreicht (teuer: zuletzt prüfen).
func node_reachable(p: Vector3) -> bool:
	if absf(p.y - brain.soldier.global_position.y) > MAX_RISE:
		return false
	var q := brain.reachable_point(p)
	return q.is_finite() and q.distance_to(p) <= REACH_TOL


## „Erreichbar ≤ x m“ = Flutfüllung über die Kantenlängen des Fußwegenetzes ab dem nächsten Knoten (≤ 5 m) [B].
func reach_nodes(net: LsCheckpoints, limit: float) -> Dictionary:
	var start := net.nearest_node(brain.soldier.global_position, EnemyBrain.WALK_SNAP)
	if start < 0:
		return {}
	var dist := {start: 0.0}
	var open: Array = [start]
	while not open.is_empty():
		var bi := 0
		for i in open.size():
			if float(dist[open[i]]) < float(dist[open[bi]]):
				bi = i
		var k: int = open[bi]
		open.remove_at(bi)
		for j in net.base_adj[k]:
			if j < 0 or j >= net.base_pos.size():
				continue
			var nd := float(dist[k]) + (net.base_pos[k] as Vector3).distance_to(net.base_pos[j])
			if nd <= limit and nd < float(dist.get(j, INF)):
				dist[j] = nd
				open.append(j)
	return dist


## Kampfpunkt im Band (bzw. Deckung im Band beim Anmarsch): muss liegend decken, darf stehend nicht; der mir nächste.
## Wache: Postenpunkte statt Erreichbarkeit. not_beyond_target: nicht weiter von mir als das Ziel.
func _band_point(net: LsCheckpoints, reach: float, not_beyond_target: bool) -> Vector3:
	var me := brain.soldier.global_position
	var td := me.distance_to(target_pos)
	var best := Vector3.INF
	var bd := INF
	for k in reach_nodes(net, reach):
		if not _cover_filter(net, k, false, INF):
			continue
		var p: Vector3 = net.base_pos[k]
		var dm := me.distance_to(p)
		if not_beyond_target and dm > td:
			continue
		if dm < bd and dm > 1.0 and node_reachable(p):
			bd = dm
			best = p
	return best


## Annäherung: Deckungsknoten erreichbar ≤ rand·10 + 15 m, näher am Ziel als ich, ≥ 6 m vom Ziel; Zufallswahl.
func _approach_point(net: LsCheckpoints, d: float) -> Vector3:
	var cand: Array = []
	for k in reach_nodes(net, rng.randf() * 10.0 + 15.0):
		var p: Vector3 = net.base_pos[k]
		var pd := p.distance_to(target_pos)
		if pd < d and pd >= COVER_MIN_TARGET and _cover_filter(net, k, true, d) and node_reachable(p):
			cand.append(p)
	return cand[rng.randi() % cand.size()] if not cand.is_empty() else Vector3.INF


## Rückzug: erreichbar ≤ 20 m, vom Ziel weg (nicht genau in der Fluchtlinie), meiste Deckung (hockend 3, liegend 2 je
## Feind in Sicht) [B]. Ziel < 12 m und Waffe nicht im Gehen feuerbar → kein Punkt.
func _retreat_point(net: LsCheckpoints, d: float, kind: int) -> Vector3:
	if d < RETREAT_NO_WALK and not walk_fire(kind):
		return Vector3.INF
	var me := brain.soldier.global_position
	var away := me - target_pos
	away.y = 0.0
	var seen := _enemies_in_sight()
	var best := Vector3.INF
	var bs := -1
	for k in reach_nodes(net, RETREAT_REACH):
		var p: Vector3 = net.base_pos[k]
		var v := p - me
		v.y = 0.0
		if v.length() < 1.0 or p.distance_to(target_pos) <= d or (away.length() > 0.01 and v.normalized().dot(away.normalized()) > 0.995):
			continue
		var score := 0
		if net.base_stance[k] is Array:
			var m: Array = net.base_stance[k]
			for t: Soldier in seen:
				var bit := OrigCombatFsm.sector_bit(t.global_position - p)
				score += (3 if int(m[0]) & bit != 0 else 0) + (2 if int(m[2]) & bit != 0 else 0)
		if score > bs and node_reachable(p):
			bs = score
			best = p
	return best


# --- Angriffstakt 0x558AE0 ---------------------------------------------------------------

## A ≠ 0 und F == 0 → Feuerstoß (Zeitfenster) aufs Ziel; sonst Ziel anvisieren, Feuer eingestellt [B].
## Granate plant weiter EnemyBrain._combat (0x5584B0, dort mit Bedingung A ≠ 0).
func _attack(delta: float) -> void:
	if not _ok(target):
		_cease()
		return
	var d := brain.distance_to(target.global_position)
	if brain.alert_ms > 0.0 and fire_wait_ms <= 0.0 and _in_sight(target):
		var w := brain.soldier.current_weapon()
		if _burst_ms <= 0.0:
			_burst_ms = burst_ms(_kind(), d, rng)
			brain.burst_left = 1 << 20       # Stoßende bestimmt das Zeitfenster, nicht die Schusszahl
			brain._burst_start_mag = w.in_mag if w else 0
			brain.burst_pause = 0.0
		brain.skip_reaction = true
		brain.engage(target, delta)
		brain.skip_reaction = false
		if brain.soldier.trigger:
			fire_frames += 1
		_burst_ms -= delta * 1000.0
		if _burst_ms <= 0.0:
			bursts += 1
			brain.soldier.trigger = false
			brain.burst_left = 0
			fire_wait_ms = maxf(pause_ms(_kind(), d, rng), brain_pause_ms(d, brain.has_move_target(), rng))
		return
	_burst_ms = 0.0
	var p := target_pos + Vector3.UP * 1.3
	brain.look_at_point(p, delta, 6.0)
	brain.soldier.aim_point = p
	brain.soldier.has_aim_point = true
	brain.soldier.aiming = true
	brain.soldier.trigger = false


## Nach Ankunft zum Ziel wenden (Laufrichtung ≠ Zielrichtung, Sichtkegel ±50°) [E: Original wendet über die Haltungswahl].
func _face_target() -> void:
	if target_pos.is_finite():
		brain.look_at_point(target_pos + Vector3.UP * 1.3, 1.0, 100.0)


func _cease() -> void:
	_burst_ms = 0.0
	brain.soldier.trigger = false


func _arrived() -> bool:
	return not brain.has_move_target() or brain.arrived(1.2) or _state_s > MOVE_ABORT_S


func _go(p: Vector3, stance: int, mode: int) -> void:
	_stance = stance
	brain.soldier.stance_request = stance
	if brain.stationary or not p.is_finite():
		brain.stop_moving()
		return
	var q := brain.reachable_point(p) if brain.b044_fix() else p
	if not q.is_finite():
		brain.stop_moving()
		return
	brain.move_to(q, mode)


## Haltungswahl 0x552970 an der eigenen Stellung (nächster Knoten ≤ 2 m) [B], sonst Haltung bleibt.
func _pick_stance() -> void:
	var net := OrigCombatFsm.walk_net(brain)
	var k := net.nearest_node(brain.soldier.global_position, 2.0) if net else -1
	if k < 0 or not (net.base_stance[k] is Array) or not target_pos.is_finite():
		return
	var bit := OrigCombatFsm.sector_bit(target_pos - (net.base_pos[k] as Vector3))
	var prone_ok := int(net.base_stance[k][2]) & bit == 0 and brain.prone_allowed(target_pos)
	_stance = OrigCombatFsm.pick_stance(net.base_stance[k], bit, prone_ok, _stance)
	brain.soldier.stance_request = _stance
