extends Node3D
## What you see while you hold something: xvfb-run ... res://hold_review.tscn -- --lab [kind]
var g: Game
func _ready() -> void:
	g = Game.new()
	add_child(g)
	for c in g.get_children():
		if c.get_script() and String(c.get_script().resource_path).ends_with("lab.gd"): c.queue_free()
	var p := g.player
	for i in 20: await get_tree().process_frame
	p.global_position = Vector3(0, .05, -12)
	var q := Prop.make("Shield", Vector3(-.4, 1.4, -13.2), g)
	for i in 5: await get_tree().process_frame
	p.holding = q
	q.take()
	p.limbs.eye.add_exception(q)
	for i in 45: await get_tree().process_frame
	for i in 4: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("res://../review/tmp/hold.png")
	print("LAB saved")
	get_tree().quit()
