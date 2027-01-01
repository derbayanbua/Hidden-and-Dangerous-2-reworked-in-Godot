class_name EnemyBrain
extends AIBrain
## Gegner-KI. Zustände nach dem Vorbild der Original-Skript-API
## (HUMAN_SETMODE_Guard, Patrouillen über Wegpunkte, HUMAN_Investigate,
## HUMAN_LookAround, OnAlarm/HUMAN_MoveToAlarm, KI-Modi Aggressive/Defensive).
##
##  GUARD/PATROL --(Verdacht)--> INVESTIGATE --(Erkennung)--> COMBAT
##        ^                            |                         |
##        +-------- (nichts) ----- SEARCH <---- (Ziel verloren) -+

enum State { GUARD, PATROL, INVESTIGATE, COMBAT, SEARCH }
enum Mode { AGGRESSIVE, DEFENSIVE }

const STATE_NAMES := ["Wache", "Patrouille", "Untersucht", "Kampf", "Sucht"]

var state: int = State.GUARD
var ai_mode: int = Mode.DEFENSIVE
var stationary := false           ## verlässt den Posten nie (z. B. Wachturm, MG-Nest)
var patrol_points: PackedVector3Array = []
var patrol_index := 0
var patrol_wait := 0.0
var home_pos := Vector3.ZERO
var home_yaw := 0.0
var alert_level := 0.0            ## 0 ruhig .. 1 alarmiert (bleibt erhöht)
var target: Soldier
var investigate_pos := Vector3.ZERO
var search_time := 0.0
var _state_time := 0.0
var _cover_pos := Vector3.INF
var _peek_timer := 0.0
var _peeking := true
var _no_los_time := 0.0
var _look_timer := 0.0
var _shout_cooldown := 0.0
var _base_sight := 55.0
var _corpse_to_check: Soldier
var _grenade_cd := 1.0
var _engaged_time := 0.0
var _flanked := false
var _flank_retry := 0.0           ## s bis zum nächsten Flankenversuch, wenn keine Flanke gefunden wurde
var flank_target := Vector3.INF   ## zuletzt gewählte Flankenposition (Debug/Test)
## Feuern in der Bewegung (auf dem Weg in Deckung/zur Flanke) bis zu dieser Entfernung.
## Treffsicherheit sinkt dabei über die Bewegungsstreuung des Soldaten (Soldier.current_spread).
var move_fire_range := 35.0

# --- Steuerung durch Original-Skripte (LsRuntime) ---
var runtime: Node                 ## LsRuntime, falls die Mission Originalskripte nutzt
var script_control := false       ## HUMAN_SETAIMODE_Zombie: nur Skript, keine eigene Taktik
var zombie_mode := false          ## B-021: Original-Modus 0x400 (Zombie): Leine min(Sicht/3; 25) m, Suche 7–12 s
## HUMAN_Suspend(true): friert die KI ein und nimmt die Figur aus der Welt (Soldier.set_suspended_hidden).
## [B] Im Original wartet der Befehl 2 s, erst dann verschwindet die Figur (C_Human::Freeze); Wecken wirkt sofort.
const SUSPEND_HIDE_DELAY := 2.0
var _hide_in := 0.0
var suspended := false:
	set(v):
		if v and not suspended:
			_hide_in = SUSPEND_HIDE_DELAY
		suspended = v
		if soldier and not v:
			soldier.set_suspended_hidden(false)


## Ausblenden ohne Wartezeit (Spielstand laden: die Figur war schon aus der Welt).
func hide_suspended_now() -> void:
	_hide_in = 0.0
	soldier.set_suspended_hidden(suspended)
var stimuli_registered := true    ## ARC-4: für Reize angemeldet (Suspend ab, SETEVENTS(True)/EndScript an)
var script_alarm_enabled := true  ## SetAlarmType(…, true/false)
var script_stance := -1
var script_move_mode: int = Soldier.MoveMode.WALK
var script_look_at := Vector3.INF
var _script_target := Vector3.INF
var _alarm_notified := false
## HUMAN_SetWaitForPlayer: beim Führen anhalten, wenn der Spieler zurückbleibt
var wait_for_player := false
var wait_turn := false            ## HUMAN_SetWaitForPlayer Argument 4: beim Warten zum aktiven Soldaten drehen (0x58E2B1) [B]
var wait_stop_dist := 12.0
var wait_resume_dist := 8.0
var _waiting_player := false

# --- Alarmarten (Original SetAlarmType(Maske, an/aus) / _GetAlarmType). Bedeutung der 10 Bits laut
# Originalskriptkommentar (BURMA2 bu2_08.scr, CZECH6 c5_r*.scr) [B]:
const AL_NEAR_SHOT := 1       ## nahe Schüsse
const AL_SHOT := 2            ## Schüsse
const AL_STEPS := 4           ## Schritte
const AL_SOUND := 8           ## Geräusche (OnUse: Türen, Schalter)
const AL_EXPLOSION := 16
const AL_SEE := 32            ## Feind gesehen
const AL_HURT := 64           ## verwundet
const AL_DEATHCRY := 128      ## Todesschrei eines Kameraden
const AL_FRIENDLY := 256      ## Beschuss durch die eigene Seite
const AL_CORPSE := 512        ## Leiche gesehen
var alarm_mask := 1023        ## SetAlarmType: welche Alarmarten OnAlarm auslösen
var events_enabled := true    ## HUMAN_SetEvents(false): keine KI-Ereignisse an das Skript (z. B. schlafende Posten)
var last_alarm_type := 0      ## _GetAlarmType: Art des Alarms, der zuletzt OnAlarm ausgelöst hat
var alarm_pos := Vector3.INF  ## Ort des letzten Alarmreizes (HUMAN_MoveToAlarm)
var _stimulus := AL_SEE
var _script_alarm_t := 0.0
## Skriptgesteuerte (Zombie-)Akteure: OnAlarmDone, wenn so lange kein neuer Alarmreiz kam (ANNAHME, Dauer nicht belegt)
const SCRIPT_ALARM_HOLD := 25.0

# --- Moral / Ergeben / Gefangennahme (hd2.exe, docs/re_notes_ai_surrender.md) ---
## Moral aus actors.bin (+0xF8, Standard 80). Ab Anfangsmoral ≥ 90 gerät der Soldat nie in Panik (Flag 1),
## ab ≥ 75 kämpft er in Panik bewaffnet weiter (Flag 2) [B 0x547A81, 0x5487DF, 0x54B955].
var morale := 80.0
var morale_initial := 80.0
var surrendered := false      ## Hände hoch (0x5A6450: KI vtable +0x100, Byte +0x2C1)
var captured := false         ## gefangen genommen (Flag 0x4000000, 0x5A6380)
var uniform_taken := false    ## Uniform abgegeben (Byte +0x1A5)
## Abstand, unter dem ein bedrängter Soldat sich ergibt statt zu fliehen: 15 m [B 0x80F620]
const SURRENDER_DIST := 15.0
var _surrender_check := 0.0
var _surrender_delay := -1.0   ## Original: Hände hoch nach 300 ms (Zustand 0x2000002, Zähler 0x12C)
var _captor: Soldier
var capture_action: Node      ## EnemyBrain.CaptureAction (Interactable am Soldaten)
var look_around := 0          ## HUMAN_LookAround(n), 0 = aus
var _look_around_t := 0.0
var _look_around_base := 0.0


func set_look_around(n: int) -> void:
	look_around = maxi(n, 0)
	_look_around_t = 0.0
	_look_around_base = _script_yaw()
	script_look_at = Vector3.INF


## RE-1 [E]: TurnAt wartet nicht mehr; ein direkt folgendes LookAround bzw. SETAIMODE_* darf die noch laufende Drehung
## nicht verwerfen → Blickrichtung zum TurnAt-Ziel statt der momentanen.
func _script_yaw() -> float:
	if not re1_on() or not script_look_at.is_finite():
		return soldier.look_yaw
	var to := script_look_at - soldier.global_position
	return atan2(-to.x, -to.z)


func script_move(pos: Vector3) -> void:
	# af1_finale2 [P]: Skriptweg mit allen Alarmarten gesperrt (SetAlarmType(1023, false)) beendet ein vorher (z. B. im
	# HUMAN_Suspend durch Leichen/Schüsse) begonnenes Untersuchen/Suchen – sonst übernimmt die Suche und der Soldat kehrt
	# zum Spawnposten zurück (AFRICA1-Verstärkung). Kampf (gesehener Feind) bleibt.
	if runtime != null and alarm_mask == 0 and (state == State.INVESTIGATE or state == State.SEARCH):
		set_state(State.GUARD)
	_script_move_abort_combat()
	_script_interrupted = false
	_script_target = pos
	_script_route = []
	script_look_at = Vector3.INF
	move_to(pos, script_move_mode)


func script_move_done() -> bool:
	if _script_interrupted:
		# Alarm-Skriptweg [P]: die eigene KI hat den Weg unterbrochen (Kampf/Suche). Im Original wartet der Skript-pc
		# (+0x1D8) weiter; fortgesetzt wird erst mit einer beendeten Bewegung (0x58D900) – also wenn die KI wieder ruhig
		# ist und ihr Heimweg endet. Vorher galt „kein Laufziel“ (Kampfautomat hält an) als Ankunft → das Skript gab
		# sofort den nächsten HUMAN_Move, mitten im Kampf. NUR mit `--skriptweg_warten=1` (Messung 10.11.: mehr
		# 40-s-Grenzen in ARCTIC4/CZECH6, TIRPIC_18 wartet im Kampf „Verloren“) – Standard aus.
		if (state == State.GUARD or state == State.PATROL) and not has_move_target():
			_script_interrupted = false
			return true
		return false
	var done := not has_move_target() or arrived(1.2)
	if done and not _script_route.is_empty():
		# B-033: nächster Wegpunkt der Checkpoint-Kantenfolge (LsRuntime._checkpoint_route)
		var rest := _script_route
		script_move(rest.pop_front())
		_script_route = rest
		return false
	if done and _script_target.is_finite():
		_script_target = Vector3.INF
		_script_prio = false
		if not script_control or _r7():
			# B-036c: Posten = erreichte Stelle (sonst läuft die Wache in der Delay-Pause zum Spawn zurück)
			home_pos = soldier.global_position
			home_yaw = soldier.look_yaw
	return done


## Alarm-Skriptweg (09.11.2026, docs/status/alarm_skriptweg.md): HUMAN_Move hat Vorrang vor Kampf/Suche. hd2.exe
## 0x421C00 Fall 0x1F → 0x5AF1D0 → 0x58E780: Bewegungsauftrag + Skript-pc (+0x1D8, Rückmeldung erst bei Ankunft) und,
## wenn der Gang NICHT 0x1000 ist (+0x1B0, nach Opcode-Reihenfolge Silence [P]), 0x58C400 = Kampf-/Alarmverhalten
## zurücksetzen (dieselbe Funktion ruft der Automat 0x549AE0 in Zustand 2 vor dem Heimweg) [B Ablauf, P Deutung].
## Vorher hielt OrigCombatFsm den Soldaten fest, der Weg lief in die 40-s-Grenze (ARCTIC3 squad1_4/5, sq1_p2_1/2,
## ARCTIC4 static_guard_4, NORWAY tirpic4/5/18). Nur Originalmissionen offline; `--skriptweg=0` = Stand davor.
## OnAlarmDone wird dabei NICHT gemeldet (kein Beleg, dass 0x58C400 das Skriptereignis auslöst) [P].
func script_move_override() -> bool:
	return _orig_rules() and String(Game.cli.get("skriptweg", "1")) != "0"


## Alarm-Skriptweg [E]: dieser Skriptweg hat Kampf/Suche beendet – bis zur Ankunft lenken Geräusche/Leichen/Zurufe
## nicht ab (Original: Skript-pc +0x1D8 wartet auf Ankunft; ob Hörreize den Auftrag im Original abbrechen, ist offen).
## Gesehener Feind und Treffer starten den Kampf weiterhin.
var _script_prio := false
var _script_interrupted := false   ## Skriptweg von Kampf/Suche unterbrochen (nur mit script_move_override)


func _script_move_abort_combat() -> void:
	if state != State.COMBAT and state != State.SEARCH and state != State.INVESTIGATE:
		return
	if not script_move_override() or script_move_mode == Soldier.MoveMode.SNEAK:
		return
	if Game.cli.has("debug_skriptweg"):
		print("SKRIPTWEG_ABBRUCH %s Zustand %s" % [soldier.name, state_name()])
	var notified := _alarm_notified
	_alarm_notified = false      # Zustandswechsel ohne ONALARMDONE
	set_state(_calm_state())
	_alarm_notified = notified
	_script_prio = true
	_search_limit = -1.0
	search_time = 0.0
	stop_moving()


## B-036c: HUMAN_Move läuft auch nach HUMAN_SETAIMODE_Defensive/Aggressive (script_control = false) – das Skript führt
## die Bewegung, solange die eigene KI ruhig ist (Wache/Patrouille). Vorher brach `_guard` (stop_moving am Posten) jeden
## Skriptweg sofort ab → bu1_01/al2_08 forderten denselben Weg endlos neu an.
func script_move_active() -> bool:
	return _script_target.is_finite() and (state == State.GUARD or state == State.PATROL)


## B-033: HUMAN_Move über die Checkpoint-Kanten (CheckpointJoin): Zwischenpunkte nacheinander, Ziel zuletzt.
## Jeder andere script_move verwirft eine laufende Kantenfolge.
var _script_route: Array = []


func script_route(points: Array) -> void:
	var q := points.duplicate()
	if q.is_empty():
		return
	_script_prio = false      # neuer Skriptbefehl; script_move setzt es wieder, wenn er Kampf/Suche beendet
	script_move(q.pop_front())
	_script_route = q


## HUMAN_IllFire(Ziel, ms): ms lang auf ein Ziel (Akteur oder Frame) feuern, z. B. Zielscheiben (ALPS1), Hinrichtung
## (ARCTIC3 Killer); blockiert das Skript für die Dauer
var _ill_fire_t := 0.0
var _ill_target: Node3D
var _ill_over := 0.0       ## 0.12.1: Nachlauf bis zum ersten Schuss (Stellung/Bordwaffe)
var _ill_ammo0 := 0


## Besetzte Stellung oder Waffensitz im Fahrzeug
func _mounted_gun() -> bool:
	return soldier.mounted != null or (soldier.vehicle != null and soldier.seat_index > 0)


## Mindestens ein Schuss: Stellung/Bordwaffe (0.12.1) und – AF-4 [E] – Handwaffe auf einen Frame (AF3a_18 Warnschüsse
## HUMAN_Attack(look_alarm, 200): 0,2 s endeten vor dem Ausrichten, es fiel kein Schuss)
func _min_shot() -> bool:
	return _mounted_gun() or (afa_on() and is_instance_valid(_ill_target) and not (_ill_target is Soldier))


func script_ill_fire(t: Node3D, seconds: float) -> void:
	_ill_target = t
	_ill_fire_t = maxf(seconds, 0.1)
	_ill_over = 0.0
	var w0 := soldier.current_weapon()
	_ill_ammo0 = w0.total_ammo() if w0 and _min_shot() else 0
	stop_moving()
	# B-051 [B]: nur echte IllFire-Aufträge (Controller +0xB4) – Geschosse fliegen durch Akteure (Ballistics.pass_actors)
	soldier.set_meta("illfire_shots", attack_illfire)


func ill_fire_done() -> bool:
	return _ill_fire_t <= 0.0


func _ill_fire_tick(delta: float) -> void:
	_ill_fire_t -= delta
	# 0.12.1 [E]: Stellungs-/Bordschütze schießt mindestens einmal (NORMANDY x_n1_n43–47 HUMAN_Attack(shoot, 300): 300 ms
	# endeten vor Ausrichten + erstem Schuss → Flak blieb stumm); höchstens 3 s Nachlauf
	if _ill_fire_t <= 0.0 and _ill_over < 3.0 and _ill_ammo0 > 0 and is_instance_valid(_ill_target) and _min_shot() \
			and soldier.current_weapon() and soldier.current_weapon().total_ammo() >= _ill_ammo0:
		_ill_over += delta
		_ill_fire_t = 0.0001
	soldier.move_input = Vector3.ZERO
	if not is_instance_valid(_ill_target) or _ill_fire_t <= 0.0:
		_ill_fire_t = 0.0
		soldier.set_meta("illfire_shots", false)
		cease_fire()
		return
	var p := _ill_target.global_position + (Vector3.UP * 1.2 if _ill_target is Soldier else Vector3.ZERO)
	look_at_point(p, delta, 8.0)
	soldier.aim_point = p
	soldier.has_aim_point = true
	soldier.aiming = true
	var w := soldier.current_weapon()
	if w == null:
		return
	if w.in_mag == 0 and not w.is_reloading():
		soldier.reload()
	_handle_bursts(w, facing_error(p) < 0.15, delta, distance_to(p))


