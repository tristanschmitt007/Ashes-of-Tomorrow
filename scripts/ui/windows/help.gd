extends Control
## Help: controls and a short rules primer. arg: "controls" (default) | "rules".

const PAGES := ["controls", "rules"]
const PAGE_NAME := {"controls": "CONTROLS", "rules": "RULES IN SHORT"}

var _text: RichTextLabel
var _scroll: ScrollContainer
var _tabs := {}                     # page -> Button
var page := "controls"

func open(gs, arg) -> void:
	var w := UI.make_window("HELP", Vector2(1040, 800), gs.close_window)
	add_child(w["root"])
	var i := 2
	for p in PAGES:
		var b := UI.button(PAGE_NAME[p], show_page.bind(p), 190)
		b.toggle_mode = true
		w["header"].add_child(b)
		w["header"].move_child(b, i)
		i += 1
		_tabs[p] = b
	_text = UI.rich("", 17, true)
	_scroll = UI.scroll(_text)
	w["body"].add_child(_scroll)
	show_page(str(arg) if PAGES.has(str(arg)) else "controls")

func show_page(p: String) -> void:
	page = p
	for k in _tabs:
		_tabs[k].set_pressed_no_signal(k == p)
		_tabs[k].modulate = Color(1.15, 1.15, 1.0) if k == p else Color(0.46, 0.46, 0.44)
	_text.text = _controls() if p == "controls" else _rules()
	_scroll.scroll_vertical = 0

func _h(t: String) -> String:
	return "[font_size=22]%s[/font_size]\n" % UI.col(t, UI.BRASS)

func _keys(rows: Array) -> String:
	var out := ""
	for r in rows:
		out += "%s %s\n" % [UI.col(String(r[0]).rpad(22), UI.AMBER), r[1]]
	return out

func _controls() -> String:
	## Every key and mouse action the game reads (A40: collected from the input handlers of game_screen.gd,
	## world/ext/pathing.gd, world/ext/survival.gd, systems/mutations.gd and the windows). Keep it in step with them.
	var t := _h("MOUSE")
	t += _keys([
		["Left click", "Walk there. On a person: talk. On a door, crate, switch: use it."],
		["", "On a body: search it. On an enemy: attack."],
		["Hold left button", "Keep walking towards the cursor."],
		["W A S D", "Walk yourself: up, left, down and right on the screen. Two keys together go along the tiles."],
		["Shift", "The other pace while held, or for one click: walk if you run, run if you walk."],
		["Right click", "Look at whatever is under the cursor."],
		["Hold right button", "With a weapon in your hand: raise it and aim at the cursor, also while you walk."],
		["", "A left click then attacks whoever is under the cursor. That starts the fight."],
		["Mouse wheel", "Zoom in and out."],
		["Middle button drag", "Move the camera."],
		["Arrow keys", "Move the camera.  Home brings it back to you."]])
	t += "\n" + _h("ACTIONS")
	t += _keys([
		["E", "Use what is in reach: a door, a crate, a body, somebody to talk to."],
		["G", "Walk or run. Walking is slower and quieter."],
		["Ctrl", "Sneak on or off (not during a fight)."],
		["L or F", "Flashlight on or off, if you carry one. It lights your way and gives you away."],
		["B", "Attack mode: the next click attacks anyone, hostile or not."],
		["V or Q", "FOCUS: aimed shots at the target under the cursor."],
		["R", "Reload the weapon in your hands."],
		["X", "Swap between your two weapons."],
		["N", "Non-lethal blows on or off (melee and unarmed only)."],
		["1 to 9", "Use the ability with that number on the ability bar."],
		["", "If it needs a target: left click picks it, right click or Esc calls it off."],
		["Space or Enter", "End your turn in a fight."]])
	t += "\n" + _h("SCREENS")
	t += _keys([
		["I   C   M", "Inventory.  Character.  Mutations."],
		["J   P   K", "Journal.  Companions.  Crafting."],
		["T   H", "Rest and wait.  Medical: wounds and treatment."],
		["Tab", "Map of the area."],
		["Esc", "Menu, or close the open window."]])
	t += "\n" + _h("INSIDE THE SCREENS")
	t += _keys([
		["Talking", "1 to 9 and 0 pick an answer. Up and Down choose, Enter or Space confirms"],
		["", "(or shows the whole text at once). Page Up, Page Down, Home, End scroll."],
		["", "Esc says goodbye where that is possible."],
		["FOCUS", "1 to 6 add a body part. Backspace takes the last one back. D marks the"],
		["", "last one as the decisive shot. Enter attacks. V or Q closes."],
		["Inventory", "Double click uses or wears a thing, or takes off what you wear."],
		["", "Right click opens its menu. Drag things onto slots or onto companions."],
		["Barter", "Click moves one. Shift + click moves ten. Right click moves all."],
		["Character", "Shift + click on a skill button moves five points at once."],
		["Journal", "1 to 6 switch the tabs. J closes. Up and Down walk the faction list."],
		["Map of the area", "Wheel or + and - zoom. Drag moves it. Home centres on you. Tab closes."],
		["World map", "Click travels. Wheel zooms. Drag with any button moves the map."],
		["", "Esc stops the journey, or takes you back into the place you stand at."],
		["Terminals, keypads", "A to G pick a line of a terminal. Digits, Backspace and Enter work a keypad."]])
	t += "\n" + _h("GAME")
	t += _keys([
		["F5", "Quicksave (not during a fight)."],
		["F9", "Load the quicksave."],
		["F12", "Save a screenshot."],
		["Esc", "During the ending: skip it."]])
	return t

