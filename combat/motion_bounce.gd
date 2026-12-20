extends RefCounted


static func reflect_after_slide(body: CharacterBody2D, remaining_velocity: Vector2) -> Vector2:
	if remaining_velocity.is_zero_approx():
		return remaining_velocity

	for index in body.get_slide_collision_count():
		var normal := body.get_slide_collision(index).get_normal()
		if remaining_velocity.normalized().dot(normal) < -0.3:
			remaining_velocity = remaining_velocity.bounce(normal)

	return remaining_velocity