func script_attack(t: Soldier) -> void:
	script_control = false
	target = t
	perception.awareness[t] = 1.0
	perception.last_known[t] = t.global_position
	set_state(State.COMBAT)


## AP-6: HUMAN_Attack/HUMAN_IllFire (gemeinsamer Handler 0x422776 → 0x58F1F0/0x58F260) [B]: Kampfauftrag am Gehirn
## (+0x1C4 Ziel-Akteur bzw. +0x1C8 Ziel-Frame, +0x1C0 = Argument 2, +0xB4 = IllFire, +0x1DC = Skript-pc für die Rückmeldung),
## Skript blockiert bis zur Rückmeldung. Argument 2 in den Originalskripten 200…60000 → Dauer in ms [P] (AFRICA3
## af3a_18: „Warnschüsse in die Luft“, HUMAN_Attack(look_alarm, 200)).
## Nachbau: Ziel = gegnerischer Soldat → Kampfautomat (OrigCombatFsm über _combat, Originalmissionen offline) mit diesem
## Ziel; Rückmeldung bei Ablauf der Dauer, Tod des Ziels oder Ende des Kampfes. Ziel = Frame/kein Gegner → feuern auf den
## Punkt für die Dauer. IllFire (+0xB4) = immer gezieltes Feuern auf Akteur/Frame ohne Automat [P]; die genaue Wirkung von
## +0xB4 im Automaten ist nicht dekodiert [offen].
## AP-6: HUMAN_SetSniper(an, n) → 0x4226B0 → 0x5AF700/0x5AE610 [B Setzer]: Gedächtnis(+0xB4).sniper = {Lage bei Aufruf
## (Frame +0x70), float(n), an/aus}. Der Leser von +0x14 ist nicht gefunden [offen]. Deutung [P]: n = Bewegungsradius in m
## um den Posten – die Originalskripte setzen nur 1/3/5/8/10 (AFRICA1/3/5), als Sichtweite unplausibel. Nachbau:
## Leine = n m um die Postenlage, kein Anmarsch/Nachrücken über die Leine hinaus, Heimweg = Posten; Sicht/Treffsicherheit
## unverändert (die frühere Annahme Sicht ≥ 120 m/Treffsicherheit +0,25 [E] entfällt). Flag 0x800 ist NICHT Sniper (blind).
var sniper_enabled := false
var sniper_post := Vector3.ZERO
var sniper_range := 0.0


func set_sniper(on: bool, range_m: float) -> void:
	sniper_enabled = on
	sniper_range = maxf(range_m, 0.0)
	if on:
		sniper_post = soldier.global_position
		home_pos = sniper_post
		home_yaw = soldier.look_yaw


var attack_left := 0.0
var attack_illfire := false
var _attack_target: Soldier


func script_attack_order(t: Node3D, seconds: float, illfire: bool) -> void:
	attack_illfire = illfire
	soldier.set_meta("illfire_shots", false)
	var s := t as Soldier
	# IllFire (Flag +0xB4) = gezieltes Feuern ohne Positionswechsel [P] (ALPS1 Zielscheiben, ARCTIC3 Hinrichtung)
	if not illfire and s and s.alive and s.team != soldier.team and s.team != Soldier.TEAM_NEUTRAL:
		_attack_target = s
		attack_left = maxf(seconds, 0.1)
		_ill_fire_t = 0.0
		script_attack(s)
		orig_fsm = null      # frischer Automat (Zustand 0) mit diesem Ziel
		orig_fight = null
		return
	_attack_target = null
	attack_left = 0.0
	script_ill_fire(t, seconds)


func attack_done() -> bool:
	if _attack_target == null:
		return ill_fire_done()
	if attack_left <= 0.0 or not is_instance_valid(_attack_target) or not _attack_target.alive \
			or state != State.COMBAT or not soldier.alive:
		_attack_target = null
		attack_left = 0.0
		return true
	return false


## HUMAN_SETAIMODE_Defensive/Aggressive nach Zombie (B-020): Typisch ist OnAlarm → HUMAN_SETAIMODE_Defensive → EndScript
## (ARCTIC1 r_arc1a_walker*.scr). Die eigene KI übernimmt den anstehenden Alarm: gesehener Feind → Kampf, sonst zum Ort
## des Alarmreizes (HUMAN_MoveToAlarm-Ziel). Posten = aktuelle Stelle (der Skriptweg hat ihn verlegt). Vorher blieb der
## Soldat in „Wache“ und lief zum Spawnpunkt zurück, bis ihn ein neuer Reiz traf [E Übergabe; Original-KI nicht dekodiert].
## R-7: Übergabe erst mit EndScript (0x58F680 → 0x5A3F20) [B], nicht schon mit HUMAN_SETAIMODE_*; `--r7=0` = Stand davor.
func leave_script_control() -> void:
	if not script_control:
		return
	script_control = false
	look_around = 0
	home_pos = soldier.global_position
	home_yaw = _script_yaw()
	script_look_at = Vector3.INF
	if not _alarm_notified:
		return
	alert_level = 1.0
	if is_instance_valid(target) and target.alive and perception.awareness.get(target, 0.0) >= 1.0:
		perception.last_known[target] = target.global_position
		set_state(State.COMBAT)
	elif alarm_pos.is_finite():
		investigate_pos = alarm_pos
		set_state(State.SEARCH)
		_alarm_move(_leash_clamp(alarm_pos))


## Aktionsradius um den Posten (hd2.exe 0x5478C0 speichert die Startlage in KI +0x180; Radius KI +0x1A4) [B Werte]:
## Aggressiv (Flag 0x100, 0x547AD0) 100000 = unbegrenzt; Defensiv (0x200, Standard ohne Modus, 0x547AF0)
## min(Sichtweite/2, 50) m; dritter Modus (0x400, 0x547BF0) min(Sichtweite/3, 25) m. Deutung „Leine um den Posten“ [P].
## B-021: der dritte Modus 0x400 ist HUMAN_SETAIMODE_Zombie – Skriptdispatcher 0x421C00, Opcode 0xCF (Namenstabelle
## 0x835F40) → 0x4225D3 push 0x400 → 0x5AF3F0 → 0x558400 → 0x547BF0 [B]. Opcode 0xCD Aggressive = 0x100, 0xCE Defensive = 0x200.
## G-17 (0.13): Postenradius Gehirn+0x194 und Alarmweite +0x1A4 sind zwei Größen [B, GAP_SPEC_gefecht_0.13 Gegenprüfung].
## Postenradius defensiv rand·10 + 20 m (0x547AF0), Zombie rand·5 + 7 m (0x547C06), aggressiv unbegrenzt – je Figur einmal
## gewürfelt; er begrenzt Postenpunkte/-deckung und damit die Suche. Mit `--orig_fight=0` gilt die alte Leine min(Sicht/2; 50)
## bzw. min(Sicht/3; 25) (Stand 0.12.10).
func leash_radius() -> float:
	# nur Originalmissionen (LsRuntime); eigene Übungseinsätze und MP-Bots behalten ihr bisheriges Verhalten
	if not _orig_rules():
		return INF
	if sniper_enabled:
		return sniper_range
	if orig_fight_on():
		if zombie_mode:
			return post_radius_zombie
		return INF if ai_mode == Mode.AGGRESSIVE else post_radius_def
	var sight :=float(soldier.get_meta("orig_params", {}).get("sight_range", _base_sight))
	if zombie_mode:
		return minf(sight / 3.0, 25.0)
	if ai_mode == Mode.AGGRESSIVE:
		return INF
	return minf(sight * 0.5, 50.0)


var post_radius_def := randf() * 10.0 + 20.0
var post_radius_zombie := randf() * 5.0 + 7.0
var alert_ms := 0.0                ## Alarmzeit A (Gehirn+0x1A8): Feuerfenster der Wache, OrigFight
var orig_fight: OrigFight          ## Gefecht 0x548840 (Wache/Angriff), nur bei Feind in Sicht


## Alarmweite +0x1A4 [B]: defensiv max(Sicht/2; 50) m, Zombie max(Sicht/3; 25) m [B Disassemblat 0x547C2B], aggressiv
## unbegrenzt. Wirkt nur in der Laderegel des Feuerfensters (0x547DAA).
func alert_range() -> float:
	var sight := float(soldier.get_meta("orig_params", {}).get("sight_range", _base_sight))
	if zombie_mode:
		return maxf(sight / 3.0, 25.0)
	if ai_mode == Mode.AGGRESSIVE:
		return INF
	return maxf(sight * 0.5, 50.0)


## Gefecht nach 0x548840 (OrigFight) nur Originalmissionen offline; `--orig_fight=0` = Stand 0.12.10.
func orig_fight_on() -> bool:
	return _orig_rules() and String(Game.cli.get("orig_fight", "1")) != "0"


## „Im Freien“ [E]: Original = eigener Sektor ist der Primärsektor der Szene (0x5AC4C0); Nachbau ohne Sektorbezug:
## kein Dach bis 30 m über dem Kopf; unsichtbare Kartenrand-Deckel (BORDER) zählen nicht (wie SupportStrike._ray_open).
func outdoors() -> bool:
	var p := soldier.global_position + Vector3.UP * 1.0
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.UP * 30.0, 1)
	var ex: Array[RID] = []
	for _i in 4:
		q.exclude = ex
		var hit := soldier.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return true
		if not SupportStrike.is_border(hit.get("collider")):
			return false
		ex.append(hit["rid"])
	return false


## Original-KI-Regeln (Leine, Suchzeit, Wahrnehmungsformel, Granatbedingung) nur für Originalmissionen offline.
func _orig_rules() -> bool:
	return runtime != null and not Net.is_online


## SP-KI Laufwege (docs/status/sp_ki_original.md): Bewegungen über das Fußwegenetz (check2.bin Abschnitt 1, Welt+0x54).
## Original [B]: Bewegungsvorbereitung 0x5656E0 liest den Bewegungspfad des Gehirns (vtable +0xD4 → Liste +0xE0); jeder
## Pfadpunkt trägt eine Knotennummer (+0x20, u16) des Netzes Welt+0x54 → Laufwege sind Knotenfolgen im Fußwegenetz. Ohne
## Pfad wird der aktuelle Knoten über 0x51D5C0(Lage, 5,0, −1) = nächster Knoten im Umkreis 5 m bestimmt [B].
## Nachbau: Start/Ziel je auf den nächsten Knoten ≤ 5 m, kürzester Weg im Gesamtnetz (Grund- + Skriptkanten, AStar3D) [P
## Suchverfahren], Wegstücke zwischen Knoten über das Navmesh [E]. Navmesh-Rückfall: kein Knoten in 5 m, keine Verbindung,
## Umweg > 1,8 × Luftlinie + 15 m, Ziel < 12 m [E], Netz fehlt, Fahrzeug/Stellung. Nur Originalmissionen offline (MP-Bots und
## Übungseinsätze haben kein runtime). `--ki_wege=0` = aus.
const WALK_SNAP := 5.0          ## 0x51D5C0 Arg 0x40A00000 [B]
const WALK_MIN_DIST := 12.0     ## [E]
const WALK_DETOUR_K := 1.8      ## [E]
var _walk_queue: Array = []     ## noch anzulaufende Knotenlagen (Ziel = _move_target)
var walk_routes := 0            ## Zähler für Tests/Messung
var walk_nodes_passed := 0


static func walk_route_switch() -> bool:
	return String(Game.cli.get("ki_wege", "1")) != "0"


func walk_route_enabled() -> bool:
	return _orig_rules() and walk_route_switch() and soldier != null and soldier.vehicle == null \
			and soldier.mounted == null


func walk_route_active() -> bool:
	return not _walk_queue.is_empty()


## Knotenlagen des Fußwegenetzes von a nach b (ohne a/b selbst); [] = Navmesh-Rückfall.
func plan_walk_route(a: Vector3, b: Vector3) -> Array:
	var net := OrigCombatFsm.walk_net(self)
	if net == null:
		return []
	var flat := Vector2(b.x - a.x, b.z - a.z).length()
	if flat < WALK_MIN_DIST:
		return []
	var na := net.nearest_node(a, WALK_SNAP)
	var nb := net.nearest_node(b, WALK_SNAP)
	if na < 0 or nb < 0 or na == nb:
		return []
	var r := net.route_nodes(na, nb)
	if r.is_empty():
		return []
	var pts: Array = []
	for k in r["nodes"]:
		pts.append(net.base_pos[k])
	# erster/letzter Knoten nicht „zurück“ anlaufen, wenn der nächste schon näher liegt
	if pts.size() >= 2 and a.distance_to(pts[1]) < (pts[0] as Vector3).distance_to(pts[1]):
		pts.pop_front()
	if pts.size() >= 2 and b.distance_to(pts[pts.size() - 2]) < (pts[pts.size() - 1] as Vector3).distance_to(pts[pts.size() - 2]):
		pts.pop_back()
	var length := a.distance_to(pts[0]) + (pts[pts.size() - 1] as Vector3).distance_to(b)
	for i in range(1, pts.size()):
		length += (pts[i - 1] as Vector3).distance_to(pts[i])
	if length > WALK_DETOUR_K * a.distance_to(b) + 15.0:
		return []
	return pts


func move_to(pos: Vector3, mode: int = Soldier.MoveMode.WALK) -> void:
	if not walk_route_enabled():
		_walk_queue = []
		super.move_to(pos, mode)
		return
	if not _walk_queue.is_empty() and _move_target.is_finite() and _move_target.distance_to(pos) < 0.5:
		soldier.move_mode = mode     # gleiches Ziel: laufende Knotenfolge behalten
		return
	var same := _move_target.is_finite() and _move_target.distance_to(pos) < 0.5
	super.move_to(pos, mode)
	if same:
		return
	_walk_queue = plan_walk_route(soldier.global_position, pos)
	if not _walk_queue.is_empty():
		walk_routes += 1
		agent.target_position = _walk_queue[0]
		if Game.cli.has("debug_ki_wege"):
			print("KI_WEG %s %d Knoten -> %s" % [soldier.name, _walk_queue.size(), str(pos)])


func update_movement(delta: float, face_move := true) -> void:
	if not _walk_queue.is_empty():
		if not _move_target.is_finite() or agent.target_position.distance_to(_walk_queue[0]) > 0.05:
			_walk_queue = []      # Ziel verworfen oder neu berechnet (Fortschrittswächter) → Navmesh
		else:
			var w: Vector3 = _walk_queue[0]
			var p := soldier.global_position
			if Vector2(w.x - p.x, w.z - p.z).length() < 1.5 and absf(w.y - p.y) < 2.5:
				_walk_queue.pop_front()
				walk_nodes_passed += 1
				_prog_best = INF
				_prog_t = 0.0
				agent.target_position = _walk_queue[0] if not _walk_queue.is_empty() else _move_target
	super.update_movement(delta, face_move)


## 0.11.7 AP-48e: Original-Zielfehler 0x5722B0 [B] nur mit Original-Regeln (`--orig_aim=0` = alte Formel)
func orig_aim_enabled() -> bool:
	return _orig_rules() and String(Game.cli.get("orig_aim", "1")) != "0"


## RE7 [B] 0x590400/0x590760: Bezugspunkt eines vom Skriptweg geholten Gegners ist der Alarmort, nicht der Posten → Suchen/
## Untersuchen ohne Postenleine. HUMAN_SetSniper bleibt an seinem Radius [E].
var _way_search := false


func _free_search() -> bool:
	return _way_search and not sniper_enabled and (state == State.SEARCH or state == State.INVESTIGATE)


