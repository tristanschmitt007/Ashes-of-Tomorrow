extends Control
## Branching dialogue. arg: {id, actor (Actor or character dict, optional), prop (Dictionary, optional)}
## Format: docs/ARCHITECTURE.md section 5. Additions of wave 3 (all optional, old files work unchanged):
##   dialogue  shared: true     many speakers use it: `once` lines are remembered per speaker instead of per dialogue
##             barks: [text | {if, text}]   lines the speaker says above the head when the player is near (bark_line)
##   node      text: ""         prints nothing (a hub that only offers its lines again)
##   option    dumb_text        wording for INT <= 3 of a line that both voices may use
##   texts     {rumour} {region} {Region} {place} {faction} {Faction} {about} {hazard} {rule} {daytime}, besides {name} {bg}
## Checks: `skill` / `attr` lines show their requirement; a line the character cannot pass is disabled unless it has
## `fail`. The outcome is written into the conversation. `cost` is only taken when the line succeeds.
## Keys: 1-9 and 0 (also the number pad) answer, Up / Down + Enter choose, Space or a click finishes the typing,
## PgUp / PgDn / Home / End read back, Esc takes a plain goodbye when one is offered.
## Script API used by talk data (scripts/core/game.gd, block A27): talks(), days_since_talk(), voice(n), in_region(id),
## npc_faction(), npc_rep(), npc_standing(), npc_member(), mut_view(), npc_flag(k), npc_num(k), npc_set(k, v), rumour(scope), ...

const C_PASS := Color("ffd24a")          # tagged line the character can carry
const C_RISK := Color("ff9a55")          # check that will fail (the line can still be tried: it has `fail`)
const C_OLD := Color("36b26a")           # earlier replies in the scrollback
const C_GOOD := Color("b6ff6a")
const PORTRAIT_SHADER := "
shader_type canvas_item;
// Keeps the 192 px terminal portraits crisp at any window size: texel edges stay sharp (one screen pixel of
// smoothing), the scanlines baked into the art (every second row at 79 %) are undone and drawn again per screen pixel.
uniform float lines = 1.0;
const vec3 LO = vec3(0.008, 0.045, 0.022);
void fragment() {
	vec2 ts = TEXTURE_PIXEL_SIZE;
	vec2 p = UV / ts - 0.5;
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 w = max(fwidth(UV / ts), vec2(0.0001));
	vec2 k = clamp((f - 0.5) / w + 0.5, 0.0, 1.0);
	float fix = abs(1.0 / ts.y - 192.0) < 0.5 ? 1.0 : 0.0;
	vec3 c00 = textureLod(TEXTURE, (i + vec2(0.5, 0.5)) * ts, 0.0).rgb;
	vec3 c10 = textureLod(TEXTURE, (i + vec2(1.5, 0.5)) * ts, 0.0).rgb;
	vec3 c01 = textureLod(TEXTURE, (i + vec2(0.5, 1.5)) * ts, 0.0).rgb;
	vec3 c11 = textureLod(TEXTURE, (i + vec2(1.5, 1.5)) * ts, 0.0).rgb;
	float odd = mod(i.y, 2.0) > 0.5 ? 1.0 : 0.0;
	vec3 top = mix(c00, c10, k.x);
	vec3 bot = mix(c01, c11, k.x);
	top = mix(top, LO + (top - LO) / 0.79, fix * odd);
	bot = mix(bot, LO + (bot - LO) / 0.79, fix * (1.0 - odd));
	vec3 c = mix(top, bot, k.y);
	float row = mod(floor(FRAGCOORD.y), 3.0);
	c *= mix(1.0, row < 1.0 ? 0.80 : 1.04, lines * fix);
	COLOR = vec4(c, 1.0) * COLOR;
}
"

var _gs
var _dlg: Dictionary
var _id := ""
var _actor = null
var _c: Dictionary = {}                  # character dict of the speaker ({} for terminals and voices)
var _text: RichTextLabel
var _opts: VBoxContainer
var _portrait: TextureRect
var _name: Label
var _sub: RichTextLabel
var _hint: Label
var _cur: Array = []                     # offered lines, in the order shown: [option, index in the node, enabled, passes its check]
var _btns: Array = []
var _node_id := ""
var _history := ""                       # the whole conversation as shown (bbcode)
var _log: Array = []                     # scrollback entries {k: "npc" | "pc" | "note", sp, text, col}
var _fresh := 0                          # entries from here on belong to the newest exchange and are shown bright
var _sel := -1                           # line marked with Up / Down
var _shared := false
var last_check := {}                     # {what, need, have, passed} of the line chosen last ({} = it had no check)
var trail: Array = []                    # node ids in the order the talk went through them (openings with `goto` included)

