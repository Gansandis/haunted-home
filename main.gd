extends Node3D
# Haunted Home - prototype 0.2 (2.5D top-down)
# Whole level is built in code so the project needs only a few files.

const WALK_SPEED := 3.0
const GHOST_SPEED := 1.7
const JOY_RADIUS := 80.0

var player: CharacterBody3D
var cam: Camera3D
var pivot: Node3D
var ghost: Node3D
var key_node: Node3D
var exit_pos := Vector3(-7.6, 1.0, -3.0)
var hud: Label
var ui: Control

var has_key := false
var dead := false
var won := false
var end_time := 0

var move_vec := Vector2.ZERO
var joy_touch := -1
var joy_origin := Vector2.ZERO


func _ready() -> void:
	build_environment()
	build_house()
	build_player()
	build_ghost()
	build_key_and_exit()
	build_ui()


# ---------- world ----------

func build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.25, 0.35)
	env.ambient_light_energy = 0.5
	env.fog_enabled = true
	env.fog_light_color = Color.BLACK
	env.fog_density = 0.02
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func add_box(pos: Vector3, size: Vector3, color: Color, solid := true) -> Node3D:
	var body := StaticBody3D.new()
	body.position = pos
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	body.add_child(mi)
	if solid:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
	add_child(body)
	return body


func build_house() -> void:
	var wall := Color(0.45, 0.4, 0.35)
	var h := 3.0
	# floor (no ceiling, we look from above) (house is 16 x 10, x -8..8, z -5..5)
	add_box(Vector3(0, -0.1, 0), Vector3(16, 0.2, 10), Color(0.25, 0.18, 0.12))
	# outer walls
	add_box(Vector3(0, h / 2, -5), Vector3(16, h, 0.3), wall)
	add_box(Vector3(0, h / 2, 5), Vector3(16, h, 0.3), wall)
	add_box(Vector3(-8, h / 2, 0), Vector3(0.3, h, 10), wall)
	add_box(Vector3(8, h / 2, 0), Vector3(0.3, h, 10), wall)
	# middle wall with a doorway between z=-1 and z=1
	add_box(Vector3(0, h / 2, -3), Vector3(0.3, h, 4), wall)
	add_box(Vector3(0, h / 2, 3), Vector3(0.3, h, 4), wall)
	add_box(Vector3(0, h - 0.5, 0), Vector3(0.3, 1.0, 2), wall)
	# some furniture
	add_box(Vector3(-4, 0.4, -2), Vector3(2, 0.8, 1), Color(0.3, 0.2, 0.1))
	add_box(Vector3(4.5, 0.5, 2.5), Vector3(1, 1.0, 1), Color(0.25, 0.15, 0.1))
	add_box(Vector3(-6, 0.9, 3.5), Vector3(0.8, 1.8, 1.4), Color(0.2, 0.2, 0.25))


func build_player() -> void:
	player = CharacterBody3D.new()
	player.position = Vector3(-5, 0.05, 3)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.85
	player.add_child(cs)

	pivot = Node3D.new()
	player.add_child(pivot)
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.3
	cm.height = 1.6
	mi.mesh = cm
	mi.position.y = 0.8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.45, 0.9)
	mi.material_override = mat
	pivot.add_child(mi)
	# little marker so you can see which way you face
	var nose := MeshInstance3D.new()
	var nb := BoxMesh.new()
	nb.size = Vector3(0.15, 0.15, 0.3)
	nose.mesh = nb
	nose.position = Vector3(0, 1.3, -0.35)
	pivot.add_child(nose)

	# flashlight points where you face
	var fl := SpotLight3D.new()
	fl.position = Vector3(0, 1.2, -0.3)
	fl.rotation_degrees.x = -15
	fl.spot_range = 12
	fl.spot_angle = 35
	fl.light_energy = 4.0
	pivot.add_child(fl)
	# faint glow around the player
	var glow := OmniLight3D.new()
	glow.position.y = 1.5
	glow.omni_range = 3.0
	glow.light_energy = 0.6
	player.add_child(glow)
	add_child(player)

	# top-down camera, tilted a bit
	cam = Camera3D.new()
	cam.fov = 50
	cam.far = 60
	cam.rotation_degrees = Vector3(-61, 0, 0)
	add_child(cam)
	update_camera()


