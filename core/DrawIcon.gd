class_name DrawIcon
extends Control
## Simple vector icons drawn in code (no image assets needed).

@export_enum("stickman", "strap", "lock", "gear", "train") var kind := "stickman"
var main_color := Color("2f3b52")
var accent_color := Color("d94a4a")
var line_color := UI.INK


static func make(p_kind: String, p_size: float, p_main := Color("2f3b52"), p_accent := Color("d94a4a")) -> DrawIcon:
	var d := DrawIcon.new()
	d.kind = p_kind
	d.main_color = p_main
	d.accent_color = p_accent
	d.custom_minimum_size = Vector2(p_size, p_size)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return d


func _draw() -> void:
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) * 0.5
	match kind:
		"stickman":
			_stickman(o, s)
		"strap":
			_strap(o, s)
		"lock":
			_lock(o, s)
		"gear":
			_gear(o, s)
		"train":
			_train(o, s)


func _stickman(o: Vector2, s: float) -> void:
	var w := s * 0.06
	var head := o + Vector2(s * 0.5, s * 0.2)
	draw_circle(head, s * 0.12, Color("f6d7b8"))
	draw_arc(head, s * 0.12, 0, TAU, 32, line_color, w * 0.5, true)
	# suit body
	var body := PackedVector2Array([
		o + Vector2(s * 0.36, s * 0.34), o + Vector2(s * 0.64, s * 0.34),
		o + Vector2(s * 0.62, s * 0.66), o + Vector2(s * 0.38, s * 0.66)])
	draw_colored_polygon(body, main_color)
	draw_line(o + Vector2(s * 0.5, s * 0.35), o + Vector2(s * 0.5, s * 0.55), accent_color, w * 1.2, true)
	# legs & arms
	draw_line(o + Vector2(s * 0.44, s * 0.66), o + Vector2(s * 0.4, s * 0.92), line_color, w, true)
	draw_line(o + Vector2(s * 0.56, s * 0.66), o + Vector2(s * 0.6, s * 0.92), line_color, w, true)
	draw_line(o + Vector2(s * 0.37, s * 0.38), o + Vector2(s * 0.24, s * 0.6), line_color, w, true)
	draw_line(o + Vector2(s * 0.63, s * 0.38), o + Vector2(s * 0.78, s * 0.14), line_color, w, true)


func _strap(o: Vector2, s: float) -> void:
	var w := s * 0.07
	draw_line(o + Vector2(s * 0.1, s * 0.12), o + Vector2(s * 0.9, s * 0.12), Color("c9d1d9"), w * 1.3, true)
	draw_line(o + Vector2(s * 0.5, s * 0.12), o + Vector2(s * 0.5, s * 0.45), main_color, w * 1.6, true)
	draw_arc(o + Vector2(s * 0.5, s * 0.66), s * 0.2, 0, TAU, 48, Color.WHITE, w * 1.4, true)
	draw_arc(o + Vector2(s * 0.5, s * 0.66), s * 0.2, 0, TAU, 48, line_color, w * 0.3, true)


func _lock(o: Vector2, s: float) -> void:
	var w := s * 0.08
	draw_arc(o + Vector2(s * 0.5, s * 0.42), s * 0.18, PI, TAU, 24, main_color, w, true)
	draw_line(o + Vector2(s * 0.32, s * 0.42), o + Vector2(s * 0.32, s * 0.5), main_color, w, true)
	draw_line(o + Vector2(s * 0.68, s * 0.42), o + Vector2(s * 0.68, s * 0.5), main_color, w, true)
	draw_rect(Rect2(o + Vector2(s * 0.24, s * 0.5), Vector2(s * 0.52, s * 0.36)), main_color)
	draw_circle(o + Vector2(s * 0.5, s * 0.66), s * 0.05, Color.WHITE)


func _gear(o: Vector2, s: float) -> void:
	var c := o + Vector2(s, s) * 0.5
	for i in 8:
		var a := i * TAU / 8.0
		draw_line(c + Vector2.from_angle(a) * s * 0.2, c + Vector2.from_angle(a) * s * 0.4, main_color, s * 0.14)
	draw_circle(c, s * 0.3, main_color)
	draw_circle(c, s * 0.12, accent_color)


func _train(o: Vector2, s: float) -> void:
	var body := Rect2(o + Vector2(s * 0.15, s * 0.15), Vector2(s * 0.7, s * 0.6))
	draw_rect(body, Color("e9eef2"))
	draw_rect(Rect2(body.position + Vector2(0, s * 0.42), Vector2(s * 0.7, s * 0.06)), main_color)
	draw_rect(Rect2(o + Vector2(s * 0.22, s * 0.22), Vector2(s * 0.56, s * 0.18)), Color("5b6b7c"))
	draw_circle(o + Vector2(s * 0.27, s * 0.66), s * 0.04, accent_color)
	draw_circle(o + Vector2(s * 0.73, s * 0.66), s * 0.04, accent_color)
	draw_line(o + Vector2(s * 0.25, s * 0.85), o + Vector2(s * 0.15, s * 0.95), UI.INK, s * 0.04)
	draw_line(o + Vector2(s * 0.75, s * 0.85), o + Vector2(s * 0.85, s * 0.95), UI.INK, s * 0.04)