# ================================================================ helpers that also work without a window
static func region_name(lower := true) -> String:
	var n := String(DB.regions.get(G.here_region(), {}).get("name", "these parts"))
	return ("the " + n.substr(4)) if (lower and n.begins_with("The ")) else n

static func faction_name(lower := true) -> String:
	var n := String(DB.factions.get(G.npc_faction(), {}).get("name", "nobody"))
	return ("the " + n.substr(4)) if (lower and n.begins_with("The ")) else n

static func place_name() -> String:
	if G.mapview != null and is_instance_valid(G.mapview) and String(G.mapview.def.get("name", "")) != "": return String(G.mapview.def["name"])
	return String(DB.locations.get(String(G.state.get("map", "")), {}).get("name", "this place"))

static func daytime() -> String:
	var h := G.hour()
	return "morning" if (h >= 5 and h < 12) else ("afternoon" if h < 18 and h >= 12 else ("evening" if h >= 18 and h < 22 else "night"))

static func _pick(lines, salt: int) -> String:
	## One line of a list, always the same one for the same speaker (G.voice).
	if not (lines is Array) or lines.is_empty(): return ""
	return String(lines[(G.voice(lines.size() * 7 + salt) + salt) % lines.size()])

static func fmt(text: String) -> String:
	## G.fmt plus the placeholders of talk: region, place, faction, rumour and the lines of data/rumours.json.
	var t := G.fmt(text)
	if t.find("{") < 0: return t
	if t.find("{cv_") >= 0: t = G.car_lib().fill(t, G.npc())      # travelling traders: next stop, pay, wares (scripts/systems/caravans.gd)
	if t.find("{op_") >= 0: t = G._fronts().fill(t)                  # the posts between the factions (scripts/systems/fronts.gd)
	var td: Dictionary = G.talk_data()
	var reg: Dictionary = (td.get("regions", {}) as Dictionary).get(G.here_region(), {}) if td.get("regions") is Dictionary else {}
	if t.find("{rumour}") >= 0: t = t.replace("{rumour}", G.fmt(String(G.ctx.get("rumour", ""))))
	if t.find("{about}") >= 0: t = t.replace("{about}", _pick(reg.get("about", []), 0))
	if t.find("{hazard}") >= 0: t = t.replace("{hazard}", _pick(reg.get("hazard", []), 1))
	if t.find("{rule}") >= 0:
		var fs: Dictionary = td.get("factions", {}) if td.get("factions") is Dictionary else {}
		var fb: Dictionary = fs.get(G.npc_faction(), fs.get("", {}))
		t = t.replace("{rule}", _pick(fb.get("rule", []), 2))
	return t.replace("{region}", region_name()).replace("{Region}", region_name(false)).replace("{place}", place_name()) \
		.replace("{faction}", faction_name()).replace("{Faction}", faction_name(false)).replace("{daytime}", daytime())

static func bark_line(c: Dictionary) -> String:
	## A line for the bubble over a character's head: `barks` of the character's dialogue, else of the actor template.
	## Entries are texts or {if, text}; lines whose condition holds right now are preferred.
	var src = DB.dialogues.get(String(c.get("dialogue", "")), {}).get("barks", [])
	if not (src is Array) or src.is_empty(): src = DB.actors.get(String(c.get("tpl", "")), {}).get("barks", [])
	if not (src is Array) or src.is_empty(): return ""
	var keep: Dictionary = G.ctx
	G.ctx = {"actor": c, "prop": {}}
	var plain: Array = []
	var special: Array = []
	for b in src:
		if b is String: plain.append(b)
		elif b is Dictionary and String(b.get("text", "")) != "":
			if not b.has("if"): plain.append(b["text"])
			elif G.eval(b["if"]): special.append(b["text"])
	var pool: Array = special if (not special.is_empty() and (plain.is_empty() or randf() < 0.6)) else plain
	var out := fmt(String(pool.pick_random())) if not pool.is_empty() else ""
	G.ctx = keep
	return out

