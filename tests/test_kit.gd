class_name TestKit
extends RefCounted
## Hilfen für Tests.


## U-1/U-2: Bildlaufleiste „Scroll_<node_name>“ eines Original-Bildschirms bedienen – Mausrad abwärts (+1), Klick ans Ende
## (→ mx), Ziehen an den Anfang (→ 0). ofs liefert den aktuellen Versatz. Rückgabe "" = alles wirkt, sonst Befund.
static func scroll_probe(scr: Node, node_name: String, ofs: Callable, mx: int) -> String:
	var tree := scr.get_tree()
	var bar := func() -> Control:
		for c in scr.find_children("Scroll_" + node_name, "Control", true, false):
			if not c.is_queued_for_deletion():
				return c
		return null
	var send := func(ev: InputEvent) -> void:
		var c: Control = bar.call()
		if c:
			c.gui_input.emit(ev)
		for i in 2:
			await tree.process_frame
	if bar.call() == null:
		return "keine Leiste Scroll_%s (max %d)" % [node_name, mx]
	var size: Vector2 = (bar.call() as Control).size
	var o0: int = ofs.call()
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	await send.call(wheel)
	var o_wheel: int = ofs.call()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = size
	await send.call(click)
	var o_click: int = ofs.call()
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.position = Vector2.ZERO
	await send.call(drag)
	var o_drag: int = ofs.call()
	if o_wheel == mini(o0 + 1, mx) and o_click == mx and o_drag == 0:
		return ""
	return "Rad %d→%d, Klick %d (soll %d), Ziehen %d" % [o0, o_wheel, o_click, mx, o_drag]


## Soldat nur mit deutscher Ausrüstung: Karabiner 98k als Langwaffe, keine weiteren sichtbaren Waffen,
## keine zweite Langwaffe auf dem Rücken und kein Rucksack der eigenen Seite (für die Tarnungsregel 0.10.8).
static func german_kit(s: Soldier) -> void:
	var own_flag := 1 if s.team == Soldier.TEAM_AXIS else 0
	# Inventar: Gegenstände der eigenen Seite aus Händen/Schulter/Rücken und den Taschen entfernen
	var inv := FieldInventory.view(s)
	for slot in ["hands", "shoulder", "back"]:
		var id := int(inv.get(slot, -1))
		if id >= 0 and Net.item_side_flag(id) == own_flag:
			inv[slot] = -1
	var keep: Array = []
	for e in inv.get("items", []):
		if Net.item_side_flag(int(e[0])) != own_flag:
			keep.append(e)
	inv["items"] = keep
	FieldInventory.apply(s, inv, FieldInventory.weapon_pool(s))
	if s.has_meta("back_weapon"):
		s.remove_meta("back_weapon")
	# Waffen: nur Karabiner 98k
	for i in s.weapons.size():
		s.weapons[i] = null
	s.weapons[WeaponData.Slot.PRIMARY] = Weapon.new(WeaponDB.get_weapon(&"kar98k"))
	s.current_slot = WeaponData.Slot.PRIMARY
	s.weapon_changed.emit(s.current_weapon())
