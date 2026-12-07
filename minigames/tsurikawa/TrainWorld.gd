class_name TrainWorld
extends Node3D
## The 3D car interior (built from primitives), the scenery outside, lights and camera.

const HALF_W := 1.4
const HEIGHT := 2.3
const HALF_LEN := 10.0
const BAR_X := 0.55
const SPEED := 14.0

var car: Node3D
var cam_rig: Node3D
var camera: Camera3D
var player: StickMan
var npcs: Array[StickMan] = []
var standing_npcs: Array[StickMan] = []
var pusher: StickMan
var straps: Array[Node3D] = []
var outside: Node3D
var _outside_items: Array[Node3D] = []
var _poles: Array[Node3D] = []
var _strap_angle := Vector2.ZERO
var _strap_vel := Vector2.ZERO
var _shake := 0.0
var _rng := RandomNumberGenerator.new()
var scenery := "city"


func build(level: LevelData, avatar: Dictionary) -> void:
	_rng.seed = 1000 + level.number
	scenery = level.scenery
	_build_environment()
	car = Node3D.new()
	add_child(car)
	_build_car()
	_build_straps()
	player = StickMan.new().build(avatar.shirt, avatar.tie)
	car.add_child(player)
	_build_npcs(level.crowd)
	outside = Node3D.new()
	add_child(outside)
	_build_scenery()
	cam_rig = Node3D.new()
	add_child(cam_rig)
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 78.0
	camera.near = 0.05
	camera.far = 120.0
	cam_rig.add_child(camera)
	camera.position = Vector3(0, 2.02, 2.05)
	camera.look_at_from_position(camera.position, Vector3(0, 0.95, -1.6), Vector3.UP)
	camera.current = true


# ------------------------------------------------------------------ build

