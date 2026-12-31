extends Node2D
## Draws things once before they are needed. The graphics driver builds a shader when it draws with it for the first time, and some
## (AMD) build it again for every NEW NUMBER of instances of a MultiMesh: a tenth of a second each time, in the middle of a fight.
## So: a MultiMesh of ours always has the same number of instances, those not in use have a transform of zeros, and it is drawn here
## with just that number while the map fades in, in the light of a lamp and without one, too faint to be seen.
##   const Warmup = preload("res://scripts/world/warmup.gd")
##   Warmup.draw(map, [node, ..])            MultiMeshInstance2D nodes; their own contents stay as they are
## Used by ext/blood.gd and ext/sky.gd. Measuring tool: tests/hitch.gd.
var left := 6

static func draw(map, nodes: Array) -> void:
	if map.player == null or DisplayServer.get_name() == "headless": return
	var box = map.get_node_or_null("warm")
	if box == null:
		box = load("res://scripts/world/warmup.gd").new()
		box.name = "warm"
		box.position = map.player.position
		map.add_child(box)
		var lamp := PointLight2D.new()
		var im := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		im.fill(Color.WHITE)
		lamp.texture = ImageTexture.create_from_image(im)
		lamp.energy = 0.01
		lamp.range_item_cull_mask = 1
		box.add_child(lamp)
	box.left = 6
	for src in nodes:
		for lit in [true, false]:
			var nd := MultiMeshInstance2D.new()
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_2D
			mm.use_colors = src.multimesh.use_colors
			mm.use_custom_data = src.multimesh.use_custom_data
			mm.mesh = src.multimesh.mesh
			mm.instance_count = src.multimesh.instance_count
			for i in mm.instance_count: mm.set_instance_transform_2d(i, Transform2D(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO))
			mm.set_instance_transform_2d(0, Transform2D(Vector2(4, 0), Vector2(0, 4), Vector2.ZERO))
			if mm.use_colors: mm.set_instance_color(0, Color(0.3, 0.3, 0.3, 0.004))
			if mm.use_custom_data: mm.set_instance_custom_data(0, Color(0, 1, 1, 0))
			nd.multimesh = mm
			nd.material = src.material
			nd.texture = src.texture
			nd.light_mask = 1 if lit else 0
			box.add_child(nd)

func _process(_dt: float) -> void:
	left -= 1
	if left <= 0: queue_free()
