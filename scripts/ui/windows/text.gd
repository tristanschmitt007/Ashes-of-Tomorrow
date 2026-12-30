extends Control
## Simple document / message reader. arg: {title, text}
func open(gs, arg) -> void:
	var w := UI.make_window(String(arg.get("title", "")).to_upper(), Vector2(760, 520), gs.close_window)
	add_child(w["root"])
	var r := UI.rich(String(arg.get("text", "")), 18, true)
	w["body"].add_child(UI.scroll(r))
