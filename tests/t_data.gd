extends Node
## Data script test (headless):  godot --headless --path . -- --test=t_data
## 1. collects every condition and effect string in data/ (all DB categories, maps, start.json),
## 2. compiles each one with Expression exactly like G.eval and checks that every called function exists on G
##    with a matching number of arguments,
## 3. evaluates all conditions ("if", "req") against a fresh player: they must run without an error.
## Prints "DATA OK" only when nothing failed. Owner: testing. See docs/TESTING.md.
var main

const COND_KEYS := ["if", "req"]
const EFFECT_KEYS := ["do", "fail_do", "read_do", "first_enter", "on_enter", "enter", "on_death", "use"]
const TEXT_KEYS := ["text", "desc", "log", "name", "title", "req_fail", "used_text", "else", "barks", "unlock", "good", "bad", "look", "short"]
const BUILTINS := ["abs", "absf", "absi", "min", "max", "mini", "maxi", "minf", "maxf", "clamp", "clampi", "clampf", "floor", "ceil", "round",
	"int", "float", "str", "bool", "sign", "pow", "sqrt", "randi", "randf", "randi_range", "randf_range", "snapped", "lerp", "fmod", "posmod",
	"is_nan", "typeof", "len", "String", "Vector2", "Vector2i", "Color", "Array", "Dictionary"]

const KEYWORDS := ["and", "or", "not", "in", "if", "else", "true", "false", "null"]

var _exprs: Array = []        # [file, id, where, kind ("cond" | "effect"), text]
var _errors := 0
var _warnings := 0
var _methods := {}            # G method name -> [min args, max args]

func _fail(x: Array, msg: String) -> void:
	_errors += 1
	print("DATA ERROR %s [%s] %s: %s   in: %s" % [x[0], x[1], x[2], msg, String(x[4]).substr(0, 110)])

func _warn(x: Array, msg: String) -> void:
	_warnings += 1
	print("DATA WARN  %s [%s] %s: %s   in: %s" % [x[0], x[1], x[2], msg, String(x[4]).substr(0, 110)])

func _ready() -> void:
	await get_tree().process_frame
	for m in G.get_method_list():
		var n: int = (m["args"] as Array).size()
		_methods[m["name"]] = [n - (m["default_args"] as Array).size(), n]
	_collect()
	var conds := 0
	for x in _exprs:
		if x[3] == "cond": conds += 1
	print("DATA collected %d expressions (%d conditions, %d effects)" % [_exprs.size(), conds, _exprs.size() - conds])
	var good: Array = _compile_all()
	_run_conditions(good)
	print("DATA summary: %d expressions, %d errors, %d warnings" % [_exprs.size(), _errors, _warnings])
	if _errors == 0 and _exprs.size() > 0: print("DATA OK")
	else: print("DATA FAILED")
	get_tree().quit()

# ---------------------------------------------------------------- collecting
func _collect() -> void:
	for cat in DB.CATS:
		var files: Array = []
		if FileAccess.file_exists("res://data/%s.json" % cat): files.append("res://data/%s.json" % cat)
		var dir := "res://data/%s" % cat
		if DirAccess.dir_exists_absolute(dir):
			var fs := Array(DirAccess.get_files_at(dir))
			fs.sort()
			for f in fs:
				if String(f).ends_with(".json"): files.append(dir + "/" + String(f))
		for path in files:
			var d = DB.read_json(path)
			if not (d is Dictionary):
				_errors += 1
				print("DATA ERROR %s: file does not parse as a JSON object" % path)
				continue
			for id in d: _walk(d[id], String(path).trim_prefix("res://"), String(id), "", "")
	if DirAccess.dir_exists_absolute("res://data/maps"):
		var ms := Array(DirAccess.get_files_at("res://data/maps"))
		ms.sort()
		for f in ms:
			if not String(f).ends_with(".json"): continue
			var d = DB.read_json("res://data/maps/" + String(f))
			if not (d is Dictionary):
				_errors += 1
				print("DATA ERROR data/maps/%s: file does not parse as a JSON object" % f)
				continue
			_walk(d, "data/maps/" + String(f), String(f).get_basename(), "", "")
	var st = DB.read_json("res://data/start.json", {})
	if st is Dictionary: _walk(st, "data/start.json", "start", "", "")

func _walk(node, file: String, id: String, where: String, key: String) -> void:
	if node is Dictionary:
		for k in node:
			_walk(node[k], file, id, (where + "." if where != "" else "") + String(k), String(k))
	elif node is Array:
		for i in (node as Array).size():
			var v = node[i]
			var label := str(i)
			if v is Dictionary and v.get("id") is String: label = v["id"]
			_walk(v, file, id, (where + "." if where != "" else "") + label, key)
	elif node is String:
		if COND_KEYS.has(key): _exprs.append([file, id, where, "cond", node])
		elif EFFECT_KEYS.has(key): _exprs.append([file, id, where, "effect", node])
		elif not TEXT_KEYS.has(key) and _looks_like_call(node): _exprs.append([file, id, where, "effect", node])

