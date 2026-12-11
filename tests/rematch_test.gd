extends Node
## After the ending, Gaz and Bernie play friendly games: no stamps, as often as Paul likes.
## Before the ending the old "once is plenty" lines still stand.

const Darts := preload("res://game/minigames/darts/darts.gd")
const Pool := preload("res://game/minigames/pool/pool.gd")

var fails := 0
var _pick := "0"
var lines := []


func _ready() -> void:
	E.settings.auto_continue_text = true
	C.character_spoke.connect(func(_c, m): lines.append(m))
	D.inline_dialog_requested.connect(_answer)
	await get_tree().create_timer(2.0).timeout
	Globals.stamps = 6
	Globals.cue_given = true
	Globals.pool_won = true
	Globals.finale_won = true
	Globals.table_level = true
	Globals.bernie_met = true

	# Gaz, before the ending: no rematch
	await _goto("NottinghamArms")
	await _with_overlay(func(): await C.Gaz.on_talk_to(), Pool, true, false)
	_ok(Globals.rematch_games == 0, "Gaz won't play again before the ending")

	Globals.ending_seen = true
	var stamps := Globals.stamps
	await _with_overlay(func(): await C.Gaz.on_talk_to(), Pool, true)
	_ok(Globals.rematch_games == 1 and Globals.rematch_wins == 1, "friendly frame with Gaz, Paul wins")
	await _with_overlay(func(): await R.current.get_node("Hotspots/PoolTable").on_use(), Pool, false)
	_ok(Globals.rematch_games == 2 and Globals.rematch_wins == 1, "pool table starts another frame, Paul loses")

	await _goto("BlackBear")
	_pick = "0"
	R.current.next_bernie_total = 40
	await _with_overlay(func(): await C.Bernie.on_talk_to(), Darts, 60)
	_ok(Globals.rematch_games == 3 and Globals.rematch_wins == 2, "Bernie: leg of darts, Paul's 60 beats 40")
	_pick = "1"
	await _with_overlay(func(): await C.Bernie.on_talk_to(), Pool, false)
	_ok(Globals.rematch_games == 4 and Globals.rematch_wins == 2, "Bernie: frame of pool, Paul loses")
	_pick = "1"
	await _with_overlay(func(): await R.current.get_node("Hotspots/PoolTable").on_use(), Pool, true)
	_ok(Globals.rematch_games == 5 and Globals.rematch_wins == 3, "Black Bear pool table offers a game too")
	_pick = "2"
	await C.Bernie.on_talk_to()
	_ok(Globals.rematch_games == 5, "'Not tonight' plays nothing")
	_ok(Globals.stamps == stamps and Globals.finale_won, "no stamps or titles change")
	print("[test] DONE fails=%d" % fails)
	get_tree().quit()


func _answer(_opts: Array) -> void:
	await get_tree().create_timer(0.3).timeout
	var o := PopochiuDialogOption.new()
	o.id = _pick
	D.option_selected.emit(o)


func _goto(room: String) -> void:
	R.goto_room(room)
	for i in 60:
		if R.current and R.current.script_name == room and R.current.is_current:
			break
		await get_tree().create_timer(0.25).timeout
	await get_tree().create_timer(1.0).timeout


## Runs `act`; if the mini-game overlay shows up, finishes it with `result`.
func _with_overlay(act: Callable, script: Script, result, expect := true) -> void:
	var done := [false]
	var run := func():
		await act.call()
		done[0] = true
	run.call()
	var seen := false
	for i in 300:
		await get_tree().create_timer(0.2).timeout
		if done[0]:
			break
		for n in get_tree().root.get_children():
			if n.get_script() == script:
				seen = true
				await get_tree().create_timer(0.3).timeout
				if script == Pool:
					n.scores = [3 if result else 1, 1 if result else 3]
					Pool.last_score = Vector2i(n.scores[0], n.scores[1])
				n.finished.emit(result)
				break
	while not done[0]:
		await get_tree().create_timer(0.2).timeout
	if seen != expect:
		_ok(false, "overlay %s" % ("appeared" if expect else "stayed away"))


func _ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
	print("[test] %s %s" % ["PASS" if c else "FAIL", what])
