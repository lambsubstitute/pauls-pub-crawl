extends Node
## Regression: "Use" on an inventory item must pick it up as the active item (so it can be
## used on something), not run a one-line quip. Clicks Use > Cue butt > Cue shaft like a player.

func _ready() -> void:
	await get_tree().create_timer(2.0).timeout
	E.settings.auto_continue_text = true
	var fails := 0
	for n in ["CueButt", "CueShaft", "Darts", "Halfpenny", "HouseCue", "PoolRest", "Wedge"]:
		I.get_item_instance(n).add()
	await get_tree().create_timer(0.5).timeout
	for n in ["Darts", "Halfpenny", "HouseCue", "PoolRest", "Wedge", "CueButt"]:
		var it: PopochiuInventoryItem = I.get_item_instance(n)
		I.active = null
		E.current_command = NineVerbCommands.Commands.USE
		I.clicked = it
		it.last_click_button = MOUSE_BUTTON_LEFT
		await it.handle_command(MOUSE_BUTTON_LEFT)
		var ok := I.active == it
		if not ok: fails += 1
		print("[test] %s Use %s selects it" % ["PASS" if ok else "FAIL", n])
	# Cue butt is active now; clicking the shaft screws them together.
	var shaft: PopochiuInventoryItem = I.get_item_instance("CueShaft")
	await shaft.on_item_used(I.active)
	var made := Globals.cue_made and I.is_item_in_inventory("HouseCue") and not I.is_item_in_inventory("CueShaft")
	if not made: fails += 1
	print("[test] %s Use cue butt on cue shaft = house cue" % ("PASS" if made else "FAIL"))
	print("[test] DONE fails=%d" % fails)
	get_tree().quit()