func _rules() -> String:
	var ap := Rules.max_ap(G.player) if not G.player.is_empty() else 0
	var t := _h("MOVING AROUND")
	t += "Outside a fight the world runs in real time. Click where you want to go; your character finds the way. Leaving through a gate or over the edge of a map takes you to the next place or out to the world map. Time passes while you walk, wait and travel, and with it come day and night, weather, hunger and thirst.\n\n"
	t += "The weather matters, for you and for everybody else out there. In fog, rain, snow and sand people see less far and shots over a distance go wide; rain, wind and snow cover the sound of your steps. Ash and sand need a mask, a radstorm needs a roof. Rest the pointer on the clock to read what the present weather does. Under a roof none of it counts.\n\n"
	t += _h("COMBAT AND ACTION POINTS")
	t += "A fight is fought in turns on a hex grid. Everybody acts in order of initiative. On your turn you spend [color=#ffb648]action points (AP)[/color]"
	t += (": you have %d each turn" % ap) if ap > 0 else ""
	t += " (5 plus half your Agility, changed by gear and mutations).\n"
	t += "  - One step costs 1 AP. Heavy mutations can raise that.\n"
	t += "  - An attack costs what the weapon says, usually 3 to 5 AP. Reloading and using a door or a crate cost 2 AP.\n"
	t += "  - Space ends your turn. AP you do not use are lost.\n"
	t += "Your chance to hit is your weapon skill, minus distance, the target's armour class, cover between you and darkness. It never falls below 5% or rises above 95%. The fight ends when no enemy is left standing, or when you press FLEE while no enemy can see you.\n\n"
	t += _h("AIMED SHOTS: FOCUS")
	t += "Press V (or the AIM button) with a target in sight to open FOCUS. There you queue attacks at single body parts and see the chance and the AP cost of each before you commit. An aimed attack costs 1 AP more than a plain one and is harder to land, but it pays:\n"
	for p in ["head", "eyes", "arms", "hands", "legs"]:
		var d: Dictionary = Rules.PARTS[p]
		var fx: Array = ["-%d%% to hit" % int(d["pen"]), "damage x%s" % str(d["mult"])]
		if d.has("crit"): fx.append("+%d%% critical chance" % int(d["crit"]))
		if d.has("status"): fx.append("can cause: %s" % DB.statuses.get(d["status"], {}).get("name", String(d["status"]).replace("_", " ")).to_lower())
		t += "  - %s %s\n" % [UI.col(String(d["name"]).rpad(7), UI.AMBER), ", ".join(fx)]
	t += "A plain attack goes for the torso: no penalty, normal damage.\n\n"
	t += _h("SNEAKING")
	t += "Press Ctrl to sneak. You move at about half speed, and the better your Stealth, the closer you can come before anyone notices you. An attack on somebody who has not noticed you deals half again as much damage and is far more likely to be a critical hit. Sneaking ends when a fight starts that you did not start yourself.\n\n"
	t += _h("SAVING")
	t += "F5 writes the quicksave, F9 loads it. The game also saves by itself every time you enter a place (slot AUTOSAVE). From the menu (Esc) you can save into twelve named slots and load or delete any of them. You cannot save during a fight.\n\n"
	t += _h("STAYING ALIVE")
	t += "Hunger, thirst and fatigue grow with time; eat, drink and rest before they start to hurt you. Radiation builds up in bad places and only medicine takes it away. How harsh all this is, and how hard fights are, can be changed under SETTINGS at any time."
	return t
