class_name BalanceModel
extends RefCounted
## The standing passenger as an inverted pendulum.
##   theta.x = sideways lean (+ = right), theta.y = forward lean (+ = forward), radians
##   alpha = G*sin(theta) - D*omega + K*input + C*push + body_sway(t)

const SUBSTEP := 1.0 / 120.0

var G := 1.4
var D := 1.8
var K := 6.0
var C := 1.0
var S := 0.12
var fall_angle := deg_to_rad(40.0)
var pitch_enabled := false

var theta := Vector2.ZERO
var omega := Vector2.ZERO
var holding := false
var fallen := false
var time := 0.0
var _phase := Vector4.ZERO


func _init(level: LevelData = null, seed_value := 7) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_phase = Vector4(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
	if level:
		G = level.gravity
		D = level.damping
		K = level.control
		C = level.push_gain
		S = level.body_sway
		fall_angle = deg_to_rad(level.fall_angle_deg)
		pitch_enabled = level.pitch_enabled


func body_sway(t: float) -> Vector2:
	return S * Vector2(
		0.6 * sin(1.3 * t + _phase.x) + 0.4 * sin(2.9 * t + _phase.y),
		0.6 * sin(1.1 * t + _phase.z) + 0.4 * sin(2.3 * t + _phase.w))


func step(dt: float, input: Vector2, push: Vector2) -> void:
	if fallen:
		return
	var remaining := dt
	while remaining > 0.0:
		var h := minf(SUBSTEP, remaining)
		_substep(h, input, push)
		remaining -= h


func _substep(h: float, input: Vector2, push: Vector2) -> void:
	time += h
	var g := G
	var d := D
	var c := C
	if holding:
		# Holding a strap: much steadier.
		g *= 0.4
		d *= 1.8
		c *= 0.4
	var sway := body_sway(time)
	var alpha := Vector2(
		g * sin(theta.x) - d * omega.x + K * input.x + c * push.x + sway.x,
		g * sin(theta.y) - d * omega.y + K * input.y + c * push.y + sway.y)
	if not pitch_enabled:
		alpha.y = 0.0
		omega.y = 0.0
		theta.y = 0.0
	omega += alpha * h
	theta += omega * h
	if theta.length() > fall_angle:
		fallen = true


func danger() -> float:
	## 0 = upright, 1 = falling.
	return clampf(theta.length() / fall_angle, 0.0, 1.0)


func stability() -> float:
	return 1.0 - danger()
