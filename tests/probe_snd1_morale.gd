extends "res://tests/probe_b044_stuck.gd"
## SND1b Messsonde: Wie viele Gegner ergeben sich oder fliehen im Feuergefecht mit dem (unverwundbaren) Trupp?
##   tools\godot.cmd --headless -- --mission=<id> --autoplay=probe_snd1_morale [--snd1=0] [--difficulty=1..4] [--tag=]
## Ablauf wie probe_b044_stuck (Hotspots, 25 m), Trupp „Feuer frei“. Ergebnis: Zeile „MORAL_SUMME …“, je Gegner einmal gezählt.

var _all: Array = []
var _low := {}            ## Moral < 20 erreicht
var _gave_up := {}
var _fled := {}


func _observe(secs: float) -> void:
	if _all.is_empty():
		_all = _enemies()
		for sm in mission().squad.members:
			var sb := sm.get_node_or_null("SquadBrain") as SquadBrain
			if sb:
				sb.roe = SquadBrain.ROE.FIRE_AT_WILL
	await super._observe(secs)


func _sample() -> void:
	super._sample()
	for e in _all:
		if not is_instance_valid(e) or not e.alive:
			continue
		var b := e.get_node("EnemyBrain") as EnemyBrain
		if b.morale < 20.0:
			_low[e] = true
		if b.surrendered:
			_gave_up[e] = true
		# Fluchtbedingung wie EnemyBrain._combat (Panik, nicht standhaft, Feind ≥ 15 m)
		elif b.state == EnemyBrain.State.COMBAT and ((b.morale < 20.0 and b.morale_initial < 90.0) or not b.is_armed()) \
				and not (b.is_armed() and b.morale_initial >= 75.0) and is_instance_valid(b.target) and b.target.alive \
				and b.distance_to(b.target.global_position) >= EnemyBrain.SURRENDER_DIST:
			_fled[e] = true


func _finish() -> void:
	var weak := 0
	var dead := 0
	for e in _all:
		if not is_instance_valid(e) or not e.alive:
			dead += 1
		if is_instance_valid(e) and (e.get_node("EnemyBrain") as EnemyBrain).morale_initial < 75.0:
			weak += 1
	print("MORAL_SUMME mission=%s snd1=%s stufe=%d gegner=%d grundmoral_unter_75=%d kampf=%d gefallen=%d moral_unter_20=%d ergeben=%d flucht=%d" % [
		Game.cli.get("mission", "?"), Game.cli.get("snd1", "1"), Game.difficulty(), _all.size(), weak, _ever_relevant.size(), dead,
		_low.size(), _gave_up.size(), _fled.size()])
	super._finish()