# ================================================================ window
func open(gs, arg) -> void:
	_gs = gs
	_id = arg["id"]
	_dlg = DB.dialogues.get(_id, {})
	_actor = arg.get("actor")
	if _actor is Dictionary: _c = _actor
	elif _actor != null and is_instance_valid(_actor) and _actor.get("c") is Dictionary: _c = _actor.c
	_shared = bool(_dlg.get("shared", false))
	G.ctx = {"actor": _c, "prop": arg.get("prop", {}), "dlg": _id}
	var mem: Dictionary = G.npc_mem()                # greetings change on later visits: talks(), days_since_talk()
	G.ctx["talks"] = int(mem.get("talks", 0))
	G.ctx["since"] = maxi(0, G.day() - int(mem.get("day", G.day())))
	mem["talks"] = int(mem.get("talks", 0)) + 1
	mem["day"] = G.day()
	_build(arg)
	var start := "start"
	var st = _dlg.get("start", "start")
	if st is Array:
		for e in st:
			if G.eval(e.get("if", "")):
				start = e["to"]; break
	elif st is String: start = st
	_goto(start)

func _build(arg) -> void:
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.35); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(dim)
	var fr := UI.frame(22)
	fr.anchor_left = 0.5; fr.anchor_right = 0.5; fr.anchor_top = 1.0; fr.anchor_bottom = 1.0
	fr.offset_left = -630; fr.offset_right = 630; fr.offset_top = -590; fr.offset_bottom = -20
	add_child(fr)
	var h := UI.hbox(16)
	fr.add_child(h)
	# ---- left: portrait, name, standing, keys
	var left := UI.vbox(6)
	left.custom_minimum_size = Vector2(240, 0)
	var ps := UI.screen(8)
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_SCALE
	_portrait.custom_minimum_size = Vector2(224, 224)
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = PORTRAIT_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_portrait.material = sm
	ps.add_child(_portrait)
	left.add_child(ps)
	_name = UI.label("", 22, UI.BRASS, "condb")
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_name)
	_sub = UI.rich("", 14, true)
	_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(_sub)
	left.add_child(UI.spacer(0, 0, true))
	_hint = UI.label("1-9  answer\nSpace  finish the line\nPgUp PgDn  read back\nEsc  take your leave", 13, UI.GREEN_DIM, "mono")
	var hm := MarginContainer.new()
	hm.add_theme_constant_override("margin_left", 10)
	hm.add_theme_constant_override("margin_bottom", 8)
	hm.add_child(_hint)
	left.add_child(hm)
	h.add_child(left)
	# ---- right: the conversation, then the answers
	var right := UI.vbox(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ts := UI.screen(16)
	ts.custom_minimum_size = Vector2(0, 240)
	ts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text = UI.rich("", 19, false)
	_text.scroll_following = true
	_text.mouse_filter = Control.MOUSE_FILTER_STOP
	_text.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT: _skip_typing())
	ts.add_child(_text)
	right.add_child(ts)
	var os := UI.screen(10)
	os.custom_minimum_size = Vector2(0, 236)
	_opts = UI.vbox(1)
	os.add_child(UI.scroll(_opts))
	right.add_child(os)
	h.add_child(right)
	var who: String = _dlg.get("name", _c.get("name", "") if not _c.is_empty() else arg.get("prop", {}).get("name", ""))
	_name.text = who
	var por: String = _dlg.get("portrait", _c.get("portrait", "") if not _c.is_empty() else "computer")
	_set_portrait(por)
	_sub.text = _standing()

func _set_portrait(por: String) -> void:
	var tex = DB.tex("portraits/%s.png" % por) if por != "" else null
	if tex == null: tex = DB.tex("portraits/computer.png")
	_portrait.texture = tex