func _in_leash(p: Vector3) -> bool:
	var r := leash_radius()
	return r == INF or _free_search() or Vector2(p.x - home_pos.x, p.z - home_pos.z).length() <= r


## ai_orig2: Leinengebiet als Fußwegenetz-Knotenliste (Original-Liste +0x168/+0x158 [B Nutzung, P Inhalt]), je
## Posten/Leine einmal berechnet (keine Schleife je Bild). Leine unbegrenzt → leere Liste (Zweig gilt nur nicht-aggressiv).
var _leash_cache: Array = []
var _leash_key := ""


func leash_nodes(net: LsCheckpoints) -> Array:
	var r := leash_radius()
	if r == INF or net == null:
		return []
	var key := "%s|%.1f|%d" % [str(home_pos.snapped(Vector3.ONE * 0.5)), r, net.base_pos.size()]
	if key != _leash_key:
		_leash_key = key
		_leash_cache = []
		for k in net.base_pos.size():
			var p: Vector3 = net.base_pos[k]
			if Vector2(p.x - home_pos.x, p.z - home_pos.z).length() <= r and absf(p.y - home_pos.y) < 6.0:
				_leash_cache.append(k)
	return _leash_cache


## Punkt auf den Aktionsradius zurückholen
func _leash_clamp(p: Vector3) -> Vector3:
	var r := leash_radius()
	var d := Vector2(p.x - home_pos.x, p.z - home_pos.z)
	if r == INF or d.length() <= r or _free_search():
		return p
	d = d.normalized() * r
	return Vector3(home_pos.x + d.x, p.y, home_pos.z + d.y)


## report = false (Skript HUMAN_SetAlarm(False), ARC-5): ohne OnAlarmDone, Alarm nur freigeben
func calm_down(report := true) -> void:
	alert_level = 0.0
	if not report:
		_alarm_notified = false
	set_state(_calm_state())


## Moraländerung 0x5A64F0 [B]: auf Mensch +0xF8 addieren, Grenzen 0 … Grundmoral (+0x128, nach Schwierigkeitsgrad)
func _add_morale(d: float) -> void:
	if soldier.team == Soldier.TEAM_AXIS and _orig_rules() and snd1_on():
		morale = clampf(morale + d, 0.0, morale_initial)


## Beschuss ohne Treffer / Einschlag dicht daneben (0x40000010/11, 0x548426 [B]): Moral −2, dann Ruf 122 (nicht ergeben)
func _on_under_fire(_shooter: Soldier) -> void:
	if soldier.team != Soldier.TEAM_AXIS or not soldier.alive or suspended or _unregistered() \
			or not (_orig_rules() and snd1_on()):
		return
	_add_morale(-2.0)
	if not surrendered and not captured:
		OrigAudio.speak_event(soldier, OrigAudio.EV_E_SUSPICIOUS, 5.0)


## Alarmende an das Skript (Rückgabe der KI). ARC-6 [B] 0x547D80 → 0x5A64F0(100): Moral +100, gedeckelt auf die Grundmoral;
## nur Originalmissionen offline wie die übrige Moralregel.
func _alarm_done() -> void:
	_alarm_notified = false
	if arc1_on() and snd1_on():
		_add_morale(100.0)
	elif _orig_rules() and arc1_on():
		morale = maxf(morale, minf(morale + 100.0, 100.0))
	if _notify_script("ONALARMDONE") and _r7():
		script_control = true       # R-7 [B] 0x590700: Steuerung zurück an das Skript, Umsehen 0
		look_around = 0
		script_look_at = Vector3.INF


## ARC-4 [B]: Suspend meldet die Figur von den Reizen ab (0x5A7F50), HUMAN_SETEVENTS(True) wieder an (0x5A7FA0), auch
## suspendiert. Angemeldet geht ein Reiz nur als OnAlarm an das Skript; die eingefrorene KI handelt nicht selbst.
## Treffer gehen auch ohne Anmeldung durch (`_hit_alarm`, 0x590400 [B]).
func _suspended_stimulus(type: int, pos: Vector3) -> void:
	if (stimuli_registered or _hit_alarm(type)) and arc1_on():
		_script_alarm(type, pos)


## [B] Treffer = Gehirn-vtable 0x811500 +0xBC (0x590400): setzt Alarmart 0x40 (= AL_HURT), Alarmort und OnAlarm (0x41DA20)
## direkt aus dem Schaden – ohne Reizanmeldung und ohne Prüfung von Bit 0x40000000 (SETEVENTS). Nur die Alarmart-Sperre gilt.
func _hit_alarm(type: int) -> bool:
	return type == AL_HURT and _orig_rules() and noa_on()


## ARC1 (ARC-1/4/5/6, A1-2) an; `--arc1=0` = Stand davor (nur Vergleichsläufe)
static func arc1_on() -> bool:
	return String(Game.cli.get("arc1", "1")) != "0"


## DH2-AFa (AF-4, AF-7) an; `--afa=0` = Stand davor (nur Vergleichsläufe)
static func afa_on() -> bool:
	return String(Game.cli.get("afa", "1")) != "0"


## DH2-NO2a (NO2-2/3/4/5) an; `--no2a=0` = Stand davor (nur Vergleichsläufe)
static func no2a_on() -> bool:
	return String(Game.cli.get("no2a", "1")) != "0"


## DH2-NOa (NO-3) an; `--noa=0` = Stand davor (nur Vergleichsläufe)
static func noa_on() -> bool:
	return String(Game.cli.get("noa", "1")) != "0"


## DH2-RE1 (TurnAt, MoveToAlarm, Investigate) an; `--re1=0` = Stand 0.13.0 (nur Vergleichsläufe)
static func re1_on() -> bool:
	return String(Game.cli.get("re1", "1")) != "0"


## DH2-HIT1/HIT2 (Alarmort nur bei neuem Alarm, Schütze aus Leiche/Todesschrei, Waffe fällt) und RE7 (_free_search) an; `--hit1=0` = Stand davor (nur Vergleichsläufe)
static func hit1_on() -> bool:
	return String(Game.cli.get("hit1", "1")) != "0"


## NO-3: wach, aber HUMAN_SETEVENTS(false) nie zurückgenommen (NORMANDY N24/N25 im Blutbad: Whenever player →
## Suspend(false) ohne SETEVENTS(true)) → keine Reize, kein OnAlarm, keine Übergabe an die KI (ARC-7).
## SETEVENTS(false) 0x58F5D0 setzt Gehirn+0x50 Bit 0x40000000; Suspend(false) 0x5AF570 meldet wieder an (0x5A7FA0), das Bit
## bleibt. Je Weg: Sicht [B] 0x570280 (Bit 0x40000800 → unsichtbar); Gehör/Schüsse/Zuruf [B] 0x5A54E4 (vor jedem Aufruf des
## Alarmsetzers 0x5900E0 = vtable +0xB0, der selbst kein Bit prüft); Leiche [P] (über Sicht); Treffer offen [B] → `_hit_alarm`.
## Nicht an stimuli_registered: ARCTIC1 r_arc1a_walker1 wird nur per Suspend(false) geweckt und braucht seine Reize.
func _unregistered() -> bool:
	return not events_enabled and state != State.COMBAT and _orig_rules() and noa_on()


func _notify_script(key: String) -> bool:
	return runtime != null and is_instance_valid(runtime) and runtime.notify(soldier, key)


## R-6 (Suchende) an; `--r6=0` = feste Suchzeiten wie bis 0.13.2 (nur Vergleichsläufe)
static func r6_on() -> bool:
	return String(Game.cli.get("r6", "1")) != "0"


func _r6() -> bool:
	return _orig_rules() and r6_on()


## R-7 (vor EndScript handelt nur das Skript) an; `--r7=0` = Stand bis 0.13.2 (nur Vergleichsläufe)
static func r7_on() -> bool:
	return String(Game.cli.get("r7", "1")) != "0"


## Nur Gegner: Verbündete und Neutrale führt weiter AllyBrain
func _r7() -> bool:
	return soldier.team == Soldier.TEAM_AXIS and _orig_rules() and r7_on()


## R-5 (Gangart Guard: Clip und Sichtstufe) an; `--guard2=0` = wie Gehen (nur Vergleichsläufe)
static func guard2_on() -> bool:
	return String(Game.cli.get("guard2", "1")) != "0"


## R-14 (KI besetzt Stellungen selbst) an; `--post2=0` = nur per Skript (nur Vergleichsläufe)
static func post2_on() -> bool:
	return String(Game.cli.get("post2", "1")) != "0"


## ARC-3 (Skriptblick und Liegen auch in Ruhe) an; `--arc3=0` = Stand bis 0.13.2 (nur Vergleichsläufe)
static func arc3_on() -> bool:
	return String(Game.cli.get("arc3", "1")) != "0"


func _script_tick(delta: float) -> void:
	if script_stance >= 0:
		soldier.stance_request = script_stance
	if not has_move_target():
		_script_look(delta)
	soldier.move_mode = script_move_mode
	if wait_for_player and has_move_target():
		var nearest := INF
		var player := Vector3.ZERO
		for p in get_tree().get_nodes_in_group("team_0"):
			var ps := p as Soldier
			if ps and ps != soldier and ps.alive and ps.is_player_controlled and distance_to(ps.global_position) < nearest:
				nearest = distance_to(ps.global_position)
				player = ps.global_position
		if nearest > wait_stop_dist:
			_waiting_player = true
		elif nearest < wait_resume_dist:
			_waiting_player = false
		if _waiting_player:
			soldier.move_input = Vector3.ZERO
			if wait_turn and nearest < INF:
				look_at_point(player + Vector3.UP * 1.5, delta, 4.0)
			return
	update_movement(delta, true)


func _script_look(delta: float) -> void:
	if script_look_at.is_finite():
		look_at_point(script_look_at + Vector3.UP * 1.5, delta, 4.0)
	elif look_around > 0:
		# HUMAN_LookAround(n): Umsehen um die aktuelle Blickrichtung (Weite nach n – ANNAHME, Stufen nicht belegt)
		_look_around_t += delta
		var yaw := _look_around_base + sin(_look_around_t * 0.6) * minf(0.25 * look_around, 1.2)
		soldier.look_yaw = rotate_toward(soldier.look_yaw, yaw, 4.0 * delta) if re1_on() else yaw


var flank_origin := Vector3.INF   ## Position bei der Flankenentscheidung
var orig_fsm: OrigCombatFsm       ## AP-3: Kampfautomat 0x549AE0 (nur Originalmissionen offline, im Kampf)
var _search_limit := -1.0


func setup(s: Soldier) -> void:
	super.setup(s)
	home_pos = s.global_position
	home_yaw = s.look_yaw
	_base_sight = perception.sight_range
	perception.target_detected.connect(_on_detected)
	perception.suspicious.connect(_on_suspicious)
	perception.heard.connect(_on_heard)
	perception.corpse_seen.connect(_on_corpse)
	Events.alarm_raised.connect(_on_alarm)
	s.damaged.connect(_on_damaged)
	s.under_fire.connect(_on_under_fire)
	perception.heard.connect(func(pos, kind, source):
		if _is_near_impact(pos, kind, source):
			_on_under_fire(source))
	s.died.connect(func(_x): OrigAudio.set_combat(self, false))
	Events.soldier_died.connect(_on_any_death)
	state = State.PATROL if patrol_points.size() > 1 else State.GUARD
	if s.team == Soldier.TEAM_AXIS and not Net.is_online:
		var ca := CaptureAction.new()
		ca.name = "CaptureAction"
		ca.brain = self
		s.add_child(ca)
		capture_action = ca


func _physics_process(delta: float) -> void:
	if soldier == null:
		return
	if not enabled or not soldier.alive:
		# DH2-T2c V-1 [E]: keine stehengebliebene Laufabsicht/kein Abzug, wie im Suspend-Pfad (B-020) – sonst läuft die Figur
		# mit der letzten Absicht weiter (a1 walker_guard_2: Gehirnwerte eingefroren, Fußmarsch ~400 m bis aus der Welt)
		soldier.move_input = Vector3.ZERO
		soldier.trigger = false
		return
	if perception:
		perception.orig_formula = _orig_rules() or Perception.orig_everywhere()   # B-021; G-004 Option: Wahrnehmungsformel des Originals nur in Originalmissionen offline
	path_follow_fix = b044_fix()    # B-044: Wegfolge-Korrektur/Fortschrittswächter (AIBrain)
	if surrendered or captured:
		_surrender_tick(delta)
		return
	if suspended:
		if _hide_in > 0.0:
			_hide_in -= delta
			if _hide_in <= 0.0:
				soldier.set_suspended_hidden(true)
		# B-020: HUMAN_Suspend friert den Akteur ein. Vorher blieb die letzte Laufabsicht stehen – ARCTIC1 Kanisternik lief
		# als „ruhender“ Akteur geradeaus weiter, den Hang hinunter und aus der Karte.
		soldier.move_input = Vector3.ZERO
		soldier.trigger = false
		# ARC-12 [B] 0x4226F9: Suspend greift erst nach 2 s, die Haltung davor wird noch eingenommen (ARCTIC4 AG_In_1–3 hocken)
		if script_stance >= 0 and _orig_rules():
			soldier.stance_request = script_stance
		# DH2-NO2-2 [E]: Feuerauftrag im Schlaf verfällt sofort (NORMANDY2 Ally_1 → Sniper_3 Signal 15 → IllFire) – Skript
		# wartet nicht bis zum Zeitlimit, nach dem Wecken wird nichts nachgeschossen. Zustellung im Original offen [?].
		if no2a_on():
			_ill_fire_t = 0.0
			attack_left = 0.0
		return
	_surrender_check -= delta
	if _surrender_check <= 0.0:
		_surrender_check = 0.25
		_check_surrender()
		if surrendered:
			return
	_call_cooldown = maxf(_call_cooldown - delta, 0.0)
	if _script_alarm_t > 0.0:
		_script_alarm_t -= delta
		if _script_alarm_t <= 0.0 and _alarm_notified and script_control and not _r7():   # R-7: nur die KI beendet den Alarm
			_alarm_done()
	if attack_left > 0.0:
		attack_left -= delta
	if _ill_fire_t > 0.0:
		_ill_fire_tick(delta)
		return
	if soldier.mounted != null or (soldier.vehicle != null and soldier.seat_index > 0 \
			and soldier.vehicle.has_method("seat_weapon") and soldier.vehicle.seat_weapon(soldier.seat_index) != null):
		_mounted_tick(delta)
		return
	var scripted := (script_control and not _zombie_fights()) or script_move_active()
	if scripted and (has_move_target() or not _r7()):
		_script_tick(delta)
		return
	# perf_gross: Tick-Staffelung nach Distanz (nur Ruhezustände Wache/Patrouille, Verhalten unverändert –
	# der Zustand bekommt die aufgelaufene Zeit). > 60 m jedes 2., > 120 m jedes 4. Bild. `--ai_lod=0` = aus.
	if (scripted or state == State.GUARD or state == State.PATROL) and _ai_lod_on:
		_lod_acc += delta
		_lod_n += 1
		if _lod_n >= _lod_every:
			_lod_n = 0
			_lod_every = _lod_interval()
		else:
			return
		delta = _lod_acc
	_lod_acc = 0.0
	if scripted:
		_script_tick(delta)
		return
	_state_time += delta
	_shout_cooldown = maxf(_shout_cooldown - delta, 0.0)
	match state:
		State.GUARD: _guard(delta)
		State.PATROL: _patrol(delta)
		State.INVESTIGATE: _investigate(delta)
		State.COMBAT: _combat(delta)
		State.SEARCH: _search(delta)
	if stationary and state != State.GUARD:
		stop_moving()
	update_movement(delta, state != State.COMBAT or (orig_fight.face_move if orig_fight != null
		else (orig_fsm.face_move if orig_fsm != null else _flee1())))    # FLEE1: Flucht/Munition holen = in Laufrichtung


var _lod_acc := 0.0
var _lod_n := 0
var _lod_every := 1
static var _ai_lod_on: bool:
	get:
		if _ai_lod_state < 0:
			_ai_lod_state = 0 if (Game != null and String(Game.cli.get("ai_lod", "1")) == "0") else 1
		return _ai_lod_state == 1
static var _ai_lod_state := -1


