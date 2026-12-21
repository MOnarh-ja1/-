extends Node3D

var player: CharacterBody3D
var camera: Camera3D
var hud: Label
var tool_mesh: MeshInstance3D
var pieces: Array[RigidBody3D] = []
var score := 0
var selected := 1
var held: RigidBody3D
var cooldown := 0.0
var rng := RandomNumberGenerator.new()

func material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m

func block(p: Vector3, s: Vector3, c: Color, dynamic := false) -> PhysicsBody3D:
	var b: PhysicsBody3D
	if dynamic:
		var r := RigidBody3D.new()
		r.freeze = true
		r.mass = maxf(0.3, s.x * s.y * s.z * 2.0)
		pieces.append(r)
		b = r
	else:
		b = StaticBody3D.new()
	add_child(b)
	b.position = p
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = s
	mesh.mesh = cube
	mesh.material_override = material(c)
	b.add_child(mesh)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = s
	col.shape = shape
	b.add_child(col)
	return b

func _ready() -> void:
	rng.randomize()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("839bb4")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("cbd9ed")
	env.environment.ambient_light_energy = 0.75
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	block(Vector3(0, -0.25, 0), Vector3(65, 0.5, 65), Color("414852"))
	block(Vector3(0, 0.05, 0), Vector3(20, 0.1, 16), Color("b8b6a9"))
	# Brick walls: each brick can be knocked loose.
	for x in range(-10, 10):
		for y in range(5):
			block(Vector3(x + 0.5, y * 0.65 + 0.425, -8), Vector3(0.98, 0.63, 0.45), Color("b16d53"), true)
	for z in range(-7, 8):
		for y in range(5):
			for side in [-1, 1]:
				block(Vector3(side * 10, y * 0.65 + 0.425, z), Vector3(0.45, 0.63, 0.98), Color("b16d53"), true)
	# Supermarket shelves, groceries, cardboard boxes.
	for x in [-6, 0, 6]:
		for z in [-4, 0, 4]:
			for level in range(3):
				block(Vector3(x, 0.3 + level * 0.85, z), Vector3(2.8, 0.15, 1.1), Color("485c6b"), true)
				for k in range(4):
					block(Vector3(x - 1.05 + k * 0.7, 0.65 + level * 0.85, z), Vector3(0.48, 0.5, 0.65), Color.from_hsv(rng.randf(), 0.65, 0.9), true)
			for side in [-1, 1]:
				block(Vector3(x + side * 1.35, 1.2, z), Vector3(0.12, 2.2, 1.1), Color("344452"), true)
	for i in range(12):
		block(Vector3(-8 + (i % 4) * 0.85, 0.5 + floori(i / 4.0) * 0.8, 6), Vector3(0.8, 0.8, 0.8), Color("b18a58"), true)
	for x in range(-9, 10, 3):
		block(Vector3(x, 0.02, 13), Vector3(0.1, 0.04, 5), Color.WHITE)
	player = CharacterBody3D.new()
	add_child(player)
	player.position = Vector3(0, 1.1, 11)
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	col.shape = capsule
	player.add_child(col)
	camera = Camera3D.new()
	camera.position.y = 0.65
	player.add_child(camera)
	camera.current = true
	tool_mesh = MeshInstance3D.new()
	tool_mesh.mesh = BoxMesh.new()
	tool_mesh.mesh.size = Vector3(0.18, 0.18, 0.65)
	tool_mesh.position = Vector3(0.48, -0.38, -0.75)
	camera.add_child(tool_mesh)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(24, 20)
	hud.add_theme_font_size_override("font_size", 22)
	layer.add_child(hud)
	var cross := Label.new()
	cross.text = "+"
	cross.add_theme_font_size_override("font_size", 28)
	layer.add_child(cross)
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cross.position -= Vector2(8, 16)
	update_hud()

func update_hud() -> void:
	hud.text = "DESTROY EVERYTHING  |  DAMAGE: %d\n%s\nWASD / SPACE / SHIFT   1-3 tools   RMB grab   R reset\nClick to capture mouse | ESC release" % [score, ["HAMMER", "BLAST", "GRAVITY"][selected - 1]]
	tool_mesh.material_override = material([Color("e8b44b"), Color("d34d42"), Color("39d7ee")][selected - 1])

func target() -> Dictionary:
	var a := camera.global_position
	var q := PhysicsRayQueryParameters3D.create(a, a - camera.global_transform.basis.z * 35.0)
	q.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)

func release_piece(b: RigidBody3D, impulse: Vector3) -> void:
	if b.freeze:
		score += 1
	b.freeze = false
	b.sleeping = false
	b.apply_central_impulse(impulse)

func fire() -> void:
	var hit := target()
	if hit.is_empty():
		return
	var p: Vector3 = hit.position
	if selected == 2:
		for b in pieces:
			var d := b.global_position - p
			if d.length() < 4.5:
				release_piece(b, (d.normalized() + Vector3.UP * 0.5) * b.mass * maxf(2.0, 12.0 - d.length() * 2.0))
	elif hit.collider is RigidBody3D:
		var b: RigidBody3D = hit.collider
		if selected == 1 and p.distance_to(camera.global_position) > 5.0:
			return
		release_piece(b, -camera.global_transform.basis.z * b.mass * (8.0 if selected == 1 else 18.0) + Vector3.UP * b.mass * 2.0)
	update_hud()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if e.button_index == MOUSE_BUTTON_LEFT and cooldown <= 0.0:
			fire()
			cooldown = 0.25
		if e.button_index == MOUSE_BUTTON_RIGHT:
			if is_instance_valid(held):
				held = null
			else:
				var h := target()
				if not h.is_empty() and h.collider is RigidBody3D:
					held = h.collider
					release_piece(held, Vector3.ZERO)
					update_hud()
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.rotate_y(-e.relative.x * 0.0025)
		camera.rotation.x = clampf(camera.rotation.x - e.relative.y * 0.0025, -1.5, 1.5)
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_1:
				selected = 1
			KEY_2:
				selected = 2
			KEY_3:
				selected = 3
			KEY_R:
				get_tree().reload_current_scene()
				return
		update_hud()

func _physics_process(dt: float) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	var d := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		d.z -= 1
	if Input.is_physical_key_pressed(KEY_S):
		d.z += 1
	if Input.is_physical_key_pressed(KEY_A):
		d.x -= 1
	if Input.is_physical_key_pressed(KEY_D):
		d.x += 1
	d = player.transform.basis * d.normalized() * (8.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 5.0)
	player.velocity.x = d.x
	player.velocity.z = d.z
	if not player.is_on_floor():
		player.velocity.y -= 20.0 * dt
	elif Input.is_physical_key_pressed(KEY_SPACE):
		player.velocity.y = 7.0
	player.move_and_slide()
	if is_instance_valid(held):
		var goal := camera.global_position - camera.global_transform.basis.z * 3.0
		held.linear_velocity = (goal - held.global_position) * 9.0
	if player.position.y < -10.0:
		player.position = Vector3(0, 2, 11)
