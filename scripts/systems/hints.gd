class_name Hints
extends Control
## One-time tutorial hints (data/hints.json). A small green panel explains one thing when it first matters: walking,
## talking and searching, the first fight and action points, FOCUS, the pack, saving, the world map and so on.
## Which hints were shown is kept in the save (G.state["hints"]); the setting "hints" turns them off.
## The triggers are polled twice a second from the state of the game, so no other system has to know about hints.
## GameScreen adds one instance on its own layer above the windows.

const POLL := 0.5
const SHOW_TIME := 24.0           # a hint closes by itself after this many seconds
const GAP := 5.0                  # quiet time between two hints
const ORDER := ["combat", "focus", "ammo", "hurt", "worldmap", "search", "move", "interact", "aim", "lamp", "inventory", "level", "needs", "save", "exit"]
const IN_WINDOW := {"worldmap": "worldmap", "search": "loot"}      # hints that belong to an open window

static var muted := false         # test runs start muted (main.gd); tests/t_intro.gd turns hints on for itself

var gs: GameScreen
var defs := {}
var current := ""                 # id of the hint on screen
var ok_button: Button
var panel: PanelContainer

var _title: Label
var _text: Label
var _poll := 0.0
var _left := 0.0
var _gap := 1.5
var _inv0 := -1
var _on_map := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.theme
	defs = DB.read_json("res://data/hints.json", {})
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.flat(Color(0.015, 0.06, 0.03, 0.94), UI.GREEN_DIM, 1, 10))
	panel.custom_minimum_size = Vector2(640, 0)
	panel.visible = false
	add_child(panel)
	var h := UI.hbox(14)
	panel.add_child(h)
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	_title = UI.label("", 15, UI.AMBER, "condb")
	v.add_child(_title)
	_text = UI.label("", 17, UI.GREEN, "cond")
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(500, 0)
	v.add_child(_text)
	ok_button = UI.button("GOT IT", dismiss, 78, "Close this hint. Hints can be turned off in the settings.")
	ok_button.add_theme_font_size_override("font_size", 15)
	for sn in ["normal", "hover", "pressed", "disabled"]: ok_button.add_theme_stylebox_override(sn, UI.sb("button_" + sn, 12, 3))
	ok_button.custom_minimum_size = Vector2(78, 30)
	ok_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ok_button)

# ---------------------------------------------------------------- state
func enabled() -> bool:
	return not muted and bool(G.settings.get("hints", true))

func seen(id: String) -> bool:
	return bool(G.state.get("hints", {}).get(id, false))

func _mark(id: String) -> void:
	if not G.state.has("hints"): G.state["hints"] = {}
	G.state["hints"][id] = true

func show_hint(id: String) -> bool:
	## Puts the hint on screen and remembers it. False if it is unknown, was shown before or hints are off.
	if not enabled() or not defs.has(id) or seen(id): return false
	_mark(id)
	current = id
	var d: Dictionary = defs[id]
	_title.text = "HINT  ·  %s" % String(d.get("title", id)).to_upper()
	_text.text = String(d.get("text", ""))
	panel.visible = true
	panel.modulate.a = 0.0
	panel.reset_size()
	_place()
	create_tween().tween_property(panel, "modulate:a", 1.0, 0.35)
	_left = SHOW_TIME
	Audio.sfx("ui_open", 0.0, -8.0)
	return true

func dismiss() -> void:
	if current == "": return
	current = ""
	panel.visible = false
	_gap = GAP

func _place() -> void:
	## With a window open the hint sits in the free strip above it, otherwise just above the console.
	var vs := size
	var ps := panel.get_combined_minimum_size()
	panel.size = ps
	if gs != null and gs.window != null:
		panel.position = Vector2((vs.x - ps.x) * 0.5, 4)
	else:
		var lift := 62.0 if _ability_row() else 12.0
		panel.position = Vector2((vs.x - ps.x) * 0.5, vs.y - Hud.BAR_H - lift - ps.y)

func _ability_row() -> bool:
	if gs == null or gs.hud == null or gs.hud._mut_bar == null: return false
	var row = gs.hud._mut_bar.get("_row")
	return row != null and row.get_child_count() > 0

# ---------------------------------------------------------------- triggers
func _process(dt: float) -> void:
	if current != "":
		_place()
		_left -= dt
		var w: String = IN_WINDOW.get(current, "")
		if _left <= 0.0 or not enabled() or (w != "" and (gs == null or gs.window_name != w)): dismiss()
		return
	if not enabled() or gs == null: return
	_gap -= dt
	_poll -= dt
	if _poll > 0.0 or _gap > 0.0: return
	_poll = POLL
	var want := wanted()
	for id in ORDER:
		if want.has(id) and not seen(id):
			show_hint(id)
			return

func wanted() -> Dictionary:
	## The hints whose moment has come, by id (shown or not).
	var out := {}
	var m := gs.map
	if m == null or m.player == null or G.player.is_empty(): return out
	var p: Dictionary = G.player
	if gs.window != null:
		if gs.window_name == "worldmap": out["worldmap"] = true
		if gs.window_name == "loot": out["search"] = true
		return out      # everything else waits until the window is closed
	_on_map += POLL
	out["move"] = true
	if seen("move"): out["interact"] = true
	if m.in_combat:
		out["combat"] = true
		if m.combat.round_no >= 2: out["focus"] = true
	else:
		if seen("interact") and _on_map > 40.0: out["save"] = true
		if seen("save") and _near_exit(m, 9): out["exit"] = true
		if float(p.get("hp", 1)) <= Rules.max_hp(p) * 0.5: out["hurt"] = true
		if seen("interact") and _on_map > 20.0 and Rules.weapon_inst(p) != null: out["aim"] = true
		if seen("interact") and m.darkness() > 12 and G.count_item(p, "flashlight") > 0 and not bool(G.state.get("lamp_on", false)): out["lamp"] = true
		if int(p.get("unspent_skill", 0)) > 0 or int(p.get("unspent_perk", 0)) > 0: out["level"] = true
		var a10: Dictionary = gs.hud._a10
		for k in ["food", "water", "rest"]:
			if a10.has(k) and a10[k]["cell"].visible and int(a10[k]["stage"]) >= 1: out["needs"] = true
	var n := 0      # things in the pack, stacks counted piece by piece
	for it in p.get("inv", []): n += int(it.get("n", 1))
	if _inv0 < 0: _inv0 = n
	elif n > _inv0: out["inventory"] = true
	var inst = Rules.weapon_inst(p)
	if inst != null and String(Rules.weapon(p).get("ammo", "")) != "" and int(inst.get("ammo", 0)) <= 0: out["ammo"] = true
	return out

func _near_exit(m: MapView, dist: int) -> bool:
	var t: Vector2i = m.player.hex
	for e in m.def.get("exits", []):
		if String(e.get("to", "world")) != "world": continue
		var r := Rect2i(int(e["x"]), int(e["y"]), int(e.get("w", 1)), int(e.get("h", 1))).grow(dist)
		if r.has_point(t): return true
	return false