## perf_gross: Takt nach Abstand zur Kamera (Spieler). Unbekannte Kamera → jedes Bild.
func _lod_interval() -> int:
	var vp := soldier.get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	if cam == null:
		return 1
	var d2 := cam.global_position.distance_squared_to(soldier.global_position)
	if d2 > 14400.0:
		return 4
	if d2 > 3600.0:
		return 2
	return 1


func set_state(s: int) -> void:
	if s == state:
		return
	# Original-Skriptereignisse: OnAlarm beim Eintritt in den Kampf, OnAlarmDone bei Beruhigung
	if s == State.COMBAT:
		_script_alarm(_stimulus, target.global_position if is_instance_valid(target) else soldier.global_position)
	elif (s == State.GUARD or s == State.PATROL) and (_alarm_notified or (_r7() and not script_control)):
		_alarm_done()
	# Original-Missionsmusik: Action, solange mindestens ein Gegner im Kampf ist (hd2.exe 0x5832F0 -> 0x69E920)
	OrigAudio.set_combat(self, s == State.COMBAT)
	# Gegner-Rufe (speech.set Sätze „Enemy G #1–#4“, deutsche Aufnahmen 9000xxxx). Original 0x5482F0 [B]: nur 121/118/122
	# mit Sperre 10/8/5 s; 119/120/123 haben dort keinen Aufrufer -> nur mit --enemy_calls=old. Auslösezeitpunkte [P]
	if soldier and soldier.alive:
		if s == State.INVESTIGATE and state != State.COMBAT:
			OrigAudio.speak_event(soldier, OrigAudio.EV_E_SUSPICIOUS, 5.0)
		elif (s == State.GUARD or s == State.PATROL) and state == State.INVESTIGATE and old_enemy_calls():
			OrigAudio.speak_event(soldier, OrigAudio.EV_E_NOTHING, 4.0)
		elif (s == State.GUARD or s == State.PATROL) and state == State.SEARCH and old_enemy_calls():
			OrigAudio.speak_event(soldier, OrigAudio.EV_E_CANCEL, 4.0)
	state = s
	if s != State.GUARD and s != State.PATROL:
		if _script_target.is_finite() and script_move_override() and String(Game.cli.get("skriptweg_warten", "0")) == "1":
			_script_interrupted = true    # Alarm-Skriptweg: Skript wartet weiter (s. script_move_done)
		if _script_target.is_finite() and _orig_rules() and hit1_on():
			_way_search = true
		_script_target = Vector3.INF    # B-036c: Skriptweg endet mit Kampf/Untersuchen/Suche
		_script_route = []
	else:
		_way_search = false
	_script_prio = false     # Alarm-Skriptweg: jeder Zustandswechsel beendet den Vorrang (_script_move_abort_combat setzt ihn danach)
	_state_time = 0.0
	_cover_pos = Vector3.INF
	_engaged_time = 0.0
	_flanked = false
	_flank_retry = 0.0
	_flee_goal = Vector3.INF
	_flee_wait = 0.0
	_empty_goal = Vector3.INF
	_empty_wait = 0.0
	_empty_corpse = null
	if s != State.COMBAT:
		cease_fire()
	orig_fsm = null    # AP-3: Automat startet bei jedem Kampfeintritt neu (Zustand 0)
	orig_fight = null


# --- Zustände ----------------------------------------------------------------

func _guard(delta: float) -> void:
	# ARC-3/NO2-4 (nur Haltung): Skript-Hocken bleibt in Originalmissionen auch in Ruhe/nach dem Alarm (DeAlarm-Punkte)
	# Schalter zuletzt: läuft je Wache und Takt
	var crouch := script_stance == Soldier.Stance.CROUCH and _orig_rules() and no2a_on()
	var away := distance_to(home_pos) > 1.5
	var arc3 := (script_stance == Soldier.Stance.PRONE or script_look_at.is_finite() or look_around > 0) \
			and _orig_rules() and arc3_on()
	soldier.stance_request = Soldier.Stance.CROUCH if crouch else Soldier.Stance.STAND
	if arc3 and not away and script_stance == Soldier.Stance.PRONE:
		soldier.stance_request = Soldier.Stance.PRONE
	if away:
		move_to(home_pos, Soldier.MoveMode.WALK)
		return
	stop_moving()
	if arc3 and (script_look_at.is_finite() or look_around > 0):
		_script_look(delta)
		return
	# langsames Umsehen um die Grundrichtung (HUMAN_LookAround)
	var sweep := sin(_state_time * 0.35) * 0.6 * (1.0 + alert_level)
	soldier.look_yaw = rotate_toward(soldier.look_yaw, home_yaw + sweep, delta * 1.2)
	soldier.look_pitch = move_toward(soldier.look_pitch, 0.0, delta)


func _patrol(delta: float) -> void:
	soldier.stance_request = Soldier.Stance.STAND
	if patrol_points.is_empty():
		set_state(State.GUARD)
		return
	if patrol_wait > 0.0:
		patrol_wait -= delta
		soldier.look_yaw += sin(_state_time * 0.8) * delta * 0.5
		return
	var p := patrol_points[patrol_index]
	if distance_to(p) < 1.2 or not has_move_target():
		if distance_to(p) < 1.2:
			patrol_index = (patrol_index + 1) % patrol_points.size()
			patrol_wait = randf_range(1.5, 4.0)
			return
		move_to(p, Soldier.MoveMode.WALK)
	soldier.look_pitch = move_toward(soldier.look_pitch, 0.0, delta)


func _investigate(delta: float) -> void:
	soldier.stance_request = Soldier.Stance.STAND
	soldier.aiming = true
	if _state_time < 1.2:
		# erst hinsehen (Reaktion), dann vorsichtig hingehen
		stop_moving()
		look_at_point(investigate_pos + Vector3.UP, delta, 3.0)
		return
	var goal := _leash_clamp(investigate_pos)
	if b044_fix() and distance_to(investigate_pos) > 2.0 and not has_move_target():
		# B-044: Punkt außerhalb der Leine bzw. ohne Weg → nicht 25 s auf der Stelle „hingehen“, sondern hier umsehen [E]
		var rp := reachable_point(goal)
		if not rp.is_finite() or distance_to(rp) < 2.0:
			goal = soldier.global_position
		else:
			goal = rp
	if distance_to(investigate_pos) > 2.0 and distance_to(goal) > 2.0:
		if not (b044_fix() and has_move_target()):
			move_to(goal, Soldier.MoveMode.WALK)
	else:
		stop_moving()
		if _corpse_to_check and is_instance_valid(_corpse_to_check):
			_raise_alarm("Leiche gefunden")
			_corpse_to_check = null
		_look_timer += delta
		soldier.look_yaw += delta * 1.2
		if _look_timer > 5.0:
			_look_timer = 0.0
			set_state(State.SEARCH if alert_level > 0.5 else _calm_state())
	if _state_time > 25.0:
		set_state(_calm_state())


## Sucht eine Deckung seitlich versetzt zur Achse Gegner–Ziel (beide Seiten, zufällige Reihenfolge,
## wachsender Suchradius, je Kombination mehrere Stichprobenrunden). INF, wenn keine echte Flanke
## (mindestens 5 m seitlich) gefunden wurde.
func _find_flank(tpos: Vector3, threat_eye: Vector3) -> Vector3:
	var to_t := tpos - soldier.global_position
	to_t.y = 0.0
	var first := -1.0 if randf() < 0.5 else 1.0
	for radius: float in [8.0, 12.0, 16.0]:
		for side: float in [first, -first]:
			var perp := Vector3(-to_t.z, 0, to_t.x).normalized() * side
			var center := soldier.global_position + perp * 12.0 + to_t.normalized() * minf(to_t.length() * 0.3, 8.0)
			for _round in 2:
				var c := find_cover_around(center, threat_eye, radius)
				if c.is_finite() and absf((c - soldier.global_position).dot(perp)) > 5.0:
					return c
	return Vector3.INF


func _combat(delta: float) -> void:
	perception.forget_dead()
	if _flee1():
		if _flee_tick(delta) or _empty_tick(delta):
			return
	# Stand vor FLEE1: Panik (Moral < 20 oder ohne Munition) und Feind ≥ 15 m: Flucht 25 m vom Ziel weg [E]
	elif ((morale < 20.0 and morale_initial < 90.0) or not is_armed()) and not (is_armed() and morale_initial >= 75.0) \
			and is_instance_valid(target) and target.alive and distance_to(target.global_position) >= SURRENDER_DIST:
		if not has_move_target() or arrived(1.5):
			var away := soldier.global_position - target.global_position
			away.y = 0.0
			var fp := soldier.global_position + away.normalized() * 25.0
			if b044_fix():
				# abgebrochener Fluchtweg (physisch versperrt, obwohl das Netz einen Weg kennt): Ziel merken und meiden
				if _flee_goal.is_finite() and distance_to(_flee_goal) > 3.0:
					_flee_bad.append(_flee_goal)
					if _flee_bad.size() > 8:
						_flee_bad.pop_front()
				fp = _flee_point(away.normalized())
				_flee_goal = fp
			if fp.is_finite():
				move_to(fp, Soldier.MoveMode.RUN)
			else:
				soldier.stance_request = Soldier.Stance.CROUCH    # kein erreichbarer Fluchtpunkt: ducken [E]
		cease_fire()
		return
	var visible := perception.best_target()
	if visible:
		target = visible
		_no_los_time = 0.0
	else:
		_no_los_time += delta
	if _post_tick(delta):
		return
	if (target == null or not target.alive) and not ((orig_fsm != null or orig_fight != null) and _orig_rules()):
		target = null
		set_state(State.SEARCH)
		return
	if target == null or not target.alive:
		_orig_fsm_tick(delta)    # AP-3: Ziel tot/verloren – der Automat entscheidet (Zustand 8 → neues Ziel bzw. 2)
		return
	var tpos: Vector3 = perception.last_known.get(target, target.global_position)
	var threat_eye := tpos + Vector3.UP * 1.5
	# Kampfrufe bei Sicht: unbewaffnet „I Don't Have A Gun“ (114); „Get Him!“ (119, ohne Original-Aufrufer) nur alt.
	# Abstand 8–14 s je Sprecher = Annahme
	if visible and _state_time > 2.0:
		var armed := soldier.current_weapon() != null and soldier.current_weapon().data.action != WeaponData.Action.MELEE
		if not armed or old_enemy_calls():
			OrigAudio.speak_event(soldier, OrigAudio.EV_E_ATTACK if armed else OrigAudio.EV_E_NO_WEAPON, randf_range(8.0, 14.0))

	# Granate: Ziel hält sich hinter Deckung auf (Original: ATTACK_THROW_GRENADE).
	# Vor der Deckungslogik, damit auch auf dem Weg in Deckung geworfen wird.
	_grenade_cd = maxf(_grenade_cd - delta, 0.0)
	var tdist := distance_to(tpos)
	var gpos := Vector3.INF
	if _orig_rules() and OrigCombatFsm.ai_orig2():
		gpos = _orig_grenade_target(delta)      # 0x5584B0 [B]
		if orig_fight_on() and alert_ms <= 0.0 and ai_mode != Mode.AGGRESSIVE:
			gpos = Vector3.INF                  # 0.13: Granate nur bei Alarmzeit A ≠ 0 [B]
	elif _no_los_time > 2.0 and _grenade_cd <= 0.0 and tdist > 8.0 and tdist < 32.0:
		gpos = tpos
	if gpos.is_finite() and not stationary:
		_grenade_cd = randf_range(12.0, 20.0)
		_gren_ms = 0.0      # [P] Zeitgeber +0x1AC beginnt nach dem Wurf neu (auch bei Fehlwurf, sonst Versuch je Bild)
		if orig_aim_enabled():
			gpos = _OrigAiAim.grenade_target(gpos, _OrigAiAim.shooting_of(soldier))   # 0x5722B0 Granatzweig [B]
		if throw_grenade_at(gpos):
			stop_moving()
			_cover_pos = Vector3.INF   # danach neue Deckung wählen
			return
		_gren_block("wurf_fehl")

	# AP-3: Originalmissionen offline → Kampfautomat hd2.exe 0x549AE0 (OrigCombatFsm) statt eigener Deckungs-/Flankenlogik.
	# AP-48f (0.10.1): auch Stellungsposten (stationary, im Original unbekannt) laufen über den Automaten, ohne Ortswechsel
	# (OrigCombatFsm.hold_post); `--b048f=0` = alte Herausschau-Logik.
	if _orig_rules() and (not stationary or String(Game.cli.get("b048f", "1")) != "0"):
		_orig_fsm_tick(delta)
		return
	if stationary:
		_cover_pos = soldier.global_position
	# Deckung suchen (einmalig bzw. wenn Deckung verloren)
	if _cover_pos == Vector3.INF and _state_time > 0.2:
		var bias := 0.6 if ai_mode == Mode.AGGRESSIVE else 0.0
		_cover_pos = find_cover(threat_eye, 14.0 if ai_mode == Mode.AGGRESSIVE else 9.0, bias)
		if _cover_pos.is_finite() and _in_leash(_cover_pos):
			move_to(_cover_pos, Soldier.MoveMode.RUN)
		else:
			_cover_pos = soldier.global_position   # keine Deckung: vor Ort hinknien
	var in_cover := _cover_pos.is_finite() and distance_to(_cover_pos) < 1.5
	if not in_cover and has_move_target():
		# auf dem Weg in Deckung bzw. zur Flanke: im Laufen weiterfeuern (Niederhalten),
		# solange das Ziel sichtbar und in Reichweite ist
		soldier.stance_request = Soldier.Stance.STAND
		if visible and distance_to(target.global_position) < move_fire_range:
			# aus der Hüfte im Laufschritt: Zielen würde das Rennen auf Gehen ×0,6 bremsen
			# (Soldier._update_movement), Sprinten erlaubt kein Feuern -> JOG, ungenauer (spread_hip)
			soldier.move_mode = Soldier.MoveMode.JOG
			engage(target, delta)
			soldier.aiming = false
		else:
			soldier.move_mode = Soldier.MoveMode.RUN
			cease_fire()
			_turn_towards_dir((agent.get_next_path_position() - soldier.global_position).normalized(), delta, 8.0)
		return
	stop_moving()

	# Flankieren (nur aggressiv): nach längerem Feuergefecht seitlich versetzt
	# neue Deckung suchen, um das Ziel aus einem anderen Winkel zu fassen
	_engaged_time += delta
	_flank_retry = maxf(_flank_retry - delta, 0.0)
	if ai_mode == Mode.AGGRESSIVE and not stationary and not _flanked and _engaged_time > 8.0 and _flank_retry <= 0.0:
		var flank := _find_flank(tpos, threat_eye)
		if flank.is_finite() and _in_leash(flank):
			_flanked = true
			_cover_pos = flank
			flank_target = flank
			flank_origin = soldier.global_position
			move_to(flank, Soldier.MoveMode.RUN)
			return
		# keine Flanke gefunden: nicht aufgeben, nach kurzer Zeit erneut suchen
		# (Stichproben sind zufällig, Lage/Ziel können sich ändern)
		_flank_retry = 2.0

	# Herausschauen und Feuern im Wechsel mit Abducken
	_peek_timer -= delta
	if _peek_timer <= 0.0:
		_peeking = not _peeking
		_peek_timer = randf_range(1.8, 3.5) if _peeking else randf_range(1.0, 2.2)
	if _peeking or not visible:
		soldier.stance_request = Soldier.Stance.CROUCH if _crouch_has_los(threat_eye) else Soldier.Stance.STAND
		if visible:
			engage(target, delta)
		else:
			cease_fire()
			look_at_point(threat_eye, delta, 4.0)
	else:
		soldier.stance_request = Soldier.Stance.CROUCH
		cease_fire()
		var w := soldier.current_weapon()
		if w and w.in_mag < w.data.magazine_size * 0.4:
			soldier.reload()

	# Ziel länger nicht sichtbar
	if _no_los_time > 6.0:
		if ai_mode == Mode.AGGRESSIVE:
			investigate_pos = tpos
			set_state(State.SEARCH)
		elif _no_los_time > 14.0:
			set_state(State.SEARCH)