func _looks_like_call(s: String) -> bool:
	var t := s.strip_edges()
	var p := t.find("(")
	if p <= 0 or not t.ends_with(")"): return false
	var n := t.substr(0, p)
	return n.is_valid_identifier() and _methods.has(n) and G.has_method(n) and not n.begins_with("_")

# ---------------------------------------------------------------- compiling
func _calls(s: String) -> Array:
	## [[function name, number of arguments]] for every call that is not a method call on a value.
	var out: Array = []
	var n := s.length()
	var i := 0
	var stack: Array = []          # open brackets: [call index or -1, has content]
	var ident := ""
	var ident_dot := false
	var prev := ""                 # previous significant character
	var gap := false               # whitespace since the last identifier character
	while i < n:
		var ch := s[i]
		if ch == "'" or ch == "\"":
			i += 1
			while i < n and s[i] != ch:
				if s[i] == "\\": i += 1
				i += 1
			i += 1
			if stack.size() > 0: stack[-1][1] = true
			ident = ""; prev = "'"; gap = false
			continue
		if ch == "_" or (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ident != "" and not gap and ch >= "0" and ch <= "9"):
			if gap: ident = ""
			gap = false
			if ident == "": ident_dot = prev == "."
			ident += ch
			if stack.size() > 0: stack[-1][1] = true
			prev = ch
			i += 1
			continue
		if ch == " " or ch == "\t" or ch == "\n":
			gap = true
			i += 1
			continue
		gap = false
		if ch == "(":
			if ident != "" and not ident_dot and not KEYWORDS.has(ident):
				out.append([ident, 0])
				stack.append([out.size() - 1, false])
			else:
				stack.append([-1, false])
		elif ch == "[" or ch == "{":
			stack.append([-1, false])
		elif ch == ")" or ch == "]" or ch == "}":
			if stack.size() > 0:
				var top: Array = stack.pop_back()
				if int(top[0]) >= 0 and top[1]: out[int(top[0])][1] += 1
				if stack.size() > 0: stack[-1][1] = true
		elif ch == ",":
			if stack.size() > 0 and int(stack[-1][0]) >= 0:
				out[int(stack[-1][0])][1] += 1
				stack[-1][1] = false
				ident = ""; prev = ch
				i += 1
				continue
		if stack.size() > 0 and ch != "(" and ch != "[" and ch != "{": stack[-1][1] = true
		ident = ""
		prev = ch
		i += 1
	return out

func _compile_all() -> Array:
	## Returns the entries that parsed and only call known functions: [[entry, Expression]].
	var good: Array = []
	var seen := {}
	for x in _exprs:
		var text: String = x[4]
		if text.strip_edges() == "":
			if x[3] == "effect": _warn(x, "empty effect string")
			continue
		var e := Expression.new()
		if e.parse(text) != OK:
			_fail(x, "does not parse (%s)" % e.get_error_text())
			continue
		var ok := true
		for c in _calls(text):
			var fn: String = c[0]
			if not G.has_method(fn):
				if BUILTINS.has(fn): continue
				_fail(x, "%s() does not exist on G" % fn)
				ok = false
			elif _methods.has(fn):
				var lo: int = _methods[fn][0]
				var hi: int = _methods[fn][1]
				if int(c[1]) < lo or int(c[1]) > hi:
					_fail(x, "%s() takes %s argument(s), got %d" % [fn, str(lo) if lo == hi else "%d to %d" % [lo, hi], int(c[1])])
					ok = false
		if ok:
			good.append([x, e])
			seen[text] = true
	return good

# ---------------------------------------------------------------- running the conditions
func _fresh_player() -> void:
	G.reset()
	G.state["player"] = G.new_player({"name": "Tester", "background": DB.backgrounds.keys()[0] if DB.backgrounds.size() > 0 else "",
		"tags": ["pistols", "medicine", "persuasion"]})

func _run_conditions(good: Array) -> void:
	var ran := 0
	var done := {}
	for g in good:
		var x: Array = g[0]
		if x[3] != "cond" or done.has(x[4]): continue
		done[x[4]] = true
		_fresh_player()
		var e: Expression = g[1]
		var r = e.execute([], G, false)
		ran += 1
		if e.has_execute_failed():
			_fail(x, "condition fails at run time (%s)" % e.get_error_text())
		elif r == null:
			_warn(x, "condition returns nothing (it calls an effect that has no result, so it always counts as false)")
	G.reset()
	print("DATA evaluated %d distinct conditions against a fresh player" % ran)