func update_camera() -> void:
	cam.global_position = player.global_position + Vector3(0, 11, 6)


func build_ghost() -> void:
	ghost = Node3D.new()
	ghost.position = Vector3(5, 0, -3)
	var mi := MeshInstance3D.new()
	var m := CapsuleMesh.new()
	m.radius = 0.35
	m.height = 1.8
	mi.mesh = m
	mi.position.y = 0.9
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.9, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.5, 0.6, 0.9)
	mat.emission_energy_multiplier = 0.6
	mi.material_override = mat
	ghost.add_child(mi)
	add_child(ghost)


func build_key_and_exit() -> void:
	key_node = Node3D.new()
	key_node.position = Vector3(6.5, 1.0, -3.8)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.25, 0.25, 0.25)
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0.85, 0.2)
	mat.emission_enabled = true
	mat.emission = Color(1, 0.8, 0.1)
	mi.material_override = mat
	key_node.add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.8, 0.3)
	l.omni_range = 3.0
	l.light_energy = 1.5
	key_node.add_child(l)
	add_child(key_node)

	var door := add_box(exit_pos, Vector3(0.2, 2.2, 1.4), Color(0.1, 0.6, 0.2), false)
	var dm := (door.get_child(0) as MeshInstance3D)
	var dmat := dm.material_override as StandardMaterial3D
	dmat.emission_enabled = true
	dmat.emission = Color(0.1, 0.8, 0.2)


# ---------- ui ----------

func build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.draw.connect(_draw_ui)
	layer.add_child(ui)
	hud = Label.new()
	hud.position = Vector2(24, 16)
	hud.add_theme_font_size_override("font_size", 28)
	hud.text = "Find the key"
	layer.add_child(hud)


func _draw_ui() -> void:
	if joy_touch == -1:
		return
	ui.draw_arc(joy_origin, JOY_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.35), 3.0)
	ui.draw_circle(joy_origin + move_vec * JOY_RADIUS, 32, Color(1, 1, 1, 0.35))


# ---------- input ----------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var half := get_viewport().get_visible_rect().size.x * 0.5
		if event.pressed:
			if event.position.x < half and joy_touch == -1:
				joy_touch = event.index
				joy_origin = event.position
		else:
			if event.index == joy_touch:
				joy_touch = -1
				move_vec = Vector2.ZERO
			if (dead or won) and Time.get_ticks_msec() - end_time > 1500:
				get_tree().reload_current_scene()
		ui.queue_redraw()
	elif event is InputEventScreenDrag and event.index == joy_touch:
		move_vec = ((event.position - joy_origin) / JOY_RADIUS).limit_length(1.0)
		ui.queue_redraw()


# ---------- game loop ----------

func _physics_process(delta: float) -> void:
	if dead or won:
		return

	var dir := Vector3(move_vec.x, 0, move_vec.y)
	player.velocity = Vector3(dir.x * WALK_SPEED, -3.0, dir.z * WALK_SPEED)
	player.move_and_slide()
	if dir.length() > 0.1:
		pivot.rotation.y = lerp_angle(pivot.rotation.y, atan2(-dir.x, -dir.z), 12.0 * delta)
	update_camera()

	# ghost drifts straight to you (ghosts ignore walls)
	var to := player.global_position - ghost.global_position
	to.y = 0
	var dist := to.length()
	ghost.visible = dist < 7.0
	if dist < 1.0:
		dead = true
		end_time = Time.get_ticks_msec()
		hud.text = "It got you. Tap to retry"
		return
	ghost.global_position += to.normalized() * GHOST_SPEED * delta
	ghost.look_at(Vector3(player.global_position.x, ghost.global_position.y, player.global_position.z))

	# key
	if key_node != null:
		key_node.rotate_y(2.0 * delta)
		if player.global_position.distance_to(key_node.global_position) < 1.5:
			key_node.queue_free()
			key_node = null
			has_key = true
			hud.text = "Got the key! Get to the green door"

	# exit
	if player.global_position.distance_to(Vector3(exit_pos.x, 0, exit_pos.z)) < 1.6:
		if has_key:
			won = true
			end_time = Time.get_ticks_msec()
			hud.text = "You escaped! Tap to play again"
		else:
			hud.text = "Locked. Find the key"
