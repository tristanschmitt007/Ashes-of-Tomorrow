extends Node
## Tool, not a test: writes the generated places as JSON so that tools/placement.py can look at them.
##   timeout 300 ~/tools/godot --headless --path . -- --test=dump_maps --out=/tmp/maps [--wild=6] [--levels=1]
## Every location without a hand-made map is built by Sites.build() (pure: nothing is stored in a save), and --wild=n adds
## n wilderness maps per region from MapGen. --levels=1 adds the first underground level of every place that has one.
const Sites = preload("res://scripts/systems/sites.gd")
const MapGen = preload("res://scripts/systems/mapgen.gd")
var main

func _arg(name: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return def

func _write(dir: String, id: String, def: Dictionary) -> void:
	var f := FileAccess.open("%s/%s.json" % [dir, id], FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify(def))
	f.close()

func _ready() -> void:
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	var dir := _arg("out", "/tmp/maps")
	DirAccess.make_dir_recursive_absolute(dir)
	var n := 0
	var ids: Array = DB.locations.keys()
	ids.sort()
	for loc_id in ids:
		if Sites.hand_map(loc_id) != "" or not Sites.can_enter(loc_id): continue
		var def := Sites.build(loc_id)
		if def.is_empty(): continue
		def["_gen"] = String(Sites.conf(loc_id).get("gen", ""))
		_write(dir, String(def["id"]), def)
		n += 1
		if int(_arg("levels", "0")) > 0 and Sites.levels(loc_id) > 0:
			var lv := Sites.build_level(loc_id, 1)
			if not lv.is_empty():
				lv["_gen"] = "level"
				_write(dir, String(lv.get("id", "s_%s_L1" % loc_id)), lv)
				n += 1
	var wild := int(_arg("wild", "0"))
	if wild > 0:
		var regs: Array = DB.regions.keys()
		regs.sort()
		for rid in regs:
			for i in wild:
				var def := MapGen.wilderness(1000 + i * 77 + String(rid).hash() % 1000, String(rid), {})
				def["_gen"] = "wild"
				_write(dir, "wild_%s_%d" % [rid, i], def)
				n += 1
	print("DUMP OK: %d maps -> %s" % [n, dir])
	get_tree().quit(0)
