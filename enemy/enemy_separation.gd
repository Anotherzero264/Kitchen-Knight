extends RefCounted


static func get_push(body: Node2D, radius: float) -> Vector2:
	var push := Vector2.ZERO
	var radius_squared := radius * radius

	for neighbor in body.get_tree().get_nodes_in_group(&"enemy"):
		var other := neighbor as Node2D
		if other == null or other == body:
			continue

		var offset := body.global_position - other.global_position
		var distance_squared := offset.length_squared()
		if distance_squared >= radius_squared:
			continue

		if distance_squared < 0.0001:
			var comes_first := body.get_instance_id() < other.get_instance_id()
			push += Vector2.LEFT if comes_first else Vector2.RIGHT
			continue

		var distance := sqrt(distance_squared)
		push += (offset / distance) * (1.0 - distance / radius)

	return push.limit_length(1.0)