func _standing() -> String:
	## Under the name: whom the speaker answers to, what the player is to them, how they take a visible mutation.
	## Only for people whose allegiance is certain (own faction key, faction team, or a resident with a shared dialogue).
	if _c.is_empty(): return ""
	var f := G.npc_faction()
	var certain := _shared or DB.factions.has(String(_c.get("faction", ""))) or DB.factions.has(String(_c.get("team", ""))) \
		or DB.factions.has(String(DB.actors.get(String(_c.get("tpl", "")), {}).get("faction", "")))
	if f == "" or not certain: return ""
	var fd: Dictionary = DB.factions[f]
	var lv: int = G.npc_standing()                   # A29: Hunted .. Exalted (reputation, visible mutations, a worn uniform)
	var out := "[center]" + UI.col(String(fd.get("name", f)).to_upper(), UI.GREEN_DIM)
	out += "\n" + UI.col(String(G.fac_sys().level_name(lv)), UI.RED if lv < 0 else (C_GOOD if lv > 0 else UI.GREEN))
	var title := String(G.fac_sys().title(f))
	if title != "" and G.member(f): out += "\n" + UI.col(title, UI.GREEN)
	var mv := G.mut_view()
	if mv != 0:
		out += "\n" + UI.col(["Your mutation is loathed here.", "Your mutation draws stares.", "", "Your mutation is welcome here.", "Your mutation is honoured here."][clampi(mv, -2, 2) + 2],
			UI.RED if mv < 0 else C_GOOD)
	return out + "[/center]"

# ================================================================ nodes
func _node_text(n: Dictionary) -> String:
	var t = n.get("text", "")
	if t is Array:
		for e in t:
			if e is String: return e
			if G.eval(e.get("if", "")): return e.get("text", "")
		return ""
	return String(t)

func _line(o: Dictionary, dumb: bool) -> String:
	return fmt(String(o["dumb_text"] if (dumb and o.has("dumb_text")) else o.get("text", "...")))

func _once_key(node_id: String, idx: int) -> String: return "dlg_%s_%s_%d" % [_id, node_id, idx]

func _once_used(node_id: String, idx: int) -> bool:
	if _shared: return bool((G.npc_mem().get("once", {}) as Dictionary).get("%s#%d" % [node_id, idx], false))
	return bool(G.flag(_once_key(node_id, idx)))

func _once_mark(node_id: String, idx: int) -> void:
	if _shared:
		var mem: Dictionary = G.npc_mem()
		if not (mem.get("once") is Dictionary): mem["once"] = {}
		mem["once"]["%s#%d" % [node_id, idx]] = true
	else: G.state["flags"][_once_key(node_id, idx)] = true

func _goto(node_id: String) -> void:
	if node_id == "end" or node_id == "":
		_gs.close_window(); return
	if node_id == "barter":
		var a = _actor
		_gs.close_window()
		_gs.open_window("barter", {"actor": a})
		return
	var nodes: Dictionary = _dlg.get("nodes", {})
	if not nodes.has(node_id):
		push_error("Dialogue %s: missing node %s" % [_id, node_id])
		_gs.close_window(); return
	_node_id = node_id
	trail.append(node_id)
	var n: Dictionary = nodes[node_id]
	G.run(n.get("do"))
	if _gs.window != self: return           # an effect replaced this window
	var txt := fmt(_node_text(n))
	if n.has("portrait"): _set_portrait(String(n["portrait"]))
	if txt != "": _log.append({"k": "npc", "sp": String(n.get("speaker", _name.text)), "text": txt})
	_render()
	if n.has("goto"):
		_goto(n["goto"]); return
	_show_options(n, node_id)

