class_name TrackView
extends Control
## Top of the screen: the rails ahead, as seen through the driver's front window.
## Drawn from the SAME TrainMotion the physics uses, so a curve you see is a curve you feel.

const SPEED := 14.0  # world units per second of travel
const NEAR_Z := 3.0
const CAM_H := 2.2
const GAUGE := 1.5

var motion: TrainMotion
var t := 0.0
var preview_sec := 3.0
var sway := 0.0  # small sideways shift of the cab with the train
var scenery := "city"


func _process(_delta: float) -> void:
	queue_redraw()


func _project(x: float, y: float, z: float, horizon: float, focal: float) -> Vector2:
	return Vector2(size.x * 0.5 + (x - sway * 0.2) * focal / z, horizon + (CAM_H - y) * focal / z)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var horizon := h * 0.38
	var focal := w * 0.55
	var sky_top := Color("8ec5f2")
	var sky_bottom := Color("dceefa")
	var ground := Color("8fae6b")
	match scenery:
		"river":
			ground = Color("5f95c2")
		"rush":
			sky_top = Color("f4b77a")
			sky_bottom = Color("fde7c8")
			ground = Color("9aa38a")
		"suburb":
			ground = Color("9cbf74")
	# Sky + ground
	draw_rect(Rect2(0, 0, w, horizon), sky_bottom)
	draw_rect(Rect2(0, 0, w, horizon * 0.55), sky_top.lerp(sky_bottom, 0.3))
	draw_rect(Rect2(0, horizon, w, h - horizon), ground)
	if motion == null:
		_draw_cab_frame(w, h)
		return

	# Track centerline: integrate curvature ahead in time.
	var steps := 48
	var dt := preview_sec / steps
	var x := 0.0
	var heading := 0.0
	var centers: Array[Vector3] = []  # (x, z, time)
	for i in steps + 1:
		var tt := t + i * dt
		var z := NEAR_Z + i * dt * SPEED
		centers.append(Vector3(x, z, tt))
		heading += motion.curvature(tt) * dt * 0.9
		x += heading * SPEED * dt
	# Fade the far end into haze so the preview distance reads clearly.
	var haze := Color(sky_bottom, 0.0)

	# Ballast bed
	var bed_l := PackedVector2Array()
	var bed_r := PackedVector2Array()
	for c in centers:
		bed_l.append(_project(c.x - GAUGE * 1.1, 0, c.y, horizon, focal))
		bed_r.append(_project(c.x + GAUGE * 1.1, 0, c.y, horizon, focal))
	var bed := PackedVector2Array(bed_l)
	for i in range(bed_r.size() - 1, -1, -1):
		bed.append(bed_r[i])
	if bed.size() >= 3:
		draw_colored_polygon(bed, Color("8b847a"))

	# Sleepers every 1.2 units of travel (they scroll toward you as the train moves).
	var spacing := 1.2 / SPEED
	var ts := ceilf(t / spacing) * spacing
	while ts < t + preview_sec:
		var c := _center_at(centers, ts)
		if c != Vector3.INF:
			var p1 := _project(c.x - GAUGE * 0.75, 0, c.y, horizon, focal)
			var p2 := _project(c.x + GAUGE * 0.75, 0, c.y, horizon, focal)
			draw_line(p1, p2, Color("5b4a3a"), maxf(1.0, 60.0 / c.y))
		ts += spacing

	# Rails
	for side in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for c in centers:
			pts.append(_project(c.x + side * GAUGE * 0.5, 0.05, c.y, horizon, focal))
		for i in pts.size() - 1:
			var z: float = centers[i].y
			draw_line(pts[i], pts[i + 1], Color("d9dde2"), maxf(1.5, 22.0 / z), true)

	# Rail joints ("katan-koton") as yellow marks
	for tj in motion.joint_times(t, t + preview_sec):
		var c := _center_at(centers, tj)
		if c == Vector3.INF:
			continue
		var p1 := _project(c.x - GAUGE * 0.6, 0.06, c.y, horizon, focal)
		var p2 := _project(c.x + GAUGE * 0.6, 0.06, c.y, horizon, focal)
		draw_line(p1, p2, UI.YELLOW, maxf(2.0, 40.0 / c.y), true)

	# Catenary poles along the line
	var pole_every := 1.6
	var first := ceilf(t / pole_every) * pole_every
	var tp := first
	while tp < t + preview_sec:
		var c := _center_at(centers, tp)
		if c != Vector3.INF:
			for side in [-1.0, 1.0]:
				var base := _project(c.x + side * 2.4, 0, c.y, horizon, focal)
				var top := _project(c.x + side * 2.4, 5.0, c.y, horizon, focal)
				draw_line(base, top, Color("6b7280"), maxf(1.0, 30.0 / c.y))
		tp += pole_every

	# Station platform at the end of the ride
	var end_t := motion.level.duration
	if end_t < t + preview_sec + 0.5:
		var c0 := _center_at(centers, maxf(end_t - 1.2, t))
		var c1 := _center_at(centers, minf(end_t + 1.0, t + preview_sec))
		if c0 != Vector3.INF and c1 != Vector3.INF:
			for side in [-1.0, 1.0]:
				var poly := PackedVector2Array([
					_project(c0.x + side * 1.3, 0.9, c0.y, horizon, focal),
					_project(c0.x + side * 3.5, 0.9, c0.y, horizon, focal),
					_project(c1.x + side * 3.5, 0.9, c1.y, horizon, focal),
					_project(c1.x + side * 1.3, 0.9, c1.y, horizon, focal)])
				draw_colored_polygon(poly, Color("cfd4d9"))
				draw_line(poly[0], poly[3], UI.YELLOW, 3.0)

	# Passing express on the next track
	for e in motion.level.events:
		if int(e.type) != LevelData.Ev.EXPRESS:
			continue
		var te: float = e.t
		if te < t - 0.5 or te > t + preview_sec:
			continue
		var c := _center_at(centers, maxf(te, t + 0.05))
		if c == Vector3.INF:
			continue
		var side := -3.2 * float(e.dir)
		var r := Rect2(_project(c.x + side - 1.2, 3.0, c.y, horizon, focal), Vector2.ZERO)
		r = r.expand(_project(c.x + side + 1.2, 0.2, c.y, horizon, focal))
		draw_rect(r, Color("e9eef2"))
		draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.55), Vector2(r.size.x, r.size.y * 0.1)), Color("c0392b"))
		draw_rect(Rect2(r.position + Vector2(r.size.x * 0.1, r.size.y * 0.12), Vector2(r.size.x * 0.8, r.size.y * 0.3)), Color("3b4a5a"))

	# Red signal before an emergency stop
	for e in motion.level.events:
		if int(e.type) == LevelData.Ev.EMERGENCY and e.t - t < 2.0 and e.t > t - e.len:
			var blink := int(Time.get_ticks_msec() / 200) % 2 == 0
			draw_circle(Vector2(w * 0.82, horizon - h * 0.12), h * 0.05, Color("ff3b30") if blink else Color("5a1a16"))

	# Haze at the far end
	draw_rect(Rect2(0, horizon - 2, w, h * 0.06), Color(sky_bottom, 0.55))
	_draw_curve_arrow(w, h)
	_draw_cab_frame(w, h)