## ai_orig2 (08.11.2026): Granatbedingung 0x552200 vollständig dekodiert [B] (≥ 20 m und Neigung < sin 10° prüft _combat):
##  - Automatenzustand (+0xA8, virtuell +0x10) NICHT 0/2/6/7/9 (Eröffnen, Verloren, Wechsel wählen, Laufen, Nachrücken);
##  - 0x5AE890: kein Eintrag der Liste +0x7C näher als 2 m (d² < 4) an der eigenen Lage – Liste = eigene Leute [P];
##  - Ziel ist der vom Spieler gesteuerte Mensch (0x5AC4C0 == Spiel+0x18 → +0x1F8);
##  - 0x552190: Strahl von eigener Lage + 0,5 m waagrecht zum Ziel + 0,15 m hoch zum Zielpunkt (+0x260 = Kopf [P]) über
##    0x6F7C90(…, 3) – Wurf nur bei Ergebnis 0 (= frei [P]). Die alte Nachbaubedingung „Ziel ≥ 2 s unsichtbar“ [E] entfällt.
## Takt: höchstens alle 0,5 s geprüft [E] (ein Strahl, keine Pro-Bild-Kosten).
## 0.12.9: Die Regeln oben gehören zu 0x552200 = „darf sich hinlegen“ (Haltungswahl 0x552970), NICHT zum Granatwurf.
## Granatentscheidung = Gehirn-vtable +0x110 → 0x5584B0 [B]: Granate vorhanden, nicht liegend, Zeitgeber (+0x1AC) ≥ 10 s
## und ≥ 40 s / N (N = bekannte Feinde); Kandidat = Feind, dessen Vorhaltepunkt (Lage + v·t, t = d·1,15/Wurftempo)
## 10–50 m entfernt ist; mehrere → Schwerpunkt, fernster Ausreißer > 10 m wird gestrichen. Kein Zufall, keine Deckungs-,
## Sicht-, Schwierigkeits- oder KI-Modus-Prüfung. Kein Kandidat → Zeitgeber 0. Rückgabe INF = kein Wurf.
## [P] Zeitgeber zählt nur im Kampftakt; „bekannt“ = Wahrnehmung 1,0. Würfe über die Wurfweite des Nachbaus scheitern [E].
# shortcut: Wurfweite des Nachbaus ≈ 33 m (throw_speed 18), Kandidaten bei 33–50 m werfen zu kurz – nachziehen,
# wenn die Original-Wurfbahn (Tempo/Winkel) dekodiert ist.
var _gren_ms := 0.0


func _orig_grenade_target(delta: float) -> Vector3:
	_gren_ms += delta * 1000.0
	var gw: Weapon = soldier.weapons[WeaponData.Slot.GRENADE] if soldier.weapons.size() > WeaponData.Slot.GRENADE else null
	if gw == null or gw.total_ammo() <= 0 or soldier.stance == Soldier.Stance.PRONE or _gren_ms < 10000.0:
		return Vector3.INF
	var known: Array = perception.awareness.keys().filter(func(e): return is_instance_valid(e) and e.alive \
		and perception.awareness[e] >= 1.0)
	if known.is_empty():
		_gren_ms = 0.0
		return Vector3.INF
	if _gren_ms < 40000.0 / known.size():
		return Vector3.INF
	var me := soldier.global_position
	var cand: Array[Vector3] = []
	for e: Soldier in known:
		var p: Vector3 = perception.last_known.get(e, e.global_position)
		var pred := p + e.velocity * (me.distance_to(p) * 1.15 / maxf(gw.data.throw_speed, 1.0))
		var d2 := me.distance_squared_to(pred)
		if d2 >= 100.0 and d2 <= 2500.0:
			cand.append(pred)
	while cand.size() > 1:
		var c := Vector3.ZERO
		for p in cand:
			c += p / cand.size()
		var far := 0
		for i in cand.size():
			if cand[i].distance_squared_to(c) > cand[far].distance_squared_to(c):
				far = i
		if cand[far].distance_squared_to(c) <= 100.0:
			return c
		cand.remove_at(far)
	if cand.is_empty():
		_gren_ms = 0.0
		_gren_block("kein_kandidat")
		return Vector3.INF
	return cand[0]


## Messung: Gründe, aus denen der Wurf ausbleibt (Test/Sonde)
var gren_blocks := {}


func _gren_block(why: String) -> bool:
	gren_blocks[why] = int(gren_blocks.get(why, 0)) + 1
	return false


## „Darf sich hinlegen“ 0x552200 [B, G-18 0.13]: ≥ 20 m, |Δy|/d ≤ sin 10°, Waffe in der Hand, Waffenart nicht 0/2/6/7/9
## (Tabelle 0x5525DC), kein Akteur in der Nähe (0x5AE890; Nachbau: eigene Leute < 2 m [P]), im Freien (eigener Sektor =
## Primärsektor; Nachbau `outdoors` [E]), freier Strahl ab 0,5 m voraus, +0,15 m. Keine Bedingung „Ziel = Spielerfigur“
## (0.12.10 hatte den Sektorvergleich so gedeutet; mit `--orig_fight=0` gilt dieser Stand weiter).
const PRONE_KIND_OK := [false, true, false, true, true, true, false, false, true, false]   ## 0x5525DC, Arten > 9 erlaubt


static func prone_kind_ok(kind: int) -> bool:
	return kind > 9 or (kind >= 0 and PRONE_KIND_OK[kind])


func prone_allowed(tpos: Vector3) -> bool:
	var me := soldier.global_position
	var d := me.distance_to(tpos)
	if d < 20.0 or absf(tpos.y - me.y) > 0.173648 * d:
		return false
	if orig_fight_on():
		var w := soldier.current_weapon()
		if w == null or not prone_kind_ok(OrigFight.weapon_kind(w)) or not outdoors():
			return false
	elif not (is_instance_valid(target) and target.is_player_controlled):
		return false
	if not _friends_near(me, 2.0).is_empty():
		return false
	var flat := Vector3(tpos.x - me.x, 0.0, tpos.z - me.z).normalized()
	var q := PhysicsRayQueryParameters3D.create(me + flat * 0.5 + Vector3.UP * 0.15, tpos + Vector3.UP * 1.6, 1)
	return soldier.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _friends_near(p: Vector3, r: float) -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group("soldiers"):
		var s := n as Soldier
		if s and s != soldier and s.alive and s.team == soldier.team and s.global_position.distance_squared_to(p) < r * r:
			out.append(s)
	return out


## AP-3: ein Schritt des Kampfautomaten 0x549AE0; Zustand 12 abgelaufen („Suche beendet“) → Ruhezustand.
## 0.13: Feind in Sicht → Gefecht OrigFight (0x548840: Wache/Angriff); endet es ohne Feind in Sicht, sucht der Automat
## 0x549AE0 ab der letzten Zielposition (start_search). `--orig_fight=0` = Stand 0.12.10 (nur 0x549AE0).
func _orig_fsm_tick(delta: float) -> void:
	if orig_fight_on() and (orig_fight != null or perception.best_target() != null):
		if orig_fight == null:
			orig_fight = OrigFight.new(self)
			orig_fight.start()
		if orig_fight.tick(delta):
			return
		var lp := orig_fight.target_pos
		orig_fight = null
		orig_fsm = OrigCombatFsm.new(self)
		orig_fsm.start_search(lp if lp.is_finite() else soldier.global_position)
	if orig_fsm == null:
		orig_fsm = OrigCombatFsm.new(self)
		orig_fsm.start(target if is_instance_valid(target) and target.alive else null)
		if not (is_instance_valid(target) and target.alive):
			orig_fsm.start_search(investigate_pos if investigate_pos != Vector3.ZERO else soldier.global_position)
	if not orig_fsm.tick(delta):
		orig_fsm = null
		target = null
		set_state(_calm_state())


## R-6 [B] 0x549AE0: Suchpunkt → 15–25 s → Heimweg → 2–5 s Ruhe → Ende (OnAlarmDone), dieselben Zustände 15/14/2/13/12 wie
## nach einem Kampf (OrigCombatFsm). Ohne gemerkten Ort 5 s statt 15–25 s.
func _search_orig(delta: float) -> void:
	var t := perception.best_target()
	if t:
		target = t
		_stimulus = AL_SEE
		set_state(State.COMBAT)
		return
	if orig_fsm == null:
		var p := Vector3.INF
		if investigate_pos != Vector3.ZERO:
			p = reachable_point(_leash_clamp(investigate_pos))
			if not p.is_finite():
				p = soldier.global_position
		orig_fsm = OrigCombatFsm.new(self)
		orig_fsm.start_search(p)
	soldier.aiming = orig_fsm.state in [OrigCombatFsm.S_SEARCH, OrigCombatFsm.S_SEARCH_ARRIVED]
	if not orig_fsm.tick(delta):
		set_state(_calm_state())


func _search(delta: float) -> void:
	if _r6():
		_search_orig(delta)
		return
	soldier.stance_request = Soldier.Stance.STAND
	soldier.aiming = true
	search_time += delta
	if not has_move_target() or arrived(1.5):
		_look_timer += delta
		soldier.look_yaw += delta * 1.5
		if _look_timer > 3.0:
			_look_timer = 0.0
			# zufälliger Punkt um die letzte bekannte Position (HUMAN_MoveRandomRadius)
			var p := investigate_pos + Vector3(randf_range(-10, 10), 0, randf_range(-10, 10))
			if b044_fix():
				p = _search_point()
				if p.is_finite():
					move_to(p, Soldier.MoveMode.WALK)
			else:
				move_to(_leash_clamp(p), Soldier.MoveMode.WALK)
	# Suchdauer [E]: defensiv 20–30 s, Zombie 7–12 s, sonst 40 s. Die Zahlen gleichen KI +0x194 (rand·10 + 20 bzw. rand·5 + 7),
	# das ist im Original aber der Postenradius in Metern, keine Zeit (docs/GAP_MISSIONEN_KI.md §5.1); Suchende im Original
	# offen (Aufgabenende der Gegner-KI, Taktende 0x548259, nicht dekodiert). Wert bleibt.
	if _search_limit < 0.0:
		if _orig_rules() and zombie_mode:
			_search_limit = randf_range(7.0, 12.0)
		else:
			_search_limit = randf_range(20.0, 30.0) if leash_radius() != INF else 40.0
	if _state_time > _search_limit:
		_search_limit = -1.0
		search_time = 0.0
		set_state(_calm_state())


## B-044: Korrekturen gegen Stillstand (nur Originalmissionen offline; `--b044=0` = Stand davor, Messvergleich).
static func b044_switch() -> bool:
	return String(Game.cli.get("b044", "1")) != "0"


## AF1-Verteidiger (0.10.3): Zombie (0x400) kämpft/sucht selbst, sobald er im Kampf bzw. in der Suche danach ist.
func _zombie_fights() -> bool:
	return zombie_mode and (state == State.COMBAT or state == State.SEARCH) and hear_alarm_fix() and not _r7()


## AF1-Verteidiger (0.10.3): gehörter Schuss bleibt Alarm (Suche) statt „Untersucht“; `--af1def=0` = Stand davor.
func hear_alarm_fix() -> bool:
	return _orig_rules() and String(Game.cli.get("af1def", "1")) != "0"


func b044_fix() -> bool:
	return _orig_rules() and b044_switch()


## Punkt aufs Navigationsnetz holen und nur zurückgeben, wenn ein Weg von hier aus hinführt (Pfadende < 2,5 m), sonst INF.
## Netz noch nicht fertig: Punkt unverändert.
func reachable_point(p: Vector3) -> Vector3:
	var map := agent.get_navigation_map()
	if not map.is_valid() or NavigationServer3D.map_get_iteration_id(map) == 0:
		return p
	var q := NavigationServer3D.map_get_closest_point(map, p)
	if Vector2(q.x - p.x, q.z - p.z).length() > 4.0:
		return Vector3.INF
	var path := AIBrain.nav_path(map, soldier.global_position, q)   # B-010c
	if path.is_empty() or path[path.size() - 1].distance_to(q) > 2.5:
		return Vector3.INF
	return q


## Flucht (Panik 0x4000002): statt eines festen Punkts 25 m vom Feind weg (lag oft hinter Mauern/außerhalb des Netzes →
## Soldat lief auf der Stelle) den ersten erreichbaren Punkt im Fächer ±90° um die Fluchtrichtung, 25 bzw. 15 m [E].
func _flee_point(away: Vector3) -> Vector3:
	if away.length() < 0.1:
		away = -soldier.aim_direction()
		away.y = 0.0
	for r: float in [25.0, 15.0, 8.0]:
		for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.57, -1.57, 2.2, -2.2]:
			var p := reachable_point(soldier.global_position + away.normalized().rotated(Vector3.UP, a) * r)
			if not p.is_finite() or distance_to(p) <= 4.0:
				continue
			var bad := false
			for q in _flee_bad:
				if (q as Vector3).distance_to(p) < 6.0:
					bad = true
					break
			if not bad:
				return p
	_flee_bad.clear()     # alles versucht: von vorn
	return Vector3.INF


var _flee_goal := Vector3.INF
var _flee_bad: Array = []

## DH2-FLEE1 [B] 0x54B8F0: Fluchtetappe nur vor gesehenem Feind, ohne Neuentscheidung bis zur Ankunft, danach 6 s warten
## (Feind < 20 m → sofort weiter). Ohne gesehenen Feind bleibt die Figur, wo sie ist.
const FLEE_WAIT := 6.0
const FLEE_NEAR := 20.0
const FLEE_DIST := 40.0
var _panic := false
var _flee_wait := 0.0


## `--flee1=0` = Stand davor (nur Vergleichsläufe)
static func flee1_on() -> bool:
	return String(Game.cli.get("flee1", "1")) != "0"


func _flee1() -> bool:
	return _orig_rules() and flee1_on()


## Panik [B] 0x5487DF/0x54867C: ab Moral < 20 (nicht bei Grundmoral ≥ 90) oder ohne Schusswaffe, bis Moral > 40 mit Waffe
func _in_panic() -> bool:
	var trigger := (morale < 20.0 and morale_initial < 90.0) or not has_gun()
	_panic = trigger or (_panic and _flee1() and morale <= 40.0)
	return _panic


func _flee_running() -> bool:
	return _flee_goal.is_finite() and _move_target.is_finite() and _move_target.distance_to(_flee_goal) < 0.5 and not arrived(1.5)


## true = Panik bestimmt diesen Takt (Flucht, Warten, Ergeben), false = normal kämpfen/suchen
func _flee_tick(delta: float) -> bool:
	var t := perception.best_target()
	var lost := t == null and not (is_instance_valid(target) and target.alive)
	if not _in_panic() or (has_gun() and morale_initial >= 75.0) or (lost and not _flee_running()):
		if _flee_goal.is_finite() or _flee_wait > 0.0:
			_flee_goal = Vector3.INF
			_flee_wait = 0.0
			stop_moving()
		return false
	cease_fire()
	orig_fsm = null
	orig_fight = null
	if _surrender_delay >= 0.0 or _flee_running():
		return true
	if _flee_goal.is_finite():
		if distance_to(_flee_goal) > 3.0:      # abgebrochener Weg (Nachbau-Kollision): Knoten künftig meiden [E]
			_flee_bad.append(_flee_goal)
			if _flee_bad.size() > 8:
				_flee_bad.pop_front()
		_flee_goal = Vector3.INF
		_flee_wait = FLEE_WAIT
	stop_moving()
	var d := distance_to(t.global_position) if t else INF
	var again := _flee_wait > 0.0
	_flee_wait = maxf(_flee_wait - delta, 0.0)
	if t == null or (again and d >= FLEE_NEAR) or (not again and d < SURRENDER_DIST):   # < 15 m: _check_surrender
		return true
	target = t
	var path := _flee_path()
	if path.is_empty():
		_begin_surrender(t)      # kein Weg → ergeben (0x54BCFC) [B]
		return true
	_flee_goal = path[path.size() - 1]
	soldier.stance_request = Soldier.Stance.STAND
	move_to(_flee_goal, Soldier.MoveMode.RUN)
	if path.size() > 1:
		_walk_queue = path          # genau diesen Weg laufen, nicht den kürzesten (der am Feind vorbeiführen kann)
		agent.target_position = path[0]
	return true