func _show_options(n: Dictionary, node_id: String) -> void:
	for c in _opts.get_children(): c.queue_free()
	_cur = []
	_btns = []
	_sel = -1
	var dumb: bool = G.attr("INT") <= 3
	var has_dumb := false
	for o in n.get("options", []):
		if o.get("dumb", false): has_dumb = true
	var idx := -1
	for o in n.get("options", []):
		idx += 1
		if o.get("dumb", false) and not dumb: continue
		if dumb and has_dumb and not o.get("dumb", false) and not o.get("any", false): continue
		if o.has("if") and not G.eval(o["if"]): continue
		if o.get("once", false) and _once_used(node_id, idx): continue
		var ok := true
		var passes := true
		var tag := ""
		var tip := PackedStringArray()
		if o.has("tag"): tag += "[%s] " % o["tag"]
		if o.has("skill"):
			var nm := String(DB.skills.get(o["skill"][0], {}).get("name", o["skill"][0]))
			var have := G.skill(o["skill"][0])
			tag += "[%s %d] " % [nm, int(o["skill"][1])]
			tip.append("%s: you have %d, this takes %d." % [nm, have, int(o["skill"][1])])
			if have < int(o["skill"][1]): passes = false
		if o.has("attr"):
			var nm := String(DB.attrs.get(o["attr"][0], {}).get("name", o["attr"][0]))
			var have := G.attr(o["attr"][0])
			tag += "[%s %d] " % [nm, int(o["attr"][1])]
			tip.append("%s: you have %d, this takes %d." % [nm, have, int(o["attr"][1])])
			if have < int(o["attr"][1]): passes = false
		if not passes:
			if o.has("fail"): tip.append("You can try anyway. It will go badly.")
			else: ok = false
		if o.has("cost"):
			tag += "[%d tokens] " % int(o["cost"])
			if G.money() < int(o["cost"]):
				ok = false
				tip.append("You carry %d tokens." % G.money())
		var b := UI.screen_button("%d. %s%s" % [_cur.size() + 1, tag, UI.plain(_line(o, dumb))], _choose.bind(o, idx), 17)
		b.disabled = not ok
		if tag != "" and ok: b.add_theme_color_override("font_color", C_PASS if passes else C_RISK)
		if not tip.is_empty(): b.tooltip_text = "\n".join(tip)
		_opts.add_child(b)
		_btns.append(b)
		_cur.append([o, idx, ok, passes])
	var usable := false
	for e in _cur:
		if e[2]: usable = true
	if not usable:                           # nothing to say, or nothing the character can afford or carry: never lock the player in
		var b := UI.screen_button("%d. %s" % [_cur.size() + 1, "[End]" if _cur.is_empty() else "[Leave]"], func(): _gs.close_window(), 17)
		_opts.add_child(b)
		_btns.append(b)
		_cur.append([{"to": "end"}, -1, true, true])

func _choose(o: Dictionary, idx: int) -> void:
	if idx < 0:
		_gs.close_window(); return
	var dumb: bool = G.attr("INT") <= 3
	_fresh = _log.size()
	_log.append({"k": "pc", "text": _line(o, dumb)})
	if o.get("once", false): _once_mark(_node_id, idx)
	var passed := true
	var what := PackedStringArray()
	last_check = {}
	if o.has("skill"):
		var have := G.skill(o["skill"][0])
		what.append("%s %d" % [DB.skills.get(o["skill"][0], {}).get("name", o["skill"][0]), int(o["skill"][1])])
		passed = have >= int(o["skill"][1])
		last_check = {"what": String(o["skill"][0]), "need": int(o["skill"][1]), "have": have, "passed": passed}
	if o.has("attr"):
		var have := G.attr(o["attr"][0])
		what.append("%s %d" % [DB.attrs.get(o["attr"][0], {}).get("name", o["attr"][0]), int(o["attr"][1])])
		if have < int(o["attr"][1]):
			passed = false
			last_check = {"what": String(o["attr"][0]), "need": int(o["attr"][1]), "have": have, "passed": false}
		elif last_check.is_empty(): last_check = {"what": String(o["attr"][0]), "need": int(o["attr"][1]), "have": have, "passed": true}
	if not passed:                           # a failed check costs nothing: the price is only taken when the line succeeds
		_log.append({"k": "note", "text": "[%s: failed]" % ", ".join(what), "col": UI.RED})
		Audio.sfx("ui_error")
		G.run(o.get("fail_do"))
		if _gs.window != self: return
		_goto(o.get("fail", "end"))
		return
	if o.has("cost") and int(o["cost"]) > 0:
		if G.money() < int(o["cost"]):
			_log.append({"k": "note", "text": "[You do not have %d tokens.]" % int(o["cost"]), "col": UI.RED})
			_render()
			return
		G.pay(int(o["cost"]))
		_log.append({"k": "note", "text": "[%d tokens paid]" % int(o["cost"]), "col": UI.AMBER})
		Audio.sfx("coins")
	if not what.is_empty():
		_log.append({"k": "note", "text": "[%s: success]" % ", ".join(what), "col": C_GOOD})
		var key := "chk_%s_%s_%d" % [_id, _node_id, idx]
		if not G.flag(key):
			G.state["flags"][key] = true
			G.add_xp(int(o["skill"][1]) / 2 if o.has("skill") else 15)
	G.run(o.get("do"))
	if _gs.window != self: return
	_goto(o.get("to", "end"))

