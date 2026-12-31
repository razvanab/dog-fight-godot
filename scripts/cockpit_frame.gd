extends Control
## Cockpit overlay: dark canopy frame and dashboard drawn beneath the HUD
## panels while the cockpit camera is active. Placeholder art, built in code.

var camera_rig: Node3D


func _draw() -> void:
	if camera_rig == null or not is_instance_valid(camera_rig) or not camera_rig.is_cockpit():
		return
	var w := size.x
	var h := size.y
	var frame := Color(0.05, 0.055, 0.06, 0.985)
	var edge := Color(0.32, 0.35, 0.38, 0.9)
	# Glass tint
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.55, 0.7, 0.85, 0.06))
	# Canopy pillars tapering in from the top corners.
	var pillar_top := w * 0.085
	var pillar_mid := w * 0.15
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 0), Vector2(pillar_top, 0), Vector2(pillar_mid, h * 0.5), Vector2(0, h * 0.6),
	]), frame)
	draw_colored_polygon(PackedVector2Array([
		Vector2(w, 0), Vector2(w - pillar_top, 0), Vector2(w - pillar_mid, h * 0.5), Vector2(w, h * 0.6),
	]), frame)
	# Canopy arch across the top.
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.045), Vector2(w * 0.5, h * 0.085), Vector2(0, h * 0.045),
	]), frame)
	# Dashboard with a lip highlight.
	var dash_y := h * 0.78
	var lip := PackedVector2Array([
		Vector2(0, dash_y + h * 0.04), Vector2(w * 0.2, dash_y - h * 0.01), Vector2(w * 0.5, dash_y - h * 0.045),
		Vector2(w * 0.8, dash_y - h * 0.01), Vector2(w, dash_y + h * 0.04),
	])
	var dash := PackedVector2Array(lip)
	dash.append(Vector2(w, h))
	dash.append(Vector2(0, h))
	draw_colored_polygon(dash, frame)
	draw_polyline(lip, edge, 2.0)
	# Centre display and two round gauges.
	var mfd := Rect2(w * 0.5 - w * 0.055, dash_y - h * 0.03, w * 0.11, h * 0.09)
	draw_rect(mfd, Color(0.02, 0.05, 0.07))
	draw_rect(Rect2(mfd.position + Vector2(4, 4), mfd.size - Vector2(8, 8)), Color(0.1, 0.45, 0.5, 0.9), false, 1.5)
	var c := mfd.get_center()
	draw_arc(c, mfd.size.y * 0.32, 0.0, TAU, 32, Color(0.1, 0.55, 0.6, 0.7), 1.0)
	draw_line(c + Vector2(-mfd.size.y * 0.32, 0), c + Vector2(mfd.size.y * 0.32, 0), Color(0.1, 0.55, 0.6, 0.5), 1.0)
	draw_circle(c + Vector2(6, -4), 2.0, Color(1, 0.3, 0.2))
	draw_circle(c + Vector2(-10, 8), 2.0, Color(1, 0.3, 0.2))
	for i in 2:
		var gx := 0.33 if i == 0 else 0.67
		var gc := Vector2(w * gx, dash_y + h * 0.06)
		var gr := h * 0.04
		draw_circle(gc, gr + 3.0, Color(0.1, 0.11, 0.12))
		draw_circle(gc, gr, Color(0.03, 0.04, 0.05))
		draw_arc(gc, gr * 0.8, PI, TAU, 24, Color(0.9, 0.9, 0.85, 0.5), 1.0)
		var ang := PI + (0.35 + 0.4 * i) * PI
		draw_line(gc, gc + Vector2(cos(ang), sin(ang)) * gr * 0.75, Color(1, 0.55, 0.1), 2.0)