## Gewehr leer (FLEE1) [E, Original offen]: bei Feindsicht Munition vom nächsten Toten holen, sonst in Deckung ducken.
## Ohne Feindsicht übernimmt danach wieder die Suche. false = normal kämpfen/suchen.
const EMPTY_REACH := 30.0
const EMPTY_WAIT := 4.0
var _empty_goal := Vector3.INF
var _empty_wait := 0.0
var _empty_corpse: Soldier


func _empty_tick(delta: float) -> bool:
	_empty_wait = maxf(_empty_wait - delta, 0.0)
	var moving := _empty_goal.is_finite() and has_move_target() and not arrived(1.2)
	if is_armed() or not has_gun() or (perception.best_target() == null and not moving and _empty_wait <= 0.0):
		_empty_goal = Vector3.INF
		_empty_corpse = null
		return false
	cease_fire()
	orig_fsm = null
	orig_fight = null
	if moving:
		return true
	stop_moving()
	if is_instance_valid(_empty_corpse) and distance_to(_empty_corpse.global_position) < 2.5 and _take_ammo(_empty_corpse):
		return true
	_empty_corpse = null
	soldier.stance_request = Soldier.Stance.CROUCH
	if _empty_wait > 0.0 or stationary:
		return true
	_empty_wait = EMPTY_WAIT
	_empty_goal = Vector3.INF
	var best := EMPTY_REACH
	for n in get_tree().get_nodes_in_group("corpses"):
		var c := n as Soldier
		if c == null or distance_to(c.global_position) >= best or not _empty_ok(c.global_position) or not _take_ammo(c, true):
			continue
		var p := reachable_point(c.global_position)
		if p.is_finite():
			best = distance_to(c.global_position)
			_empty_corpse = c
			_empty_goal = p
	if _empty_corpse == null and perception.best_target():
		var cover := find_cover(perception.best_target().eye_position(), EMPTY_REACH)
		if cover.is_finite() and _empty_ok(cover):
			_empty_goal = reachable_point(cover)
		elif distance_to(home_pos) > 3.0:
			_empty_goal = reachable_point(home_pos)      # keine Deckung: zurück zum Posten
	if _empty_goal.is_finite():
		soldier.stance_request = Soldier.Stance.STAND
		move_to(_empty_goal, Soldier.MoveMode.RUN)
	return true


## Im Postengebiet oder näher am Posten als jetzt – so läuft niemand weg
func _empty_ok(p: Vector3) -> bool:
	return _in_leash(p) or p.distance_to(home_pos) < distance_to(home_pos)


## Nur Munition: Dokumente/Schlüssel (`orig_loot`) bleiben für den Spieler an der Leiche. probe = nur prüfen.
func _take_ammo(c: Soldier, probe := false) -> bool:
	for cw: Weapon in c.weapons:
		if cw == null or cw.total_ammo() <= 0 or cw.data.action in [WeaponData.Action.MELEE, WeaponData.Action.THROWN]:
			continue
		for w: Weapon in soldier.weapons:
			if w and w.data.caliber == cw.data.caliber:
				if probe:
					return true
				var left := cw.total_ammo() - w.add_ammo(cw.total_ammo())
				cw.in_mag = mini(cw.in_mag, left)
				cw.reserve = left - cw.in_mag
				return true
	return false


## Fluchtweg 0x521480 [B]: A* im Fußwegenetz ab dem nächsten Knoten (≤ 5 m), Schätzwert 40/Abstand − 1 zum ungünstigsten
## gesehenen Feind, Knoten ≤ 2 m am Feind gesperrt; Ziel = erster gefundener Nachbarknoten ≥ 40 m von allen (nie der
## Startknoten). [] = kein Weg. Ohne Netz der alte Fächer, Stellungsposten können nicht weg [E].
# shortcut: nur Grundkanten, keine Skriptkanten (CheckpointJoin) – nachziehen, wenn eine Flucht daran scheitert.
func _flee_path() -> Array:
	if stationary:
		return []
	var net := OrigCombatFsm.walk_net(self)
	if net == null:
		var away := soldier.global_position - target.global_position
		away.y = 0.0
		var fp := _flee_point(away.normalized())
		return [fp] if fp.is_finite() else []
	var seen := perception.visible_now.keys().filter(func(e): return is_instance_valid(e) and e.alive \
		and perception.visible_now[e] and perception.awareness.get(e, 0.0) >= 1.0)
	var fear := func(k: int) -> float:
		var near := INF
		for e: Soldier in seen:
			near = minf(near, (net.base_pos[k] as Vector3).distance_to(e.global_position))
		return INF if near <= 2.0 else maxf(FLEE_DIST / near - 1.0, 0.0)
	var start := net.nearest_node(soldier.global_position, WALK_SNAP)
	if start < 0:
		return []
	var h := {start: fear.call(start)}
	if h[start] == INF:
		return []
	var g := {start: 0.0}
	var prev := {}
	var open: Array = [start]
	while not open.is_empty():
		var bi := 0
		for i in open.size():
			if g[open[i]] + h[open[i]] < g[open[bi]] + h[open[bi]]:
				bi = i
		var k: int = open.pop_at(bi)
		var links: Array = net.base_adj[k].duplicate()
		links.reverse()             # Original prüft die Verbindungen von hinten
		for j: int in links:
			if j < 0 or j >= net.base_pos.size() or int(net.base_flags[j]) & 0x100:    # gesperrt [B] 0x57BA7F
				continue
			if not h.has(j):
				h[j] = fear.call(j)
			var ng: float = g[k] + (net.base_pos[k] as Vector3).distance_to(net.base_pos[j])
			if h[j] == INF or ng >= g.get(j, INF):
				continue
			g[j] = ng
			prev[j] = k
			var p: Vector3 = net.base_pos[j]
			if h[j] < 1.0 / 256.0 and not _flee_bad.any(func(q): return p.distance_to(q) < 1.0):
				var path: Array = []
				var c := j
				while c != start:
					path.push_front(net.base_pos[c])
					c = prev[c]
				return path
			if not open.has(j):
				open.append(j)
	return []


## Suche (Zustand „Sucht“): Zufallspunkt um den Suchort; nur erreichbare Punkte, die nicht schon hier liegen (vorher lag der
## an die Leine geklemmte Punkt oft auf der eigenen Stelle bzw. hinter einer Netzinsel → Soldat stand 15–40 s). Sonst
## Zufallspunkt im Leinengebiet um den Posten (wie 0x557D10 „Wegpunkt im Leinengebiet“ [B Ablauf, E Auswahl]).
func _search_point() -> Vector3:
	# SP-KI: Suchpunkte = Fußwegenetz-Knoten ≤ 10 m um den Suchort und in der Leine (Wegpunktsuche 0x557D10 [B Ablauf],
	# Auswahl zufällig [E]); ohne Netz wie bisher Navmesh-Stichproben.
	if walk_route_enabled():
		var net := OrigCombatFsm.walk_net(self)
		if net:
			var cand: Array = []
			for k in net.base_pos.size():
				var q: Vector3 = net.base_pos[k]
				if Vector2(q.x - investigate_pos.x, q.z - investigate_pos.z).length() <= 10.0 and _in_leash(q) \
						and distance_to(q) > 2.5 and absf(q.y - investigate_pos.y) < 4.0:
					cand.append(q)
			cand.shuffle()
			for q in cand.slice(0, 4):
				var rp := reachable_point(q)
				if rp.is_finite():
					return rp
	for k in 9:
		var c := investigate_pos if k < 4 or (k < 6 and _free_search()) else (home_pos if k < 6 else soldier.global_position)
		var rad := 10.0 if k < 4 else (minf(leash_radius(), 15.0) if k < 6 else 6.0)
		var p := reachable_point(_leash_clamp(c + Vector3(randf_range(-rad, rad), 0, randf_range(-rad, rad))))
		if p.is_finite() and distance_to(p) > 2.5:
			return p
	return Vector3.INF


## Alarm/Geräusch: zum (an die Leine geklemmten) Ort rennen. B-044: ohne Weg dorthin (Netzinsel, Leuchtturmspitze …) nicht
## loslaufen – die Suche wählt dann erreichbare Punkte (_search_point) [E].
func _alarm_move(p: Vector3) -> void:
	if _r6():
		orig_fsm = null      # neue Suche ab investigate_pos (_search_orig), im Gehen (0x4010 [B])
		return
	if b044_fix():
		var rp := reachable_point(p)
		if not rp.is_finite():
			stop_moving()
			return
		p = rp
	move_to(p, Soldier.MoveMode.RUN)


func _calm_state() -> int:
	return State.PATROL if patrol_points.size() > 1 else State.GUARD


func _crouch_has_los(threat_eye: Vector3) -> bool:
	var from := soldier.global_position + Vector3.UP * 1.05
	var q := PhysicsRayQueryParameters3D.create(from, threat_eye, 1)
	return soldier.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# --- Reaktionen --------------------------------------------------------------

## HIT1/HIT2 [B]: alle Alarmsetzer (Sicht 0x5900E0, Geräusch 0x5902D0, Treffer 0x590400, 0x590170, 0x590250, 0x590380) setzen den
## Alarmort (+0x140) nur zusammen mit dem Alarm-Kennzeichen, also bei neuem Alarm erlaubter Art
func _alarm_pos_once() -> bool:
	return _orig_rules() and hit1_on()


## Alarmreiz an das Originalskript: OnAlarm nur, wenn die Art per SetAlarmType erlaubt ist; _GetAlarmType
## liefert danach diese Art, HUMAN_MoveToAlarm läuft zum Ort des Reizes.
func _script_alarm(type: int, pos: Vector3) -> void:
	if surrendered or captured:
		return
	if not _alarm_pos_once():
		alarm_pos = pos
	if not script_alarm_enabled or not (events_enabled or _hit_alarm(type)) or (alarm_mask & type) == 0:
		return
	_script_alarm_t = SCRIPT_ALARM_HOLD
	if _alarm_notified:
		return
	alarm_pos = pos
	last_alarm_type = type
	_alarm_notified = true
	if Game.cli.has("debug_alarm"):
		print("ALARM %s Art %d bei %s" % [soldier.name, type, pos])
		print_stack()
	_notify_script("ONALARM")


func _on_detected(t: Soldier) -> void:
	if not soldier.alive or surrendered or captured:
		return
	if suspended:
		if stimuli_registered and arc1_on():
			target = t
		_suspended_stimulus(AL_SEE, t.global_position)
		return
	if _unregistered():
		return
	if script_control:
		# Zombie-Modus: das Skript entscheidet (OnAlarm), die KI greift nicht selbst ein
		target = t
		_script_alarm(AL_SEE, t.global_position)
		if _r7() or not (zombie_mode and hear_alarm_fix()):
			return
		# AF1-Verteidiger (0.10.3): Modus 0x400 ist im Original ein KI-Modus mit eigener Leine min(Sicht/3; 25) m und
		# Suchzeit 7–12 s (0x547BF0 [B]) – also mit Kampf/Suche. Skriptkommentar af1_09.scr Z. 79 zum Zombie-Aufruf:
		# „sollte Defensive sein, darf sich aber nicht bewegen“ [B]. Gesehener Feind/Treffer → eigener Kampf in der
		# kleinen Leine; Bewegungen im Ruhezustand bleiben beim Skript.
		_stimulus = AL_SEE
		if state != State.COMBAT:
			set_state(State.COMBAT)
			alert_level = 1.0
			_shout(t.global_position)
		return
	# ARC-7/NO2-4 [B] 0x5900E0: gesperrte Alarmart Sicht → kein OnAlarm, keine Übergabe an die KI, also kein Kampf
	if _orig_rules() and no2a_on() and (alarm_mask & AL_SEE) == 0 and state != State.COMBAT:
		return
	target = t
	_stimulus = AL_SEE
	if state != State.COMBAT:
		set_state(State.COMBAT)
		alert_level = 1.0
		if not (_orig_rules() and no2a_on()):      # ARC-2/NO2-3: Originalmissionen behalten die Skriptsicht (keine eigene Anhebung)
			perception.sight_range = maxf(_base_sight, 120.0)
		_shout(t.global_position)


func _on_suspicious(pos: Vector3) -> void:
	if state == State.COMBAT or not soldier.alive or suspended or script_control:
		return
	# af1_finale2 [P]: Skriptweg mit SetAlarmType(1023, false) (AFRICA1-Verstärkung af1_posily_NN.scr „all off“ bis zur
	# Stellung) – Geräusche lenken nicht ab; vorher → Untersuchen/Suche → zurück zum Spawnposten, Wellen kamen nie an
	if _script_deaf(0):
		return
	# AF1-Verteidiger (0.10.3): Perception._on_noise sendet nach `heard` noch `suspicious` – das stufte den eben über
	# _on_heard alarmierten Soldaten (Suche, rennt zum Schuss) jedes Mal auf „Untersucht“ zurück und setzte dessen
	# 1,2-s-Hinsehphase neu: unter Dauerfeuer blieb er stehen. Original 0x5A5430 [B]: ein Geräusch erzeugt genau einen
	# Alarmeintrag je (Art, Quelle) in der Liste +0x2AC, wiederholte Reize frischen nur Ort/Zeit auf (kein Herabstufen).
	if state == State.SEARCH and hear_alarm_fix():
		return
	investigate_pos = pos
	alert_level = maxf(alert_level, 0.4)
	if state != State.INVESTIGATE:
		set_state(State.INVESTIGATE)


## Geräuschart -> Original-Alarmart (Zuordnung nach den Kommentar-Bezeichnungen; „alert“ = Zuruf eines
## Kameraden mit Feindsicht -> 32 und Schüsse unter 15 m -> 1 sind ANNAHMEN)
func _alarm_type_of(kind: StringName, pos: Vector3, source: Node) -> int:
	match kind:
		&"gunshot", &"impact":
			if source is Soldier and (source as Soldier).team == soldier.team:
				return 0
			return AL_NEAR_SHOT if distance_to(pos) < 15.0 else AL_SHOT
		&"explosion":
			return AL_EXPLOSION
		&"step", &"climb", &"engine":
			return AL_STEPS
		&"door", &"voice", &"melee", &"bark":
			return AL_SOUND
		&"alert":
			return AL_SEE
	return 0


func _on_heard(pos: Vector3, kind: StringName, source: Node) -> void:
	if not soldier.alive or state == State.COMBAT or surrendered or captured:
		return
	var at := _alarm_type_of(kind, pos, source)
	if suspended:
		if at != 0 and (at != AL_STEPS or (source is Soldier and (source as Soldier).team != soldier.team)):
			_suspended_stimulus(at, pos)
		return
	if _script_deaf(at) or _unregistered():
		return      # af1_finale2: Alarmart gesperrt, Skriptweg läuft (s. _script_deaf; Art 0 = eigene Schüsse → nur bei Maske 0)
	if at != 0 and (at != AL_STEPS or (source is Soldier and (source as Soldier).team != soldier.team)):
		_stimulus = at
		if script_control:
			investigate_pos = pos
			_script_alarm(at, pos)
		else:
			if not _alarm_pos_once():
				alarm_pos = pos
			# AF1-Verteidiger (0.10.3): OnAlarm hängt im Original nicht am KI-Modus – die Alarmsetzer des Gehirns
			# (0x5902D0 Geräusch 2/4/8/16, 0x5900E0 Art 1; docs/status/b036b.md) melden jedem Akteur mit erlaubter Art.
			# Vorher bekamen Defensive/Aggressive nur beim Kampfeintritt (Sicht) ein OnAlarm; AF1-Skripte setzen dort
			# Sichtweite 300, rennen zum Alarmpunkt (af1_01 „AF1_01_alert“) und drehen sich zum Spieler.
			if hear_alarm_fix():
				_script_alarm(at, pos)
	if script_control:
		return
	if kind == &"alert":
		# Kamerad meldet Feindkontakt: dorthin, kampfbereit
		investigate_pos = pos
		alert_level = 1.0
		set_state(State.SEARCH)
		_alarm_move(_leash_clamp(pos))
	elif kind == &"gunshot" or kind == &"explosion" or kind == &"impact":
		alert_level = 1.0
		if hear_alarm_fix() and state == State.SEARCH:
			# 0x5A5430 [B]: derselbe Reiz frischt den Alarmeintrag auf (Ort, timeGetTime) → Suchzeit neu [P], kein neuer
			# Weg je Schuss (vorher alle 0,1–0,3 s neu geplant); neuer Weg nur bei deutlich anderem Ort oder ohne Ziel.
			_state_time = 0.0
			var near := investigate_pos.distance_to(pos) < 5.0
			if near and _r6() and orig_fsm != null and orig_fsm.state == OrigCombatFsm.S_LOST:
				orig_fsm.timer_ms = orig_fsm._rand_ms(OrigCombatFsm.LOST_MS)
				return
			if near and has_move_target() and not (_r6() and orig_fsm != null and orig_fsm.state == OrigCombatFsm.S_HOME):
				return
		investigate_pos = pos
		set_state(State.SEARCH)
		_alarm_move(_leash_clamp(pos))


