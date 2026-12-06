# @popochiu-docs-ignore-class
@tool
extends PopochiuPopup

signal option_selected(option_name: String)
signal classic_sentence_toggled(pressed: bool)

@onready var classic_sentence: CheckButton = %ClassicSentence
@onready var save_btn: Button = %Save
@onready var load_btn: Button = %Load
@onready var history_btn: Button = %History
@onready var quit_btn: Button = %Quit
@onready var new_game_btn: Button = %NewGame


#region Godot ######################################################################################
func _ready() -> void:
	super()
	
	if Engine.is_editor_hint(): return
	
	# Connect to child signals
	save_btn.pressed.connect(option_selected.emit.bind("save"))
	load_btn.pressed.connect(option_selected.emit.bind("load"))
	history_btn.pressed.connect(option_selected.emit.bind("history"))
	quit_btn.pressed.connect(option_selected.emit.bind("quit"))
	new_game_btn.pressed.connect(_on_new_game_pressed)
	classic_sentence.toggled.connect(_on_classic_sentence_toggled)
	
	# Connect to autoloads signals
	# Fix #219: Close the popup whenever a slot is selected for saving or loading
	PopochiuUtils.e.game_saved.connect(close)
	PopochiuUtils.e.game_load_started.connect(close)
	
	if OS.has_feature("web"):
		quit_btn.hide()


#endregion

#region Private ####################################################################################
## First tap asks, second tap wipes the autosave and starts the crawl again.
func _on_new_game_pressed() -> void:
	if new_game_btn.text == "New game":
		new_game_btn.text = "Sure? Tap again"
		get_tree().create_timer(3.0).timeout.connect(func(): new_game_btn.text = "New game")
		return
	Globals.new_game()


func _on_classic_sentence_toggled(button_pressed: bool) -> void:
	classic_sentence_toggled.emit(button_pressed)


#endregion
