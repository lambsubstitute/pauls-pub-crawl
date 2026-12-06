extends Node
## Autosave round trip, run twice with PPC_AUTOSAVE=1:
##   PPC_PHASE=save   change state, walk into the Hop Pole, wait for the autosave, quit.
##   PPC_PHASE=resume boot again; the game must come back in the Hop Pole with the same state.

func _ready() -> void:
	E.settings.auto_continue_text = true
	var phase := OS.get_environment("PPC_PHASE")
	if phase == "save":
		await _save_phase()
	else:
		await _resume_phase()
	get_tree().quit()


func _save_phase() -> void:
	if Globals.has_autosave():
		DirAccess.remove_absolute(Globals.AUTOSAVE_PATH)
	await _until(func(): return I.is_item_in_inventory("CrawlCard"), 15.0)
	Globals.drunk = 42
	Globals.stamps = 2
	Globals.found_coin = true
	Globals.skittles_best = 7
	I.Coin.add()
	R.goto_room("HopPole")
	await _until(func(): return R.current and R.current.script_name == "HopPole" and R.current.is_current, 10.0)
	C.player.position = Vector2(150, 150)
	var ok: bool = await _until(func(): return Globals.has_autosave(), 10.0)
	print("[test] autosave written: ", ok)
	# a cutscene must hold the save back
	var before := FileAccess.get_modified_time(Globals.AUTOSAVE_PATH)
	Globals.drunk = 50
	G.block()
	await get_tree().create_timer(3.5).timeout
	print("[test] no save while blocked: ", FileAccess.get_modified_time(Globals.AUTOSAVE_PATH) == before or _saved_drunk() == 42)
	G.unblock()
	Globals.drunk = 42
	await get_tree().create_timer(3.5).timeout
	print("[test] saved drunk back to 42: ", _saved_drunk() == 42)


func _resume_phase() -> void:
	var lines := []
	C.character_spoke.connect(func(_c, m): lines.append(m))
	await get_tree().process_frame
	print("[test] resuming flag at boot: ", Globals.is_resuming())
	var ok: bool = await _until(func(): return not Globals.is_resuming() and R.current and R.current.is_current, 20.0)
	print("[test] resumed: ", ok)
	print("[test] room HopPole: ", R.current.script_name == "HopPole")
	print("[test] drunk 42: ", Globals.drunk == 42, "  stamps 2: ", Globals.stamps == 2)
	print("[test] coin flag + skittles_best: ", Globals.found_coin and Globals.skittles_best == 7)
	print("[test] inventory CrawlCard+Coin: ", I.is_item_in_inventory("CrawlCard") and I.is_item_in_inventory("Coin"))
	print("[test] player near 150,150: ", C.player.global_position.distance_to(Vector2(150, 150)) < 2.0, " ", C.player.global_position)
	print("[test] gui unblocked: ", not G.is_blocked)
	print("[test] no intro replayed: ", lines.is_empty(), " ", lines)
	DirAccess.remove_absolute(Globals.AUTOSAVE_PATH)


func _saved_drunk() -> int:
	var f := FileAccess.open(Globals.AUTOSAVE_PATH, FileAccess.READ)
	return int(JSON.parse_string(f.get_as_text()).globals.drunk)


func _until(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	return false
