extends Node
## Game-wide state. Every script var here is saved/loaded by Popochiu automatically.

signal drunk_changed(value: int)

const PUBS := [
	"Cross House Tavern", "Royal Hop Pole", "Berkeley Arms",
	"Britannia Inn", "Nottingham Arms", "Ye Olde Black Bear",
]

## Merry enough to sway into things (DESIGN.md: 30+ is cursor drift and screen sway). The
## Berkeley Arms darts only come down when Paul leans on the post this wobbly.
const WOBBLY := 30
## Seeing double (DESIGN.md: 60+). Mini-games draw a ghost copy; in the Britannia a hidden
## picture only exists in Paul's double vision.
const SEEING_DOUBLE := 60

## 0 sober .. 100 "has a sit down". See DESIGN.md drunk table.
var drunk := 0: set = set_drunk
var stamps := 0: set = set_stamps
var found_coin := false
var quiz_won := false
var had_free_pint := false
var last_room := ""
# Royal Hop Pole
var pin_taken := false        # picked the skittle pin up off the Cross House door
var pin_returned := false     # gave it back to Reg, so the alley has nine pins again
var skittles_won := false
var skittles_best := 0
var hop_pole_pint := false
# Berkeley Arms
var darts_down := false       # knocked the house darts out of the beam over the oche
var darts_given := false      # handed them to Dot, so she'll play
var darts_won := false
var darts_best := 0
var berkeley_halves := 0      # halves Clive has pulled for Paul
# Britannia Inn
var magic_eye_seen := false   # saw the hidden clock + ha'penny in the Magic Eye, seeing double
var halfpenny_found := false  # took Ernie's fifth ha'penny out of the long-case clock
var halfpenny_given := false  # gave it to Stan: a full set of five, so he'll play
var shove_won := false
var shove_best := 0
var britannia_halves := 0     # halves Gwen has pulled for Paul
# Nottingham Arms
var butt_taken := false       # took the house cue's butt end out of the wall rack
var rest_taken := false       # took the pool rest from beside the cue rack
var norman_laughed := false   # laughed at Norman's story (only a merry Paul manages it)
var shaft_swapped := false    # Norman swapped his "jukebox poker" (the cue shaft) for the rest
var cue_made := false         # screwed the butt and shaft together into the house cue
var cue_given := false        # handed the house cue to Gaz, so he'll play
var pool_won := false
var pool_best := 0            # most balls Paul has potted in one match
var nottingham_halves := 0    # halves Jackie has pulled for Paul
# Ye Olde Black Bear (the finale)
var ursula_moved := false     # a hiccup woke Ursula and she moved off the table wedge
var wedge_taken := false      # picked the wedge up off the hearth rug
var table_level := false      # the wedge is under the pool table's short leg
var bernie_met := false       # Bernie has explained the Black Bear double
var finale_won := false       # beat Bernie, the pub champion
var finale_matches := 0       # matches played against Bernie
var black_bear_halves := 0    # halves Rosie has pulled for Paul
var ending_seen := false      # watched the ending on the Mythe bridge
# After the ending: friendly rematches with Gaz and Bernie
var rematch_wins := 0         # friendly games Paul has won since the ending
var rematch_games := 0        # friendly games played since the ending

## Autosave lives in its own slot so the Save/Load popup's four slots stay the player's own.
const AUTOSAVE_SLOT := 5
const AUTOSAVE_PATH := "user://save_5.json"
## Seconds the game must sit still (no talking, walking, cutscene or mini-game) before an
## autosave, so a save never lands half way through a scene.
const AUTOSAVE_QUIET := 2.0

var _t := 0.0
var _quiet := 0.0
var _talking := false
var _last_save_sig := ""
var _hud: CanvasLayer
var _bar: ColorRect
var _label: Label


func _ready() -> void:
	_build_hud()
	var test := OS.get_environment("PPC_TEST")
	if test != "" and not OS.has_environment("PPC_AUTOSAVE"):
		set_meta("no_autosave", true)  # tests never touch saves unless asked
	if test != "" and ResourceLoader.exists("res://tests/%s_test.gd" % test):
		add_child(load("res://tests/%s_test.gd" % test).new())
	if not has_meta("no_autosave") and has_autosave():
		set_meta("resuming", true)
		_resume.call_deferred()
	_watch_talk.call_deferred()  # C and G are autoloaded after Globals


func _watch_talk() -> void:
	C.character_spoke.connect(func(_c, _m): _talking = true)
	G.dialog_line_finished.connect(func(): _talking = false)


# -------------------------------------------------------------------- autosave ----
## True from boot until the autosave has been loaded: Church St skips its intro meanwhile.
## Kept in metadata, not a var, because Popochiu saves (and loads back) every script var.
func is_resuming() -> bool:
	return has_meta("resuming")


func has_autosave() -> bool:
	return FileAccess.file_exists(AUTOSAVE_PATH)


