extends "res://tests/test_gameplay.gd"
## HUMAN_Suspend nimmt die Figur aus der Welt (Original C_Human::Freeze) und gibt sie danach unverändert zurück.
## godot --headless --path . -- --mission=m01_funkfeuer --autoplay=test_suspended_hidden

func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for i in 1800:
		if mission() and not mission().enemies.is_empty():
			break
		await seconds(0.1)
	await seconds(1.0)
	var p: Soldier = mission().squad.leader()
	var s: Soldier = mission().enemies[0]
	var brain: EnemyBrain
	for c in s.get_children():
		if c is EnemyBrain:
			brain = c
	check(brain != null, "found the enemy's brain")
	if brain == null:
		_finish()
		return
	var layer := s.collision_layer
	var hp := s.health
	brain.suspended = true
	var at := s.global_position
	await seconds(1.0)
	check(s.visible, "suspended: still there during the original's two seconds")
	await seconds(1.5)
	check(not s.visible and s.collision_layer == 0, "suspended: hidden, no collision")
	check(s.global_position.is_equal_approx(at), "suspended: does not fall or move")
	s.apply_hit(50.0, &"torso", p, Vector3.FORWARD)
	check(s.health == hp, "suspended: cannot be hurt")
	brain.suspended = false
	await seconds(0.5)
	check(s.visible and s.collision_layer == layer, "resumed: visible, collision back")
	s.apply_hit(5.0, &"torso", p, Vector3.FORWARD)
	check(s.health < hp, "resumed: can be hurt")
	_finish()