func _mat(c: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 8
	c.rings = 1
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	match scenery:
		"rush":
			mat.sky_top_color = Color("f08a4b")
			mat.sky_horizon_color = Color("fde2c0")
		_:
			mat.sky_top_color = Color("5fa8e8")
			mat.sky_horizon_color = Color("d6ecfa")
	mat.ground_bottom_color = Color("6b7a5a")
	mat.ground_horizon_color = mat.sky_horizon_color
	sky.sky_material = mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e8eef5")
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 0.9
	sun.light_color = Color("fff1dd") if scenery != "rush" else Color("ffd2a0")
	sun.shadow_enabled = false
	add_child(sun)
	# ceiling lights inside the car
	var inside := OmniLight3D.new()
	inside.position = Vector3(0, 2.1, -1.0)
	inside.omni_range = 9.0
	inside.light_energy = 0.8
	inside.light_color = Color("f4f8ff")
	add_child(inside)


func _build_car() -> void:
	var floor_m := _mat(Color("7d8a96"))
	var wall_m := _mat(Color("e3e7ea"))
	var trim_m := _mat(Color("1b9a5a"))
	var seat_m := _mat(Color("2f7d58"), 0.95)
	var steel := _mat(Color("c7ccd1"), 0.3, 0.7)
	var door_m := _mat(Color("b9c0c7"), 0.4, 0.5)
	var dark := _mat(Color("3b4651"))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.88, 0.95, 0.12)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1

	# floor + ceiling
	_box(car, Vector3(HALF_W * 2, 0.1, HALF_LEN * 2), Vector3(0, -0.05, 0), floor_m)
	_box(car, Vector3(HALF_W * 2, 0.08, HALF_LEN * 2), Vector3(0, HEIGHT, 0), _mat(Color("f2f4f6")))
	# light strips
	var light_m := _mat(Color.WHITE)
	light_m.emission_enabled = true
	light_m.emission = Color("ffffff")
	light_m.emission_energy_multiplier = 1.5
	for x in [-0.75, 0.75]:
		_box(car, Vector3(0.18, 0.03, HALF_LEN * 2 - 1.0), Vector3(x, HEIGHT - 0.05, 0), light_m)
	# front & back end walls with a door window
	for zsign in [-1.0, 1.0]:
		var z: float = zsign * HALF_LEN
		_box(car, Vector3(HALF_W * 2, HEIGHT, 0.08), Vector3(0, HEIGHT * 0.5, z), wall_m)
		_box(car, Vector3(0.7, 0.9, 0.09), Vector3(0, 1.4, z - zsign * 0.01), dark)

	# side walls: doors at these z, windows between
	var doors := [-6.5, 0.0, 6.5]
	for side in [-1.0, 1.0]:
		var x: float = side * HALF_W
		# continuous top strip + green line + bottom wall
		_box(car, Vector3(0.08, 0.45, HALF_LEN * 2), Vector3(x, HEIGHT - 0.225, 0), wall_m)
		_box(car, Vector3(0.09, 0.05, HALF_LEN * 2), Vector3(x, 1.82, 0), trim_m)
		var z := -HALF_LEN
		while z < HALF_LEN - 0.01:
			var seg_end := HALF_LEN
			var door_here := false
			for d in doors:
				if absf(z - (d - 0.65)) < 0.01:
					door_here = true
			if door_here:
				# door: two steel panels with tall windows
				_box(car, Vector3(0.1, 1.85, 1.3), Vector3(x, 0.925, z + 0.65), door_m)
				_box(car, Vector3(0.11, 0.8, 0.35), Vector3(x, 1.3, z + 0.33), dark)
				_box(car, Vector3(0.11, 0.8, 0.35), Vector3(x, 1.3, z + 0.97), dark)
				_box(car, Vector3(0.12, 1.85, 0.03), Vector3(x, 0.925, z + 0.65), _mat(Color("2b3138")))
				z += 1.3
				continue
			for d in doors:
				if d - 0.65 > z + 0.001:
					seg_end = minf(seg_end, d - 0.65)
			var length := seg_end - z
			_box(car, Vector3(0.08, 0.95, length), Vector3(x, 0.475, z + length * 0.5), wall_m)
			# window pillars + glass
			var n := maxi(1, int(round(length / 1.6)))
			for i in n + 1:
				_box(car, Vector3(0.1, 0.9, 0.12), Vector3(x, 1.4, z + length * i / n), wall_m)
			var g := _box(car, Vector3(0.02, 0.88, length), Vector3(x - side * 0.01, 1.4, z + length * 0.5), glass)
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# long bench seat + end poles
			if length > 1.0:
				var sx: float = side * (HALF_W - 0.28)
				_box(car, Vector3(0.48, 0.12, length - 0.3), Vector3(sx, 0.44, z + length * 0.5), seat_m)
				_box(car, Vector3(0.1, 0.5, length - 0.3), Vector3(side * (HALF_W - 0.06), 0.72, z + length * 0.5), seat_m)
				_box(car, Vector3(0.44, 0.38, length - 0.3), Vector3(sx, 0.19, z + length * 0.5), dark)
				for pz in [z + 0.15, seg_end - 0.15]:
					_cyl(car, 0.025, HEIGHT, Vector3(side * (HALF_W - 0.55), HEIGHT * 0.5, pz), steel)
			z = seg_end

	# luggage racks & strap bars
	for side in [-1.0, 1.0]:
		_cyl(car, 0.02, HALF_LEN * 2, Vector3(side * BAR_X, 1.98, 0), steel, Vector3(PI / 2, 0, 0))
		_box(car, Vector3(0.35, 0.02, HALF_LEN * 2), Vector3(side * (HALF_W - 0.2), 1.95, 0), steel)
	# central poles near the doors
	for d in doors:
		_cyl(car, 0.025, HEIGHT, Vector3(0, HEIGHT * 0.5, d - 1.2), steel)