## Wipes the autosave and starts the crawl again from Church St.
func new_game() -> void:
	if has_autosave():
		DirAccess.remove_absolute(AUTOSAVE_PATH)
	set_meta("no_autosave", true)  # nothing may save again before the restart lands
	if OS.has_feature("web"):
		# user:// is IndexedDB in the browser and Godot syncs it a moment after a change;
		# reload too soon and the old autosave is still there.
		await get_tree().create_timer(1.0).timeout
		JavaScriptBridge.eval("window.location.reload()")
		return
	OS.create_process(OS.get_executable_path(), OS.get_cmdline_args())
	get_tree().quit()


## Waits for the first room to settle, then jumps to wherever the autosave left Paul.
func _resume() -> void:
	while not (E.in_room and R.current and R.current.is_current):
		await get_tree().process_frame
	E.load_game(AUTOSAVE_SLOT)
	await E.game_loaded
	remove_meta("resuming")
	_last_save_sig = _save_signature()
	_quiet = 0.0


## Everything an autosave would change; saving only when this differs keeps writes rare.
func _save_signature() -> String:
	var vals := []
	for prop in get_script().get_script_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not String(prop.name).begins_with("_"):
			vals.append(get(prop.name))
	var items := I.items.duplicate()
	var pos := Vector2.ZERO
	if is_instance_valid(C.player):
		pos = (C.player.global_position / 8.0).round()
	return var_to_str([R.current.script_name, vals, items, pos])


func _can_autosave() -> bool:
	if has_meta("no_autosave") or is_resuming() or _talking:
		return false
	if not (E.in_room and R.current and R.current.is_current):
		return false
	if G.is_blocked or E.playing_queue or D.current_dialog:
		return false
	if not is_instance_valid(C.player) or C.player.is_moving:
		return false
	for n in get_tree().root.get_children():  # mini-games and the credits sit on the root
		var sc: Script = n.get_script()
		if sc and (sc.resource_path.contains("/minigames/") or sc.resource_path.contains("/ending/")):
			return false
	return true


func _autosave_tick(delta: float) -> void:
	if not _can_autosave():
		_quiet = 0.0
		return
	_quiet += delta
	if _quiet < AUTOSAVE_QUIET:
		return
	_quiet = 0.0
	var sig := _save_signature()
	if sig == _last_save_sig:
		return
	# Straight to the saver, skipping E.save_game(): its game_saved signal pops up a
	# "Game saved" box and shuts the settings popup, which an autosave mustn't do.
	E._saveload.save_game(AUTOSAVE_SLOT, "Autosave")
	_last_save_sig = sig


func set_drunk(v: int) -> void:
	drunk = clampi(v, 0, 100)
	drunk_changed.emit(drunk)
	_update_hud()


func set_stamps(v: int) -> void:
	stamps = clampi(v, 0, PUBS.size())
	_update_hud()


func drink(amount := 15) -> void:
	drunk += amount


## Water, chips, fresh air: the other way down the drunk table.
func sober(amount := 25) -> void:
	drunk -= amount


## Merry Paul has the hiccups (a sober Paul can't do one on purpose). In the Black Bear they are
## the only thing that wakes Ursula the dog; water cures them along with the wobble.
func has_hiccups() -> bool:
	return drunk >= WOBBLY


## How far things wobble right now, in pixels. Mini-games use this too.
func sway_amount() -> float:
	if drunk < 30:
		return 0.0
	return remap(float(drunk), 30.0, 100.0, 0.5, 6.0)


## Figure-8 wobble vector; `speed` lets mini-games use a different rhythm.
func sway(speed := 1.0) -> Vector2:
	var a := sway_amount()
	return Vector2(sin(_t * 1.3 * speed) * a, sin(_t * 2.6 * speed) * a * 0.5)


func mood() -> String:
	if drunk < 30: return "Sober"
	if drunk < 60: return "Merry"
	if drunk < 80: return "Tipsy"
	if drunk < 95: return "Wobbly"
	return "Sit down!"


func _process(delta: float) -> void:
	_t += delta
	_autosave_tick(delta)
	var cam = get_node_or_null("/root/E")
	if cam and cam.get("camera"):
		cam.camera.offset = sway(0.6).round()


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 5
	add_child(_hud)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.position = Vector2(2, 2)
	bg.size = Vector2(54, 10)
	_hud.add_child(bg)
	_bar = ColorRect.new()
	_bar.position = Vector2(3, 3)
	_bar.size = Vector2(0, 2)
	_hud.add_child(_bar)
	_label = Label.new()
	_label.position = Vector2(3, 3)
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_font_override("font", load("res://addons/popochiu/engine/objects/gui/fonts/minecraftia-regular.ttf"))
	_hud.add_child(_label)
	_update_hud()


func _update_hud() -> void:
	if not _bar:
		return
	_bar.size.x = 52.0 * drunk / 100.0
	_bar.color = Color.from_hsv(lerp(0.33, 0.0, drunk / 100.0), 0.8, 0.9)
	_label.position.y = -1
	_label.text = "%s  %d/6" % [mood(), stamps]
