extends Node
## Visual check: Bernie's darts/pool choice menu after the ending (run with --write-movie).

func _ready() -> void:
	E.settings.auto_continue_text = true
	Globals.stamps = 6
	Globals.finale_won = true
	Globals.ending_seen = true
	Globals.table_level = true
	await get_tree().create_timer(1.0).timeout
	R.goto_room("BlackBear")
	await get_tree().create_timer(4.0).timeout
	C.Bernie.on_talk_to()
	await get_tree().create_timer(30.0).timeout
	get_tree().quit()