func _build_straps() -> void:
	var band := _mat(Color("1b9a5a"))
	var ring_m := _mat(Color("f4f4f0"), 0.4)
	var z := -HALF_LEN + 0.6
	while z < HALF_LEN - 0.5:
		for side in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.position = Vector3(side * BAR_X, 1.97, z)
			car.add_child(pivot)
			_box(pivot, Vector3(0.03, 0.2, 0.012), Vector3(0, -0.1, 0), band)
			var ring := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = 0.055
			torus.outer_radius = 0.075
			torus.rings = 12
			torus.ring_segments = 6
			ring.mesh = torus
			ring.material_override = ring_m
			ring.rotation = Vector3(0, 0, PI / 2)
			ring.position = Vector3(0, -0.27, 0)
			pivot.add_child(ring)
			straps.append(pivot)
		z += 0.45


func _build_npcs(crowd: float) -> void:
	var colors := [Color("4d4d4d"), Color("2f3b52"), Color("6b4f3a"), Color("8a4fbf"), Color("355e3b"),
		Color("8c2f39"), Color("3a5f8c"), Color("707070")]
	# seated passengers facing the aisle
	var seat_z := [-8.9, -4.9, -4.3, -3.7, -3.1, -2.5, -1.9, 1.9, 2.5, 3.1, 3.7, 4.3, 4.9, 8.9]
	for side in [-1.0, 1.0]:
		for z in seat_z:
			if _rng.randf() > 0.35 + crowd * 0.6:
				continue
			var m := StickMan.new()
			m.facing = -side * PI / 2
			m.build(colors[_rng.randi() % colors.size()], Color("c9d1d9"), true)
			m.position = Vector3(side * (HALF_W - 0.32), 0.0, z)
			car.add_child(m)
			npcs.append(m)
	# standing passengers ahead in the aisle (more at rush hour)
	var standing := int(round(crowd * 7))
	for i in standing:
		var m := StickMan.new()
		m.facing = PI if _rng.randf() < 0.3 else 0.0
		m.build(colors[_rng.randi() % colors.size()], Color("c9d1d9"))
		m.position = Vector3(_rng.randf_range(-0.6, 0.6), 0.0, -1.3 - i * 1.1 - _rng.randf() * 0.5)
		car.add_child(m)
		standing_npcs.append(m)
	# the one who bumps into you (stands beside you)
	if crowd >= 0.4:
		pusher = StickMan.new()
		pusher.build(Color("6b4f3a"), Color("f2c230"))
		pusher.position = Vector3(0.75, 0, -0.35)
		car.add_child(pusher)


func _build_scenery() -> void:
	var ground_c := Color("7d9a5e")
	match scenery:
		"river":
			ground_c = Color("4f86b8")
		"rush":
			ground_c = Color("8b8f7a")
		"suburb":
			ground_c = Color("8db667")
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	ground.mesh = pm
	ground.material_override = _mat(ground_c, 1.0)
	ground.position = Vector3(0, -1.0, 0)
	add_child(ground)
	var building_colors := [Color("d8d2c4"), Color("b9c2cc"), Color("e8e1d4"), Color("9aa7b4"), Color("c9b7a2"), Color("f0ece4")]
	var count := 34 if scenery != "suburb" else 26
	for i in count:
		var side := -1.0 if i % 2 == 0 else 1.0
		var holder := Node3D.new()
		var tall := 3.0 + _rng.randf() * (14.0 if scenery in ["city", "rush"] else 5.0)
		if scenery == "river":
			tall = 2.0 + _rng.randf() * 6.0
		var w := 2.0 + _rng.randf() * 4.0
		var dist := 6.0 + _rng.randf() * 14.0
		if scenery == "river":
			dist += 14.0  # buildings far away across the water
		var b := _box(holder, Vector3(w, tall, 2.0 + _rng.randf() * 4.0), Vector3(0, tall * 0.5 - 1.0, 0),
			_mat(building_colors[_rng.randi() % building_colors.size()], 0.9))
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# window rows
		var rows := int(tall / 1.6)
		for r in rows:
			_box(holder, Vector3(w * 0.8, 0.35, 0.05), Vector3(0, r * 1.6 + 0.4, -side * 0.01 + side * -1.0 * 0.0), _mat(Color("6e8396")))
		holder.position = Vector3(side * (dist + w * 0.5), 0, -60.0 + i * 100.0 / count)
		holder.rotation.y = 0.0
		outside.add_child(holder)
		_outside_items.append(holder)
	# catenary poles close to the train (sense of speed) / bridge truss on the river
	var pole_m := _mat(Color("5d6a73") if scenery != "river" else Color("2e8b57"))
	for i in 12:
		var holder := Node3D.new()
		for side in [-1.0, 1.0]:
			if scenery == "river":
				_box(holder, Vector3(0.18, 4.0, 0.18), Vector3(side * 2.1, 1.0, 0), pole_m)
				var diag := _box(holder, Vector3(0.14, 5.0, 0.14), Vector3(side * 2.1, 1.0, 2.0), pole_m)
				diag.rotation.x = 0.75
			else:
				_box(holder, Vector3(0.15, 5.5, 0.15), Vector3(side * 2.3, 1.75, 0), pole_m)
		_box(holder, Vector3(4.8, 0.12, 0.12), Vector3(0, 4.3 if scenery != "river" else 3.0, 0), pole_m)
		holder.position = Vector3(0, 0, -60.0 + i * 100.0 / 12.0)
		outside.add_child(holder)
		_poles.append(holder)