## af1_finale2 [P]: Skriptweg (HUMAN_Move, KI ruhig) mit per SetAlarmType gesperrter Alarmart (0 = alle gesperrt) –
## Geräusch/Leiche/Zuruf lenken nicht ab. AFRICA1-Verstärkung af1_posily_NN.scr läuft mit SetAlarmType(1023, false)
## („all off“) zur Stellung und schaltet erst dort 511 ein; vorher → Untersuchen/Suche → zurück zum Spawnposten.
## Gesehene Feinde (_on_detected) und Treffer wirken weiter.
func _script_deaf(type: int) -> bool:
	if not script_move_active() or runtime == null:
		return false
	if _script_prio and has_move_target():
		return true     # Alarm-Skriptweg [E]: der Weg, der Kampf/Suche beendet hat, läuft bis zur Ankunft (nur Sicht/Treffer)
	return alarm_mask == 0 if type == 0 else (alarm_mask & type) == 0


func _on_corpse(c: Soldier) -> void:
	if not suspended and not _unregistered():
		_add_morale(-5.0)       # 0x20000004 (0x5A5322 → 0x5483B1) [B]: jede Leiche einmal, gleich welcher Seite
	if c.team != soldier.team:
		return                  # Alarm nur bei eigener Seite (0x549575 [B])
	if surrendered or captured:
		return
	if _script_deaf(AL_CORPSE):
		return
	if suspended:
		_suspended_stimulus(AL_CORPSE, c.global_position)
		return
	if _unregistered():
		return
	_stimulus = AL_CORPSE
	if script_control:
		_script_alarm(AL_CORPSE, c.global_position)
		return
	if not (_alarm_notified and _alarm_pos_once()):
		alarm_pos = c.global_position
	if state == State.COMBAT:
		return
	var killer := _killer_of(c)
	if killer != null and state in [State.GUARD, State.PATROL]:
		_fight_killer(killer)
		return
	_corpse_to_check = c
	investigate_pos = c.global_position
	alert_level = 1.0
	set_state(State.INVESTIGATE)


## HIT1: Der Tote merkt sich seinen Schützen (Eintrag 0x10000016, 0x574B24, Wert 50000 [B]; als ms Lebensdauer [P]). Eine ruhige
## Figur, die die Leiche sieht oder den Todesschrei hört, liest ihn aus (0x5AE270 aus 0x549360/0x54CBB0) [B]. Sonst null.
func _killer_of(c: Soldier) -> Soldier:
	if not (hit1_on() and _orig_rules()) or not is_instance_valid(c.last_attacker):
		return null
	var k := c.last_attacker as Soldier
	if k == null or not k.alive or k.team == soldier.team \
			or Time.get_ticks_msec() - int(c.get_meta("_death_ms", -100000)) > 50000:
		return null
	return k


## HIT1 [B] 0x582890: neuer Kampfauftrag mit Zustand 4 (Anvisieren) auf den Schützen an seiner jetzigen Lage
func _fight_killer(k: Soldier) -> void:
	target = k
	perception.last_known[k] = k.global_position
	alert_level = 1.0
	set_state(State.COMBAT)
	orig_fsm = OrigCombatFsm.new(self)
	orig_fsm.start(k)
	orig_fsm._enter(OrigCombatFsm.S_AIM)


## HIT1 [B] 0x57488A: Treffer in Zone 3 (Armgelenk m) schlägt einer Figur mit eigener KI (nicht Skriptführung) mit 1/20 die
## Feuerwaffe aus der Hand; nicht im Fahrzeug/an der Stellung
func _maybe_drop_weapon(zone: StringName) -> void:
	if zone != &"arm" or not (hit1_on() and _orig_rules()) or soldier.team != Soldier.TEAM_AXIS or suspended or script_control \
			or soldier.vehicle != null or is_instance_valid(soldier.mounted) \
			or Time.get_ticks_msec() - int(soldier.get_meta("_rd_hit_ms", -100000)) > 100:
		return
	var hit: Array = soldier.get_meta("_rd_hit", [])
	var w := soldier.current_weapon()
	if hit.size() < 2 or String(hit[1]) != "m" or w == null \
			or w.data.action in [WeaponData.Action.MELEE, WeaponData.Action.THROWN] or randi() % 20 != 0:
		return
	if FieldInventory.drop(soldier, "hands", FieldInventory.weapon_item(w, soldier.team)) == "" and is_armed():
		_switch_to_any_loaded()


func _on_damaged(_amount: float, zone: StringName) -> void:
	if not soldier.alive:
		return
	if soldier.health > 0.0 and not surrendered and not captured:
		_maybe_drop_weapon(zone)
	if not suspended:
		_add_morale(-15.0)      # 0x40000015 (0x54846C) [B]
	var a := soldier.last_attacker as Soldier
	if surrendered and not captured:
		# Original: Beschuss eines Ergebenen (Ereignis 0x40000010/15) -> Flucht bzw. Gegenwehr [P 0x54B820]
		_end_surrender(a)
		return
	if captured:
		return
	# Original 0x5484B0: aggressiv (0x100) und Gesundheit < 50 % (0x5A5FF0 = Gesundheit·100/Höchstwert) → defensiv (0x200) [B]
	if ai_mode == Mode.AGGRESSIVE and runtime != null and not Net.is_online \
			and soldier.health * 100.0 / maxf(soldier.max_health, 0.001) < 50.0:
		ai_mode = Mode.DEFENSIVE
	if a and is_instance_valid(a):
		var same := a.team == soldier.team
		_stimulus = AL_FRIENDLY if same else AL_HURT
		if suspended and (not script_control or _r7()) and arc1_on():
			_suspended_stimulus(_stimulus, a.global_position)   # ARC-4
			return
		if script_control:
			_script_alarm(_stimulus, a.global_position)
		if same:
			return
		perception.awareness[a] = 1.0
		perception.last_known[a] = a.global_position
		if script_control and (not zombie_mode or _r7()) and hit1_on() and _orig_rules():
			if not suspended or stimuli_registered:
				target = a
			return      # HIT1: nur Alarmart 0x40, nicht zusätzlich als Sichtung (AL_SEE)
		_on_detected(a)
		# K11 (B-048, 0.10.1) [P]: Treffer → Alarm → Automat ab Zustand 0 neu (4/5), wenn er gerade heimkehrt/ruht/sucht
		if orig_fsm != null and _orig_rules():
			orig_fsm.on_hit(a)


func _on_alarm(pos: Vector3, _by: Node) -> void:
	if not soldier.alive or state == State.COMBAT or surrendered or captured:
		return
	if script_control:
		_script_alarm(AL_SHOT, pos)
		_notify_script("ONGLOBALALARM")
		return
	_notify_script("ONGLOBALALARM")
	if _script_deaf(AL_SHOT):
		return
	# Original: OnAlarm -> Sichtweite 300, rennen
	alert_level = 1.0
	if not (_orig_rules() and no2a_on()):      # ARC-2/NO2-3
		perception.sight_range = maxf(_base_sight, 150.0)
	investigate_pos = pos
	set_state(State.SEARCH)
	_alarm_move(_leash_clamp(pos + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))))


## K-3: Rufe 119/120/123 zuschalten: --enemy_calls=old (Standard aus). Zeitpunkte [E]: im Original kein fest kodierter
## Auslöser gefunden, „nie gesprochen“ ist aber nur [P] (SND-1e, GAP_MISSIONEN_KI §12.2)
static func old_enemy_calls() -> bool:
	return String(Game.cli.get("enemy_calls", "")) == "old"


func _shout(pos: Vector3) -> void:
	if _shout_cooldown > 0.0:
		return
	_shout_cooldown = 6.0
	OrigAudio.speak_event(soldier, OrigAudio.EV_E_SEE, 10.0)    # „I See Him / Enemy!“ (121), Sperre 10 s (0x5482F0 [B])
	Events.emit_noise(soldier.global_position, 35.0, soldier, soldier.team, &"alert")
	# Feindkontakt im Gefecht löst nach kurzer Zeit den Gesamtalarm aus
	get_tree().create_timer(6.0, false).timeout.connect(_alarm_if_still_fighting)


## Gegner hat sein Ziel getötet: Ruf „I Got Him / He's Dead“ (speech.set Ereignis 118)
func _on_any_death(s: Node, attacker: Node) -> void:
	if attacker == soldier and s != soldier and soldier.alive:
		if s is Soldier and (s as Soldier).team != soldier.team:
			_add_morale(10.0)       # 0x54832B [B], vor dem Ruf
		OrigAudio.speak_event(soldier, OrigAudio.EV_E_KILLED, 8.0)    # Sperre 8 s (0x5482F0 [B])
	# Todesschrei 115 (Geräuschart 9, 0x4365C5) eines Toten jeder Seite gehört: 0x20000012 (0x5A56E2 → 0x5483B1) [B];
	# Hörweite wie bei AL_DEATHCRY [P]
	if s is Soldier and s != soldier and soldier.alive and s.has_meta("_death_cry") and not suspended and not _unregistered() \
			and distance_to((s as Soldier).global_position) < perception.hear_range * 0.5:
		_add_morale(-5.0)
	# Todesschrei eines Kameraden in Hörweite (Alarmart 128)
	if s is Soldier and s != soldier and soldier.alive and (s as Soldier).team == soldier.team:
		var d := distance_to((s as Soldier).global_position)
		if d < perception.hear_range * 0.5 and not surrendered and not captured:
			_stimulus = AL_DEATHCRY
			if suspended:
				_suspended_stimulus(AL_DEATHCRY, (s as Soldier).global_position)   # ARC-4: ruhend nur angemeldet
			elif script_control:
				_script_alarm(AL_DEATHCRY, (s as Soldier).global_position)
			elif s.has_meta("_death_cry") and not suspended and not _unregistered() and not _script_deaf(AL_DEATHCRY) \
					and state in [State.GUARD, State.PATROL]:
				var killer := _killer_of(s as Soldier)
				if killer != null:
					_fight_killer(killer)


func _alarm_if_still_fighting() -> void:
	if soldier.alive and state == State.COMBAT:
		_raise_alarm("Feindkontakt")


## Leichenfund/Feindkontakt. Übungseinsätze/MP: mission.raise_alarm → kartenweite Kaskade [E].
## Originalmissionen offline (B-031): mission.raise_alarm zählt nur und ruft local_alarm dieses Soldaten auf.
func _raise_alarm(_reason: String) -> void:
	var m := Game.current_mission()
	if m and m.has_method("raise_alarm"):
		m.raise_alarm(soldier.global_position, soldier)


## B-031 (GAP_REA §2): Alarm nur für diesen Akteur – über Skript (HUMAN_SetAlarm) oder eigenen Leichenfund/Kampf.
## Andere Gegner erfahren davon nur über ihr eigenes Gehör: Zuruf mit Lautstärke 1 (Radius 60 → wirksam = Hörweite
## des Hörers, Perception._on_noise; Plan „Hörweite des Hörers“ [P]) bzw. über die Schüsse. Keine Rundmeldung [B 0x549AE0].
func local_alarm(pos: Vector3) -> void:
	if not soldier.alive or surrendered or captured:
		return
	if not (_alarm_notified and _alarm_pos_once()):
		alarm_pos = pos
	alert_level = 1.0
	if script_control:
		_script_alarm(AL_SHOT, pos)    # wie bisher beim Skript-Alarm (Art 2) [E]
	elif state != State.COMBAT and state != State.SEARCH and not _script_deaf(AL_SHOT):
		if not (_orig_rules() and no2a_on()):  # ARC-2/NO2-3
			perception.sight_range = maxf(_base_sight, 150.0)
		investigate_pos = pos
		set_state(State.SEARCH)
		_alarm_move(_leash_clamp(pos))
	if _call_cooldown <= 0.0:
		_call_cooldown = CALL_OUT_COOLDOWN
		Events.emit_noise(soldier.global_position, 60.0, soldier, soldier.team, &"alert")


const CALL_OUT_COOLDOWN := 6.0
var _call_cooldown := 0.0


func state_name() -> String:
	if captured:
		return "Gefangen"
	if surrendered:
		return "Ergeben"
	return STATE_NAMES[state]


# --- Ergeben / Gefangennahme ------------------------------------------------------
# Original (hd2.exe, docs/re_notes_ai.md §1): Panik bei Moral < 20 (außer Anfangsmoral ≥ 90) oder ohne Waffe
# [B 0x5487DF]; in Panik mit sichtbarem Feind: bewaffnet und Anfangsmoral ≥ 75 -> weiterkämpfen, sonst Feind unter 15 m
# -> ergeben (Hände hoch nach 300 ms), sonst fliehen [B 0x54B955–0x54B9D6]. Gefangennehmen (T7038) nur bei Ergebenen,
# „Uniform benutzen“ (T7044) nur bei lebenden Gefangenen – an Leichen ist der Eintrag grau [B 0x4BF670 Fall 3].
# ANNAHME (Auslöser im Spiel): Wird ein ahnungsloser Soldat (nicht im Kampf) aus höchstens 15 m mit einer Schusswaffe
# anvisiert, sinkt seine Moral schlagartig um 70 (Überraschung) – er gerät in Panik und ergibt sich.

## Spieler-/Truppsoldat, der diesen Soldaten aus höchstens 15 m mit einer Schusswaffe anvisiert (Sichtlinie)
func _threat_aiming() -> Soldier:
	var chest := soldier.global_position + Vector3.UP * 1.1
	for n in get_tree().get_nodes_in_group("team_%d" % Soldier.TEAM_ALLIED):
		var t := n as Soldier
		if t == null or not t.alive or t.vehicle != null or t.disguised:
			continue
		var d := t.global_position.distance_to(soldier.global_position)
		if d > SURRENDER_DIST:
			continue
		var w := t.current_weapon()
		if w == null or w.data.action in [WeaponData.Action.MELEE, WeaponData.Action.THROWN]:
			continue
		if not t.aiming:
			continue
		var to := chest - t.eye_position()
		if t.aim_direction().angle_to(to) > deg_to_rad(maxf(10.0, rad_to_deg(atan2(0.6, maxf(d, 0.5))))):
			continue
		var q := PhysicsRayQueryParameters3D.create(t.eye_position(), chest, 1)
		if not soldier.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue
		return t
	return null


func is_armed() -> bool:
	for w in soldier.weapons:
		if w and w.data.action not in [WeaponData.Action.MELEE, WeaponData.Action.THROWN] and w.total_ammo() > 0:
			return true
	return false


## Schusswaffe vorhanden (FLEE1): ein leeres Gewehr ist kein Fluchtgrund [P]; nur leere Werfer legt das Original weg [B 0x5480B2].
func has_gun() -> bool:
	if not _flee1():
		return is_armed()
	return soldier.weapons.any(func(w): return w and w.data.action not in [WeaponData.Action.MELEE, WeaponData.Action.THROWN] \
		and (w.data.action != WeaponData.Action.ROCKET or w.total_ammo() > 0))


