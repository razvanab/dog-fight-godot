extends Control
## Full-screen drawing layer: gun crosshair, virtual stick indicator, enemy
## markers, lock diamond, dodge rings and hit marker.

var hud: Node

const STICK_RADIUS := 46.0  # px from screen centre for a full stick deflection


func _draw() -> void:
        if hud == null or hud.jet == null or not is_instance_valid(hud.jet):
                return
        var jet: Node3D = hud.jet
        var centre := size * 0.5

        # Gun crosshair: where the nose points, projected onto the screen.
        var cross := centre
        if hud.camera != null:
                var nose: Vector3 = jet.global_position - jet.global_transform.basis.z * 900.0
                if not hud.camera.is_position_behind(nose):
                        cross = hud.camera.unproject_position(nose)
        draw_arc(cross, 14.0, 0.0, TAU, 24, Color(1, 1, 1, 0.45), 1.2)
        draw_circle(cross, 1.6, Color(1, 1, 1, 0.8))

        # Hit marker
        if hud.hit_marker_time > 0.0:
                var a: float = clampf(hud.hit_marker_time / 0.25, 0.0, 1.0)
                var col := Color(1.0, 0.9, 0.4, a)
                for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
                        draw_line(cross + d * 6.0, cross + d * 14.0, col, 2.0)

        # Enemy markers: small red diamonds for anything in front and within 2.5 km.
        if hud.camera != null:
                for e in get_tree().get_nodes_in_group("enemies"):
                        if not is_instance_valid(e):
                                continue
                        if hud.camera.is_position_behind(e.global_position):
                                continue
                        if jet.global_position.distance_to(e.global_position) > 2500.0:
                                continue
                        var sp: Vector2 = hud.camera.unproject_position(e.global_position)
                        if sp.x < -20.0 or sp.x > size.x + 20.0 or sp.y < -20.0 or sp.y > size.y + 20.0:
                                continue
                        var marker := Color(1.0, 0.3, 0.22, 0.8)
                        draw_polyline(PackedVector2Array([
                                sp + Vector2(0, -6), sp + Vector2(6, 0), sp + Vector2(0, 6),
                                sp + Vector2(-6, 0), sp + Vector2(0, -6),
                        ]), marker, 1.5)

        # Lock diamond and target readout
        var target: Node3D = jet.lock_target
        if target != null and is_instance_valid(target) and hud.camera != null:
                if not hud.camera.is_position_behind(target.global_position):
                        var sp: Vector2 = hud.camera.unproject_position(target.global_position)
                        var progress: float = jet.lock_progress
                        var col := Color(1.0, 0.22, 0.18, 0.95) if jet.locked else Color(1, 1, 1, 0.7)
                        var rr := 26.0
                        var pts := PackedVector2Array([
                                sp + Vector2(0, -rr), sp + Vector2(rr, 0), sp + Vector2(0, rr),
                                sp + Vector2(-rr, 0), sp + Vector2(0, -rr),
                        ])
                        draw_polyline(pts, col, 2.0)
                        if not jet.locked:
                                draw_arc(sp, rr + 7.0, -PI * 0.5, -PI * 0.5 + TAU * progress, 32, Color(1, 0.6, 0.1, 0.9), 3.0)
                        var hp: float = float(target.get("health"))
                        var max_hp: float = float(target.get("max_health"))
                        var bar_w := 70.0
                        var bar_pos := sp + Vector2(-bar_w * 0.5, rr + 14.0)
                        draw_rect(Rect2(bar_pos, Vector2(bar_w, 5.0)), Color(0, 0, 0, 0.55))
                        draw_rect(Rect2(bar_pos, Vector2(bar_w * clampf(hp / max_hp, 0.0, 1.0), 5.0)), Color(1, 0.3, 0.2, 0.9))
                        var dist := jet.global_position.distance_to(target.global_position)
                        draw_string(ThemeDB.fallback_font, sp + Vector2(-30.0, rr + 34.0), "%d m" % int(dist), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.85))

        # Missile dodge rings
        if jet.dodge_active:
                var p: float = jet.dodge_progress
                var outer := lerpf(230.0, 55.0, p)
                var inner := lerpf(24.0, 55.0, p)
                var col := Color(1.0, 0.15, 0.1, 0.95) if jet.dodge_window else Color(1.0, 0.85, 0.3, 0.8)
                draw_arc(centre, outer, 0.0, TAU, 64, col, 3.0)
                draw_arc(centre, inner, 0.0, TAU, 48, col, 3.0)

        # Virtual stick indicator (mouse + keys); hidden while paused.
        if not get_tree().paused and jet.has_method("stick_marker"):
                _draw_stick(jet, centre)


func _draw_stick(jet: Node3D, centre: Vector2) -> void:
        var ring := Color(1, 1, 1, 0.22)
        draw_arc(centre, STICK_RADIUS, 0.0, TAU, 48, ring, 1.2)
        draw_line(centre + Vector2(-8, 0), centre + Vector2(8, 0), ring, 1.0)
        draw_line(centre + Vector2(0, -8), centre + Vector2(0, 8), ring, 1.0)
        var m: Vector2 = jet.stick_marker()
        var p := centre + Vector2(m.x, -m.y) * STICK_RADIUS
        var col := Color(1.0, 0.55, 0.1, 0.95)
        if m.length() > 0.01:
                draw_line(centre, p, Color(1.0, 0.55, 0.1, 0.45), 1.5)
        draw_arc(p, 7.0, 0.0, TAU, 20, col, 2.0)
        draw_circle(p, 2.0, col)
