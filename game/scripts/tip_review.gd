extends Node3D
## Does each kind get its line when it first comes at you?  godot --headless ... res://tip_review.tscn -- --lab
func _ready() -> void:
	var g := Game.new()
	add_child(g)
	for c in g.get_children():
		if c.get_script() and String(c.get_script().resource_path).ends_with("lab.gd"): c.queue_free()
	for i in 10: await get_tree().physics_frame
	for k: String in Foes.ALL:
		var e := g.spawn([[0, -10]], false, k)
		e.dummy = true
		e.wait = 99
		g.player.global_position = Vector3(0, .05, -4)
		g.player.hp = 100
		await get_tree().physics_frame
		e.to_state(Clockman.S.FIGHT)
		g._meeting(.1)
		g.auto = false
		print("LAB tip ", k, ": ", g.tip())
		g.auto = true
		e.die(Vector3.ZERO, "test")
	get_tree().quit()
