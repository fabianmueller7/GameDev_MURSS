extends Area3D

@export var door_body: StaticBody3D
@export var open_sound: AudioStream = preload("res://Assets/Sounds/door.wav")
## Golden shimmer (soft pulsing light + sparkles) so the exit door catches the eye; off once it is open
@export var shimmer := true
@export var shimmer_color := Color(1.0, 0.78, 0.3)
@export var shimmer_energy := 1.3   # brightest point of the pulse
@export var shimmer_pulse_time := 1.0

var sound_player: AudioStreamPlayer3D
var _shimmer_light: OmniLight3D
var _sparkles: CPUParticles3D
var _shimmer_tween: Tween
var _player: Node3D   # the player while standing at the door

var is_open: bool = false

func _ready() -> void:
	sound_player = AudioStreamPlayer3D.new()
	sound_player.stream = open_sound
	sound_player.unit_size = 12.0  # The camera is ~14 m above the player, keep it audible
	add_child(sound_player)
	if shimmer:
		_add_shimmer()

func _on_body_entered(body: Node3D) -> void:
	if is_open:
		return # Already open, let them through!

	if body.is_in_group("player"):
		_player = body
		body.add_nearby_target(self)  # the hint is shown above the object (Menues/interaction_prompt.gd)
		_auto_unlock()

func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player = null
		body.remove_nearby_target(self)

# Also when the player picks the key up right here
func _physics_process(_delta: float) -> void:
	if _player and not is_open:
		_auto_unlock()

# The key is used by itself as soon as the player stands at the door with it, in whatever slot it is
func _auto_unlock() -> void:
	if is_open or not GameManager.consume_item(Collectible.ItemType.KEY):
		return
	_unlock()
	if is_instance_valid(_player) and _player.has_method("make_noise"):
		_player.call("make_noise", _player.get("item_noise_radius"))   # like using an item with E

# Called by the player when they use an item here (E). Returns true if the item was used up.
func try_use_item(item_type: Collectible.ItemType) -> bool:
	if is_open or item_type != Collectible.ItemType.KEY:
		return false
	_unlock()
	return true

func _unlock() -> void:
	is_open = true
	GameManager.show_message.emit("You unlocked the door with the Key!")
	open_door()

func open_door() -> void:
	sound_player.play()
	_stop_shimmer()

	# Disable the collision so the player can walk through
	if door_body:
		var collision = door_body.get_node_or_null("CollisionShape3D")
		if collision:
			collision.disabled = true
			
	# Simple visual swing open effect (rotates the door body over time)
	var tween = create_tween()
	tween.tween_property(door_body, "rotation:y", door_body.rotation.y + 1.57, 1.0) # Rotates ~90 degrees (1.57 radians)


# ---- golden shimmer ----

# Placed on the door's collision box, so it fits the normal door and the city gate
func _add_shimmer() -> void:
	var shape: CollisionShape3D = door_body.get_node_or_null("CollisionShape3D") as CollisionShape3D if door_body else null
	if shape == null:
		return
	var size := Vector3(2.1, 4.2, 0.2)
	if shape.shape is BoxShape3D:
		size = (shape.shape as BoxShape3D).size
	var holder := Node3D.new()
	holder.name = "Shimmer"
	add_child(holder)
	holder.global_transform = shape.global_transform   # middle of the door, turned like it

	# Soft golden glow on the ground in front of and behind the door (no shadows: lights both sides)
	_shimmer_light = OmniLight3D.new()
	_shimmer_light.light_color = shimmer_color
	_shimmer_light.omni_range = maxf(size.x, 2.0) + 2.0
	_shimmer_light.light_energy = shimmer_energy * 0.35
	holder.add_child(_shimmer_light)
	_shimmer_light.position = Vector3(0, -size.y * 0.2, 0)
	_shimmer_tween = create_tween().set_loops()
	_shimmer_tween.tween_property(_shimmer_light, "light_energy", shimmer_energy, shimmer_pulse_time).set_trans(Tween.TRANS_SINE)
	_shimmer_tween.tween_property(_shimmer_light, "light_energy", shimmer_energy * 0.35, shimmer_pulse_time).set_trans(Tween.TRANS_SINE)

	# A few golden sparkles drifting up along the door
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.08
	quad.material = material
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	fade.colors = PackedColorArray([Color(shimmer_color, 0.0), Color(shimmer_color, 1.0), Color(shimmer_color, 0.0)])
	_sparkles = CPUParticles3D.new()
	_sparkles.mesh = quad
	_sparkles.amount = 16
	_sparkles.lifetime = 1.8
	_sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_sparkles.emission_box_extents = Vector3(size.x * 0.5, size.y * 0.45, 0.35)
	_sparkles.direction = Vector3.UP
	_sparkles.spread = 25.0
	_sparkles.initial_velocity_min = 0.1
	_sparkles.initial_velocity_max = 0.35
	_sparkles.gravity = Vector3(0, 0.1, 0)
	_sparkles.scale_amount_min = 0.6
	_sparkles.scale_amount_max = 1.3
	_sparkles.color_ramp = fade
	holder.add_child(_sparkles)
	_sparkles.emitting = true


func _stop_shimmer() -> void:
	if _shimmer_tween:
		_shimmer_tween.kill()
	if _shimmer_light:
		create_tween().tween_property(_shimmer_light, "light_energy", 0.0, 0.6)
	if _sparkles:
		_sparkles.emitting = false


# Shown above the door (Menues/interaction_prompt.gd)
func get_prompt(_player: Node) -> String:
	if is_open or GameManager.has_item(Collectible.ItemType.KEY):
		return ""   # (with the key it opens by itself)
	return "Locked: needs the Key"
