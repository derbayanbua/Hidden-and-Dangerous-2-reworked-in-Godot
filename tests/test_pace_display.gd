extends "res://tests/test_gameplay.gd"
## Pace on the status card as in the original (needs original data), and sneaking looks different from walking.
##   tools\godot.cmd --headless --path . -- --mission=a1_blizzard --autoplay=test_pace_display

func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for i in 1800:
		if mission() and mission().squad and mission().squad.leader() and mission().get("hud"):
			break
		await seconds(0.1)
	var m := mission()
	var s: Soldier = m.squad.leader()
	var hud: OrigHud = m.hud.orig_hud
	m.controller.set_physics_process(false)      # the test sets the pace itself
	s.set_physics_process(false)
	s.stamina = 100.0
	s.aiming = false
	var cases := [
		["sneak", Soldier.MoveMode.SNEAK, Soldier.Stance.STAND, "---"],
		["walk", Soldier.MoveMode.WALK, Soldier.Stance.STAND, "x--"],
		["run", Soldier.MoveMode.JOG, Soldier.Stance.STAND, "xx-"],
		["sprint", Soldier.MoveMode.RUN, Soldier.Stance.STAND, "xxx"],
		["run while crouched", Soldier.MoveMode.JOG, Soldier.Stance.CROUCH, "xx-"],
		["sprint key while crouched", Soldier.MoveMode.RUN, Soldier.Stance.CROUCH, "xx-"],
	]
	for c in cases:
		s.move_mode = c[1]
		s.stance = c[2]
		await get_tree().process_frame
		await get_tree().process_frame
		var lit := ""
		for nm in ["mwalk", "mrun", "msprint"]:
			lit += "x" if (hud.elements[nm]["node"] as Control).visible else "-"
		check(lit == c[3], "card: " + c[0], lit)
	var speeds: Array = Soldier.SPEEDS[Soldier.Stance.STAND]
	var clips: BodyAnim = s.model.body
	if clips != null:
		clips.mode = 1                            # coming from walking
		var got: int = clips._pick_mode(0, "fwd", speeds[Soldier.MoveMode.SNEAK], false)
		check(got == 0, "sneaking after walking uses the slow clip", str(got))
		clips.mode = 0
		got = clips._pick_mode(0, "fwd", speeds[Soldier.MoveMode.WALK], false)
		check(got == 1, "walking after sneaking uses the normal clip", str(got))
	else:
		check(false, "found the body animation")
	_finish()