func _center_at(centers: Array[Vector3], tt: float) -> Vector3:
	for i in centers.size() - 1:
		var a := centers[i]
		var b := centers[i + 1]
		if tt >= a.z and tt <= b.z:
			var f := (tt - a.z) / maxf(b.z - a.z, 0.0001)
			return Vector3(lerpf(a.x, b.x, f), lerpf(a.y, b.y, f), tt)
	return Vector3.INF


func _draw_curve_arrow(w: float, h: float) -> void:
	## Big friendly arrow when a curve is coming (rails already show it; this helps beginners).
	var e := motion.upcoming_event(t, preview_sec)
	if e.is_empty() or int(e.type) != LevelData.Ev.CURVE:
		return
	var bend := -float(e.dir)  # rails bend opposite to the push
	var c := Vector2(w * 0.5 + bend * w * 0.3, h * 0.24)
	var s := h * 0.1
	var col := Color(1, 0.65, 0.2, 0.9)
	draw_line(c + Vector2(-bend * s, s), c + Vector2(-bend * s, 0), col, s * 0.35, true)
	draw_line(c + Vector2(-bend * s, 0), c + Vector2(bend * s * 0.4, 0), col, s * 0.35, true)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(bend * s * 1.1, 0), c + Vector2(bend * s * 0.3, -s * 0.5), c + Vector2(bend * s * 0.3, s * 0.5)]), col)


func _draw_cab_frame(w: float, h: float) -> void:
	## Frame of the driver's window, so it reads as part of the train, not a UI sticker.
	var frame := Color("2b3138")
	var t_px := h * 0.06
	draw_rect(Rect2(0, 0, w, t_px), frame)
	draw_rect(Rect2(0, h - t_px * 0.6, w, t_px * 0.6), frame)
	draw_rect(Rect2(0, 0, t_px, h), frame)
	draw_rect(Rect2(w - t_px, 0, t_px, h), frame)
	# center pillar between the two front panes
	draw_rect(Rect2(w * 0.5 - t_px * 0.25, 0, t_px * 0.5, h), frame)
	# rounded inner corners
	for corner in [Vector2(t_px, t_px), Vector2(w - t_px, t_px)]:
		draw_circle(corner, t_px * 0.6, frame)
	# wiper resting on the left pane
	draw_line(Vector2(w * 0.1, h * 0.93), Vector2(w * 0.3, h * 0.86), Color("1b1f24"), 3.0, true)
	# glass glare
	draw_line(Vector2(w * 0.62, h * 0.12), Vector2(w * 0.72, h * 0.12 + h * 0.3), Color(1, 1, 1, 0.12), w * 0.03)