# ================================================================ scrollback
func _render() -> void:
	var out := PackedStringArray()
	for i in _log.size():
		var e: Dictionary = _log[i]
		var old := i < _fresh
		match String(e["k"]):
			"npc":
				var sp := String(e.get("sp", ""))
				var s := (UI.col(sp.to_upper() + ":", UI.BRASS.darkened(0.3) if old else UI.BRASS) + " ") if sp != "" else ""
				out.append(s + (UI.col(UI.plain(String(e["text"])), C_OLD) if old else UI.stress(String(e["text"]))))
			"pc":
				out.append(UI.col("> " + UI.plain(String(e["text"])), UI.GREEN_DIM.darkened(0.2) if old else UI.GREEN_DIM))
			_:
				var col: Color = e.get("col", UI.GREEN_DIM)
				out.append(UI.col(UI.plain(String(e["text"])), col.darkened(0.35) if old else col))
	_history = "\n\n".join(out)
	_text.text = _history
	G.type_out(_text)                        # settings: text speed (types the new lines out)

func _skip_typing() -> bool:
	## Shows the rest of the line at once. Returns true when something was still being typed.
	if _text.visible_characters < 0: return false
	var tw = _text.get_meta("type_tw") if _text.has_meta("type_tw") else null
	if tw is Tween and tw.is_valid(): tw.kill()
	_text.visible_characters = -1
	return true

func _scroll(pages: float) -> void:
	var sb := _text.get_v_scroll_bar()
	if sb == null: return
	if absf(pages) > 50.0: sb.value = sb.max_value if pages > 0 else 0.0
	else: sb.value += sb.page * pages

# ================================================================ keys
func _mark(i: int) -> void:
	_sel = i
	for j in _btns.size():
		var b: Button = _btns[j]
		if not is_instance_valid(b): continue
		b.add_theme_stylebox_override("normal", UI.flat(Color(0.08, 0.3, 0.15, 0.7), UI.GREEN_DIM, 1, 5) if j == i else UI.flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 5))
		if j == i:
			var sc := b.get_parent().get_parent() as ScrollContainer
			if sc != null: sc.ensure_control_visible(b)

func _step(d: int) -> void:
	var n := _cur.size()
	if n == 0: return
	var i := _sel
	for _k in n:
		i = (i + d + n) % n if i >= 0 else (0 if d > 0 else n - 1)
		if _cur[i][2]:
			_mark(i); return

func _pick_line(i: int) -> bool:
	if i < 0 or i >= _cur.size() or not _cur[i][2]: return false
	Audio.sfx("ui_click")
	_choose(_cur[i][0], int(_cur[i][1]))
	return true

func _goodbye() -> int:
	## Index of a line that simply ends the talk (no check, no price, no effect), or -1.
	for i in range(_cur.size() - 1, -1, -1):
		var o: Dictionary = _cur[i][0]
		if _cur[i][2] and String(o.get("to", "end")) == "end" and not (o.has("do") or o.has("skill") or o.has("attr") or o.has("cost")): return i
	return -1

func _input(ev: InputEvent) -> void:
	if not (ev is InputEventKey) or not ev.pressed or ev.echo: return
	if _gs == null or _gs.window != self: return
	var k: int = ev.keycode
	var handled := true
	if k >= KEY_1 and k <= KEY_9: _pick_line(k - KEY_1)
	elif k >= KEY_KP_1 and k <= KEY_KP_9: _pick_line(k - KEY_KP_1)
	elif k == KEY_0 or k == KEY_KP_0: _pick_line(9)
	elif k == KEY_UP: _step(-1)
	elif k == KEY_DOWN: _step(1)
	elif k == KEY_PAGEUP: _scroll(-0.8)
	elif k == KEY_PAGEDOWN: _scroll(0.8)
	elif k == KEY_HOME: _scroll(-100.0)
	elif k == KEY_END: _scroll(100.0)
	elif k == KEY_SPACE or k == KEY_ENTER or k == KEY_KP_ENTER:
		if not _skip_typing():
			if _sel >= 0: _pick_line(_sel)
			elif _cur.size() == 1: _pick_line(0)
	elif k == KEY_ESCAPE:
		if not _skip_typing():
			var g := _goodbye()
			if g >= 0: _pick_line(g)
			else:
				_hint.text = "This one you cannot walk away from.\nPick an answer."
				_hint.add_theme_color_override("font_color", UI.AMBER)
	else: handled = false
	if handled: get_viewport().set_input_as_handled()
