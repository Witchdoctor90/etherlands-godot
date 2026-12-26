extends RefCounted
## The pictures an outfit brings with it. Its areas are drawn at the size of their reach,
## pixel for pixel with the world, so they are never stretched.


## Appears, then loops until its time is out. A strip that only loops has no "appear" frames.
static func lasting(world: Node, sprite: String, where: Vector2, time: float, appear := 0) -> AnimatedSprite2D:
	var data := SpriteLibrary.entry(sprite)
	var total := int(data["frames"])
	var frames := SpriteFrames.new()
	for part: Array in [["appear", 0, appear, false], ["default", appear, total, true]]:
		if not frames.has_animation(part[0]):
			frames.add_animation(part[0])
		frames.set_animation_speed(part[0], maxf(float(data["fps"]), 1.0))
		frames.set_animation_loop(part[0], part[3])
		for i in range(part[1], part[2]):
			frames.add_frame(part[0], SpriteLibrary.frame(sprite, i))
	var node := AnimatedSprite2D.new()
	node.sprite_frames = frames
	node.position = where
	world.add_child(node)
	if appear > 0:
		node.play(&"appear")
		node.animation_finished.connect(node.play.bind(&"default"), CONNECT_ONE_SHOT)
	else:
		node.play(&"default")
	if time > 0:
		var clock := node.create_tween()
		clock.tween_interval(time - 0.3)
		clock.tween_property(node, "modulate:a", 0.0, 0.3)
		clock.tween_callback(node.queue_free)
	return node