# ------------------------------------------------------------------ per-frame

func speed_factor(t: float, duration: float) -> float:
	return smoothstep(0.0, TrainMotion.DEPART_SEC, t) * smoothstep(0.0, TrainMotion.ARRIVE_SEC, duration - t) \
			if t > 0.0 else 0.0


func update_world(delta: float, push: Vector2, speed: float, joint_kick: float) -> void:
	# scenery slides past the windows
	var dz := SPEED * speed * delta
	for item in _outside_items + _poles:
		item.position.z += dz
		if item.position.z > 40.0:
			item.position.z -= 100.0
	# car rolls/shifts with the push; small hop on rail joints
	_shake = maxf(_shake * exp(-delta * 10.0), absf(joint_kick))
	car.rotation.z = lerpf(car.rotation.z, -push.x * 0.012, 1.0 - exp(-delta * 8.0))
	car.rotation.x = lerpf(car.rotation.x, push.y * 0.006, 1.0 - exp(-delta * 6.0))
	car.position.x = lerpf(car.position.x, push.x * 0.012, 1.0 - exp(-delta * 8.0))
	car.position.y = sin(Time.get_ticks_msec() * 0.06) * 0.006 * _shake
	# camera follows the car with a little lag (feels like your own body)
	cam_rig.transform = cam_rig.transform.interpolate_with(car.transform, 1.0 - exp(-delta * 9.0))
	# straps: damped pendulums pushed the same way as the passengers
	var target := push * 0.07
	_strap_vel += ((target - _strap_angle) * 30.0 - _strap_vel * 3.0) * delta
	_strap_angle += _strap_vel * delta
	for i in straps.size():
		var s := straps[i]
		var wobble := sin(Time.get_ticks_msec() * 0.003 + i * 0.7) * 0.02 * speed
		s.rotation.z = -_strap_angle.x - wobble
		s.rotation.x = -_strap_angle.y
	for m in npcs:
		m.passive_sway(push, 0.4)
	for m in standing_npcs:
		m.passive_sway(push, 2.0)


func update_pusher(dir: float, amount: float, delta: float) -> void:
	## The neighbour stands on the side opposite to `dir` and stumbles into you (amount 0..1).
	if pusher == null:
		return
	var target_x := -signf(dir) * 0.75 if dir != 0.0 else pusher.position.x
	pusher.position.x = move_toward(pusher.position.x, target_x, delta * 0.8)
	pusher.rotation.z = -dir * 0.5 * amount
