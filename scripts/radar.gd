extends Control
## Radar: player-centred, north-rotating top-down display.

var jet: Node3D


func _draw() -> void:
	if jet == null or not is_instance_valid(jet):
		return
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.42
	draw_circle(c, r + 7.0, Color(0.02, 0.04, 0.07, 0.82))
	draw_circle(c, r, Color(0.04, 0.1, 0.15, 0.92))
	for rr in [0.33, 0.66, 1.0]:
		draw_arc(c, r * rr, 0.0, TAU, 64, Color(0.2, 0.55, 0.75, 0.28), 1.0)
	draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), Color(0.2, 0.55, 0.75, 0.18), 1.0)
	draw_line(c + Vector2(0, -r), c + Vector2(0, r), Color(0.2, 0.55, 0.75, 0.18), 1.0)

	var yaw: float = jet.global_transform.basis.get_euler().y
	var range_m := 2200.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		var rel: Vector3 = e.global_position - jet.global_position
		rel = rel.rotated(Vector3.UP, -yaw)
		var p := Vector2(rel.x, rel.z) / range_m * r
		if p.length() > r:
			p = p.normalized() * r
		draw_circle(c + p, 3.2, Color(1.0, 0.25, 0.2, 0.95))
	for m in get_tree().get_nodes_in_group("enemy_missiles"):
		if not is_instance_valid(m):
			continue
		var rel: Vector3 = m.global_position - jet.global_position
		rel = rel.rotated(Vector3.UP, -yaw)
		var p := Vector2(rel.x, rel.z) / range_m * r
		if p.length() > r:
			p = p.normalized() * r
		draw_circle(c + p, 2.0, Color(1.0, 0.55, 0.1, 0.95))

	draw_colored_polygon(
		PackedVector2Array([c + Vector2(0, -6), c + Vector2(4.5, 5), c + Vector2(-4.5, 5)]),
		Color(1, 1, 1, 0.95)
	)
	var north := Vector2(0, -1).rotated(-yaw)
	draw_string(ThemeDB.fallback_font, c + north * (r - 12.0) - Vector2(4.0, 0.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.7, 0.9, 1.0, 0.85))
