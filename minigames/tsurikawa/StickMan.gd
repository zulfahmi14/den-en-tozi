class_name StickMan
extends Node3D
## Low-poly "stick man" salaryman built from primitives (no external model needed).
## Pivot is at the feet, faces -Z (the front of the train).

const LIMB := Color("22262b")
const SKIN := Color("f1cfae")
const HAIR := Color("2a2018")

var suit := Color("2f3b52")
var tie := Color("d94a4a")
var seated := false
var facing := 0.0  # yaw in radians

var upper: Node3D  # rotates at the hips (extra lean)
var arm_l: Node3D
var arm_r: Node3D
var head: Node3D
var _lean := Vector2.ZERO
var _fall_tween: Tween
var _hold_amount := 0.0


static func _mat(c: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


static func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _cyl(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 8
	c.rings = 1
	return c


func build(p_suit: Color, p_tie: Color, p_seated := false) -> StickMan:
	suit = p_suit
	tie = p_tie
	seated = p_seated
	var limb := _mat(LIMB)
	var trousers := _mat(suit.darkened(0.35))
	var body := _mat(suit)
	var hip_h := 0.85
	if seated:
		hip_h = 0.5
		# thighs forward (-Z), shins down
		for sx in [-0.09, 0.09]:
			_mesh(self, _cyl(0.05, 0.42), trousers, Vector3(sx, 0.5, -0.2), Vector3(PI / 2, 0, 0))
			_mesh(self, _cyl(0.045, 0.5), trousers, Vector3(sx, 0.25, -0.41))
			_mesh(self, _box(0.09, 0.05, 0.2), limb, Vector3(sx, 0.025, -0.47))
	else:
		for sx in [-0.09, 0.09]:
			_mesh(self, _cyl(0.05, hip_h), trousers, Vector3(sx, hip_h * 0.5, 0))
			_mesh(self, _box(0.1, 0.06, 0.22), limb, Vector3(sx, 0.03, -0.05))
	upper = Node3D.new()
	upper.position = Vector3(0, hip_h, 0)
	add_child(upper)
	var cap := CapsuleMesh.new()
	cap.radius = 0.17
	cap.height = 0.66
	cap.radial_segments = 12
	cap.rings = 3
	_mesh(upper, cap, body, Vector3(0, 0.3, 0))
	# white collar + tie (visible from the front for NPCs)
	_mesh(upper, _box(0.16, 0.05, 0.12), _mat(Color.WHITE), Vector3(0, 0.6, -0.04))
	_mesh(upper, _box(0.05, 0.25, 0.02), _mat(tie), Vector3(0, 0.45, -0.17))
	# head with hair on the back (that's what the camera sees)
	head = Node3D.new()
	head.position = Vector3(0, 0.8, 0)
	upper.add_child(head)
	var sph := SphereMesh.new()
	sph.radius = 0.14
	sph.height = 0.28
	sph.radial_segments = 16
	sph.rings = 8
	_mesh(head, sph, _mat(SKIN), Vector3.ZERO)
	var hair := SphereMesh.new()
	hair.radius = 0.147
	hair.height = 0.25
	hair.radial_segments = 16
	hair.rings = 8
	_mesh(head, hair, _mat(HAIR), Vector3(0, 0.03, 0.02))
	# arms hang from shoulder pivots
	arm_l = _arm(upper, -0.2, limb)
	arm_r = _arm(upper, 0.2, limb)
	if seated:
		arm_l.rotation = Vector3(-0.9, 0, 0.1)
		arm_r.rotation = Vector3(-0.9, 0, -0.1)
	rotation.y = facing
	return self


func _arm(parent: Node3D, x: float, mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(x, 0.55, 0)
	parent.add_child(pivot)
	_mesh(pivot, _cyl(0.035, 0.6), mat, Vector3(0, -0.3, 0))
	_mesh(pivot, SphereMesh.new(), _mat(SKIN), Vector3(0, -0.62, 0)).scale = Vector3.ONE * 0.09
	return pivot


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


## theta.x = lean right (+), theta.y = lean forward (+). 70% at the ankles, the rest at the hips.
func set_lean(theta: Vector2) -> void:
	_lean = theta
	rotation.z = -theta.x * 0.7
	rotation.x = -theta.y * 0.7
	if upper:
		upper.rotation.z = -theta.x * 0.3
		upper.rotation.x = -theta.y * 0.3


## Arms out to balance (danger 0..1), or right arm up holding the strap.
func update_arms(danger: float, holding: bool, delta: float) -> void:
	if arm_l == null or seated:
		return
	_hold_amount = move_toward(_hold_amount, 1.0 if holding else 0.0, delta * 6.0)
	var out := lerpf(0.12, 1.25, danger)
	# Counter-balance: the arm on the falling side goes higher.
	var bias := clampf(_lean.x * 2.0, -0.5, 0.5)
	arm_l.rotation.z = lerpf(-out + bias, -0.15, _hold_amount * 0.3)
	var hold_angle := deg_to_rad(150.0)
	arm_r.rotation.z = lerpf(out + bias, hold_angle, _hold_amount)
	arm_r.rotation.x = lerpf(0.0, -0.25, _hold_amount)


## Passive sway for NPCs.
func passive_sway(push: Vector2, amount: float) -> void:
	rotation.z = -push.x * 0.04 * amount
	rotation.x = -push.y * 0.03 * amount


func fall(dir: Vector2) -> void:
	if _fall_tween:
		_fall_tween.kill()
	var d := dir.normalized() if dir.length() > 0.01 else Vector2(1, 0)
	_fall_tween = create_tween().set_parallel(true)
	_fall_tween.tween_property(self, "rotation:z", -d.x * 1.35, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fall_tween.tween_property(self, "rotation:x", -d.y * 1.35, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fall_tween.tween_property(arm_l, "rotation:z", -2.2, 0.4)
	_fall_tween.tween_property(arm_r, "rotation:z", 2.2, 0.4)


func reset_pose() -> void:
	if _fall_tween:
		_fall_tween.kill()
	rotation = Vector3(0, facing, 0)
	if upper:
		upper.rotation = Vector3.ZERO