func _check_surrender() -> void:
	if soldier.team != Soldier.TEAM_AXIS or soldier.vehicle != null or soldier.mounted != null or Net.is_online:
		return
	if _surrender_delay >= 0.0 or (script_control and _r7()):      # R-7 [B]: Panikprüfung nur im Takt der Gegner-KI (0x5481D4)
		return
	# Original: Moral ändert sich nur über 0x5A64F0 (Alarmende +100, Abschuss +10, Beschuss −2, Treffer −15, Leiche gesehen
	# bzw. Todesschrei gehört −5, s. _add_morale) [B]. Panik nur
	# bei Moral < 20 ohne Flag 1 oder ohne Waffe (0x548610/0x54B730); in Panik mit gesehenem Feind: bewaffnet + Flag 2
	# -> kämpfen, sonst nächster Feind < 15 m -> ergeben, sonst Flucht (_combat) [B 0x54B8F0]. Die früheren Annahmen
	# (Anvisieren −70, Verwundung, Kameradentod) sind entfernt.
	if not _in_panic():
		return
	if has_gun() and morale_initial >= 75.0:
		return     # Original: bewaffnet und standhaft -> kämpft weiter (Zustand 0x8000001)
	if _flee1() and (_flee_running() or _flee_wait > 0.0):
		return     # FLEE1 [B]: auf der Flucht und in der Wartezeit danach keine neue Entscheidung
	var t := perception.best_target()
	if t == null or t.team != Soldier.TEAM_ALLIED or distance_to(t.global_position) >= SURRENDER_DIST:
		return
	_begin_surrender(t)


func _begin_surrender(t: Soldier) -> void:
	if soldier.team != Soldier.TEAM_AXIS:
		return
	_captor = t
	_surrender_delay = 0.3
	cease_fire()
	stop_moving()


## Zustand „ergeben“/„gefangen“: steht mit erhobenen Händen (gefangen: kniet) und tut nichts
func _surrender_tick(delta: float) -> void:
	soldier.trigger = false
	soldier.aiming = false
	soldier.move_input = Vector3.ZERO
	_move_target = Vector3.INF
	soldier.stance_request = Soldier.Stance.CROUCH if captured else Soldier.Stance.STAND
	if is_instance_valid(_captor) and not captured:
		look_at_point(_captor.eye_position(), delta, 3.0)


func _process(delta: float) -> void:
	if _surrender_delay < 0.0 or soldier == null:
		return
	_surrender_delay -= delta
	if _surrender_delay < 0.0 and soldier.alive and not surrendered:
		surrender(_captor)


## Hände hoch: kein Ziel mehr für die KI des Trupps (neutral), Skript ruht bis zum Tod
func surrender(by: Soldier = null) -> void:
	if surrendered or not soldier.alive:
		return
	surrendered = true
	_surrender_delay = -1.0
	_captor = by
	cease_fire()
	stop_moving()
	OrigAudio.set_combat(self, false)
	soldier.set_meta("hands_up", true)
	if soldier.model and soldier.model.has_method("set_hands_up"):
		soldier.model.set_hands_up(true)
	_set_team(Soldier.TEAM_NEUTRAL)
	var vm = runtime.vm_for(soldier) if runtime and is_instance_valid(runtime) else null
	if vm:
		vm.paused = true
	# Ruf beim Ergeben: Satz „I Don't Have A Gun“ (speech.set Ereignis 114) – Zuordnung ANNAHME
	OrigAudio.speak_event(soldier, OrigAudio.EV_E_NO_WEAPON, 3.0)
	if by and by.is_player_controlled:
		Events.say("%s ergibt sich." % soldier.soldier_name, 2.5)


func _set_team(t: int) -> void:
	soldier.remove_from_group("team_%d" % soldier.team)
	soldier.team = t
	soldier.add_to_group("team_%d" % t)


## Ergebener wird beschossen: bewaffnet -> Gegenwehr, sonst Flucht (Original 0x54B820: 0x8000001 bzw. 0x4000002)
func _end_surrender(attacker: Soldier) -> void:
	surrendered = false
	soldier.remove_meta("hands_up")
	if soldier.model and soldier.model.has_method("set_hands_up"):
		soldier.model.set_hands_up(false)
	_set_team(Soldier.TEAM_AXIS)
	morale_initial = minf(morale_initial, 74.0)    # kein zweites Ergeben aus Standhaftigkeit
	var vm = runtime.vm_for(soldier) if runtime and is_instance_valid(runtime) else null
	if vm:
		vm.paused = false
	script_control = false
	if attacker and has_gun():
		_on_detected(attacker)
	elif attacker:
		var away := soldier.global_position - attacker.global_position
		away.y = 0.0
		if _r6():
			investigate_pos = soldier.global_position + away.normalized() * 30.0
		set_state(State.SEARCH)
		move_to(soldier.global_position + away.normalized() * 30.0, Soldier.MoveMode.RUN)


## Gefangennehmen (Original T7038): Waffen abgeben, niederknien; danach Durchsuchen und Uniform möglich
func capture(by: Soldier) -> void:
	if not surrendered or captured or not soldier.alive:
		return
	captured = true
	_captor = by
	soldier.set_meta("captured", true)
	# abgegebene Waffen (Original: Waffe wird fallengelassen) – Munition bleibt beim Durchsuchen erhältlich
	for i in soldier.weapons.size():
		var w := soldier.weapons[i]
		if w and w.data.action != WeaponData.Action.MELEE:
			soldier.set_meta("surrendered_weapons", soldier.get_meta("surrendered_weapons", []) + [w])
			soldier.weapons[i] = null
	soldier._on_weapon_switched()
	Events.say("%s ist gefangen." % soldier.soldier_name, 2.5)
	# Gefangener zählt für Skripte als ausgeschaltet (_ACTOR_GetState 0) -> auch OnDeath (Zähler wie CZECH3
	# „dummy_reinforcement“ brauchen sonst jeden Toten). ANNAHME: Original-Ereignis bei Gefangennahme nicht dekodiert.
	if runtime and is_instance_valid(runtime) and not soldier.has_meta("death_notified"):
		soldier.set_meta("death_notified", true)
		runtime.notify(soldier, "ONDEATH")


## Leicheninhalt/Taschen eines Gefangenen übernehmen (wie Pickups.Loot)
func search(by: Soldier) -> String:
	var total := 0
	for cw in soldier.get_meta("surrendered_weapons", []):
		var w0 := cw as Weapon
		if w0 == null or w0.data.slot == WeaponData.Slot.GRENADE:
			continue
		for w in by.weapons:
			if w and w.data.caliber == w0.data.caliber and w0.total_ammo() > 0:
				var got := w.add_ammo(w0.total_ammo())
				w0.reserve = maxi(w0.reserve - got, 0)
				total += got
	var taken: Array[String] = []
	for oid in soldier.get_meta("orig_loot", []):
		taken.append(OrigInteractive.give_item(by, int(oid)))
	soldier.set_meta("orig_loot", [])
	var parts: Array[String] = []
	if total > 0:
		parts.append("%d Schuss" % total)
	parts.append_array(taken)
	return ", ".join(parts) if not parts.is_empty() else "nichts Brauchbares"


## Nichtkämpfer (actors.bin Mensch +0x1A5, `noncombatant_flag`): „Uniform benutzen“ (T7044) bleibt grau [B]
## (Zivilisten, Ärzte, Piloten …; 14 Kampagnenkarten).
func noncombatant() -> bool:
	if soldier == null or not soldier.has_meta("orig_params"):
		return false
	return int((soldier.get_meta("orig_params") as Dictionary).get("noncombatant_flag", 0)) != 0


## Uniform verfügbar: noch nicht abgegeben und kein Nichtkämpfer
func uniform_available() -> bool:
	return not uniform_taken and not noncombatant()


## Uniform eines Gefangenen anziehen (Original T7044, nur lebende Gefangene); Uniform zählt als Gegenstand
func give_uniform(to: Soldier) -> bool:
	if not captured or not uniform_available() or not soldier.alive or to.disguised:
		return false
	uniform_taken = true
	# Original-Figur der Uniform (Modell des Gefangenen, z. B. ge01a) übergeben: Soldier tauscht nur die Figur
	var fig: Node3D = null
	var m := Game.current_mission()
	if soldier.has_meta("orig_model") and m and m.get("orig") != null:
		fig = m.orig.character_instance(String(soldier.get_meta("orig_model")))
	to.put_on_uniform(soldier.uniform_color, soldier.helmet_style, fig)
	to.set_meta("uniform_figure", String(soldier.get_meta("orig_model", "")))
	if soldier.has_meta("orig_uniform"):
		var inv: Array = to.get_meta("orig_items", [])
		inv.append(int(soldier.get_meta("orig_uniform")))
		to.set_meta("orig_items", inv)
	return true


## Benutzen am Gegner: Gefangennehmen -> Durchsuchen -> Uniform benutzen
class CaptureAction extends Interactable:
	var brain: EnemyBrain
	var searched := false

	func _ready() -> void:
		super._ready()
		enabled = false

	func _physics_process(_d: float) -> void:
		var s := brain.soldier
		if s == null:
			return
		global_position = s.global_position + Vector3.UP * 0.9
		enabled = s.alive and (brain.surrendered or brain.captured)
		if brain.captured:
			prompt = OrigInteractive.text(7044, "Uniform benutzen") if searched else OrigInteractive.text(7043, "Suchen & Mun. sammeln")
		else:
			prompt = OrigInteractive.text(7038, "Gefangennehmen")

	func can_interact(s: Soldier) -> bool:
		var live := brain.soldier != null and brain.soldier.alive and (brain.surrendered or brain.captured)
		if not live or s.team != Soldier.TEAM_ALLIED or s.vehicle != null:
			return false
		if brain.captured and searched:
			return brain.uniform_available() and not s.disguised
		return true

	func interact(s: Soldier) -> void:
		if not can_interact(s):
			return
		if not brain.captured:
			brain.capture(s)
		elif not searched:
			searched = true
			Events.say("Durchsucht: %s" % brain.search(s), 2.5)
		elif brain.give_uniform(s):
			Events.say("%s trägt jetzt eine feindliche Uniform. Nicht schießen, Abstand halten!" % s.soldier_name, 4.0)
		super.interact(s)


# --- Waffenstellungen / Bordwaffen ----------------------------------------------------

## R-14 [B]: Wachaufgabe 0x548B00 – bei erkanntem Feind die nächste freie Stellung (≤ 10 m, im Postenradius) besetzen,
## nicht im Modus aggressiv (0x54C9B2). true = unterwegs, der Kampfautomat ruht.
var _post = null             ## OrigEmplacement, untypisiert (kann freigegeben werden)
var _post_t := -1.0          ## Zeit in der Stellung, < 0 = noch unterwegs
var _post_left := 0.0        ## Restzeit für den Anlauf
var _post_cd := 0.0


func _post_tick(delta: float) -> bool:
	if _post == null:
		_post_cd -= delta
		if _post_cd > 0.0 or not _orig_rules() or not post2_on() or stationary or soldier.vehicle != null \
				or (ai_mode == Mode.AGGRESSIVE and not zombie_mode):
			return false
		_post_cd = 1.0
		_post = _find_post()
		if _post == null:
			return false
		_post_t = -1.0
		_post_left = 12.0
	_post_left -= delta
	if not is_instance_valid(_post) or _post_t >= 0.0 or _post_left <= 0.0 or not _post.can_ai_mount(soldier):
		_post = null              # vergeben, unerreichbar oder per Skript verlassen
		_post_cd = 60.0
		stop_moving()
		return false
	cease_fire()
	soldier.stance_request = Soldier.Stance.STAND
	if distance_to(_post.gunner_spot()) < 2.0:
		stop_moving()
		_post_t = 0.0
		_post.mount(soldier)
	elif not has_move_target():
		move_to(reachable_point(_post.gunner_spot()), Soldier.MoveMode.RUN)
	return true


## Auswahl 0x54E390/0x54E600: < 6 m: nächster Feind ≥ 12 m und jeder Feind < 30 m bestreichbar; 6–10 m: nächster Feind ≥ 30 m und
## mindestens einer bestreichbar [B Werte]. „Bestreichbar“ = im Schwenkbereich mit freier Sichtlinie [P].
func _find_post():
	var foes: Array[Vector3] = []
	for t in perception.awareness:
		if is_instance_valid(t) and t.alive and perception.awareness[t] >= 1.0:
			foes.append(perception.last_known.get(t, t.global_position))
	if foes.is_empty():
		return null
	var near: float = foes.map(func(p): return distance_to(p)).min()
	var best = null
	var best_d := 10.0
	for e in get_tree().get_nodes_in_group("emplacements"):
		var spot: Vector3 = e.gunner_spot()
		var d := distance_to(spot)
		if d >= best_d or near < (12.0 if d < 6.0 else 30.0) or spot.distance_to(home_pos) > leash_radius() or not e.can_ai_mount(soldier):
			continue
		var must := foes.filter(func(p): return distance_to(p) < 30.0) if d < 6.0 else []
		if not (must.all(_covers.bind(e)) if d < 6.0 else foes.any(_covers.bind(e))) or not reachable_point(spot).is_finite():
			continue
		best = e
		best_d = d
	return best


func _covers(p: Vector3, e) -> bool:
	var from: Vector3 = e.gunner_spot() + Vector3.UP * 1.3
	var rel := wrapf(atan2(-(p.x - from.x), -(p.z - from.z)) - e._rest_angles().x, -PI, PI)
	if rel < -deg_to_rad(e.lim["right"]) or rel > deg_to_rad(e.lim["left"]):
		return false
	var q := PhysicsRayQueryParameters3D.create(from, p + Vector3.UP * 1.2, 1, e.shot_exclusions())
	return soldier.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Besetzte Stellung bzw. Waffensitz im Fahrzeug: nicht bewegen, sichtbare Feinde bekämpfen (Zombie-Modus: nur zielen)
func _mounted_tick(delta: float) -> void:
	_script_tick_stance_only()
	perception.forget_dead()
	var t := perception.best_target()
	if t == null and is_instance_valid(target) and target.alive and perception.awareness.get(target, 0.0) >= 1.0 \
			and perception.visible_now.get(target, false):
		t = target
	# AF-7 [B 0x5900E0, Wirkung im Fahrzeug E]: gesperrte Sicht-Alarmart gilt auch für Bordschützen/Stellungen (AF4 af3b_01:
	# SetAlarmType(1023, false) bis Signal 21) – kein Kampfeintritt
	if t and _orig_rules() and afa_on() and (alarm_mask & AL_SEE) == 0 and state != State.COMBAT:
		t = null
	if _post != null and soldier.mounted == _post:
		# Verlassen im Original offen; Regel der MP-Bots (BotBrain): 45 s ohne Feind, spätestens nach 120 s [E]
		_post_t += delta
		if (_post_t > 45.0 and t == null) or _post_t > 120.0:
			_post.dismount()
			_post = null
			_post_cd = 60.0
			return
	if t and not script_control:
		if state != State.COMBAT:
			target = t
			_stimulus = AL_SEE
			set_state(State.COMBAT)
		target = t
		engage(t, delta)
	else:
		cease_fire()
		if script_look_at.is_finite():
			look_at_point(script_look_at + Vector3.UP * 1.5, delta, 2.0)


func _script_tick_stance_only() -> void:
	soldier.move_input = Vector3.ZERO
	_move_target = Vector3.INF


func serialize() -> Dictionary:
	return {"state": state, "alert": alert_level, "patrol_index": patrol_index, "morale": morale, "panic": _panic,
		"surrendered": surrendered, "captured": captured, "uniform_taken": uniform_taken}


func deserialize(d: Dictionary) -> void:
	alert_level = d.get("alert", 0.0)
	morale = float(d.get("morale", morale))
	_panic = bool(d.get("panic", false))
	uniform_taken = bool(d.get("uniform_taken", false))
	if bool(d.get("surrendered", false)) or bool(d.get("captured", false)):
		surrender(null)
		if bool(d.get("captured", false)):
			captured = true
			soldier.set_meta("captured", true)
			soldier.set_meta("death_notified", true)      # OnDeath lief schon bei der Gefangennahme, zählt nicht noch einmal
			for i in soldier.weapons.size():
				if soldier.weapons[i] and soldier.weapons[i].data.action != WeaponData.Action.MELEE:
					soldier.weapons[i] = null
		return
	patrol_index = int(d.get("patrol_index", 0)) % maxi(patrol_points.size(), 1)
	var s := int(d.get("state", state))
	# Kampf-/Suchzustände werden nach dem Laden als Suche fortgesetzt
	if s == State.COMBAT or s == State.INVESTIGATE:
		s = State.SEARCH
		investigate_pos = soldier.global_position
	set_state(s)
