class_name Watchtower
extends Enemy

@export var rotation_interval := 5.0  # Time spent looking in one direction
@export var rotation_angle_step := 90.0 # Degrees to rotate each interval
@export var alarm_hold_time := 1.0      # Keeps ringing this long after losing sight of the player
@export var alert_radius := 36.0        # Only guards this close (on the ground, 3 cells of 12 m) hear the alarm

@export_group("View display")
## The sight is drawn on the ground as a cone in the colour of the light, cut off where walls
## and houses block the view (the same rays the watchman sees with)
@export var cone_rays := 32
@export var cone_alpha := 0.22          # opacity near the watchman, fades to a third at the far end
## The spotlight is aimed so it lights the ground from this distance in front of the watchman to
## detect_range (and throws shadows behind houses)
@export var light_near := 1.0
@export var light_energy := 1.6
@export var light_position := Vector3(0, 1.3, -0.4)   # head height, a bit in front of the face

var watch_timer := 0.0
var target_yaw := 0.0
var alarm_timer := 0.0
var model_snapped := false
var _cone: MeshInstance3D
var _cone_mesh: ImmediateMesh
var _cone_angle := 0.0
var _ground_y := 0.0

func _ready() -> void:
	super._ready()
	# Disable components or movement agents that watchtowers don't need
	if agent:
		agent.queue_free()
	if anim and anim.has_animation("Alarm"):
		anim.get_animation("Alarm").loop_mode = Animation.LOOP_LINEAR
	_ground_y = global_position.y + model_offset.y
	_cone_angle = view_angle
	_aim_light()
	_setup_cone()

func _physics_process(delta: float) -> void:
	# Watchtowers don't walk, use gravity, or follow patrol points, 
	# but they DO need to check if they spot the player.
	if not model_snapped:
		_snap_model_to_floor()
	_update_chase_state(delta)
	_update_view_cone(delta)
	_update_indicator()

	# Watching a coin: narrow view until the time is up
	if distracted:
		distract_wait_timer -= delta
		if distract_wait_timer <= 0.0:
			distracted = false

	# Handle looking into different directions every 5 seconds
	watch_timer += delta
	if watch_timer >= rotation_interval:
		watch_timer = 0.0
		target_yaw += deg_to_rad(rotation_angle_step)

	# Smoothly rotate towards the target view direction
	var current_rot = rotation.y
	rotation.y = lerp_angle(current_rot, target_yaw, delta * 3.0)

	# Ring the bell while the player is in sight (and a moment longer), otherwise stand watch
	alarm_timer = maxf(alarm_timer - delta, 0.0)
	_play("Alarm" if alarm_timer > 0.0 else "Idle", 0.15)

func _is_alarmed() -> bool:
	return alarm_timer > 0.0

# Heard a noise: turn towards it and keep looking there for investigate_time
func hear_noise(source: Vector3) -> void:
	var to_noise := source - global_position
	target_yaw = atan2(-to_noise.x, -to_noise.z)
	watch_timer = rotation_interval - investigate_time

# A coin landed nearby: look at it for distract_wait_time (away from the player, hopefully)
func distract(target: Vector3) -> void:
	var to_coin := target - global_position
	target_yaw = atan2(-to_coin.x, -to_coin.z)
	watch_timer = rotation_interval - distract_wait_time
	distracted = true
	distract_wait_timer = distract_wait_time

# Override what happens when the player is spotted
func _update_chase_state(delta: float) -> void:
	if player == null:
		return

	var to_player := player.global_position - global_position
	var distance := to_player.length()
	to_player.y = 0
	var forward := -global_transform.basis.z
	var in_view := forward.angle_to(to_player) < deg_to_rad(_current_view_angle())

	# The "?" fills while it sees the player; once it is full the tower rings the alarm for everyone
	var sees := distance < detect_range and in_view and _can_see_player()
	if _add_suspicion(sees, distance, delta) and sees:
		_alert_nearby_guards()

func _alert_nearby_guards() -> void:
	if alarm_timer <= 0.0:
		GameManager.player_spotted.emit()
	alarm_timer = alarm_hold_time
	print("Watchtower spotted the player! Alerting guards...")
	# Only the guards within alert_radius hear the bell and join the chase
	for node in get_tree().get_nodes_in_group("enemy"):
		if node is Enemy and not node is Watchtower and _flat_distance_to(node.global_position) <= alert_radius:
			node.ordered_to_chase(player)


# The towers are placed at different heights and don't use gravity: put the model's feet on the floor below
func _snap_model_to_floor() -> void:
	model_snapped = true
	if model == null:
		return
	var query := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * 5.0)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		model.global_position.y = hit.position.y
		_ground_y = hit.position.y
		_aim_light()


# ---- showing the sight ----

# A spotlight makes an oval on the ground. Aimed like this it covers the ground from light_near to
# detect_range in front of the watchman: the cone's lower edge hits the ground at light_near,
# the upper edge at detect_range.
func _aim_light() -> void:
	vision_light.position = light_position
	var height := maxf(global_position.y + light_position.y - _ground_y, 0.5)
	var to_near := atan(height / light_near)
	var to_far := atan(height / detect_range)
	vision_light.rotation = Vector3(-(to_near + to_far) * 0.5, 0, 0)   # pitch down to the middle
	vision_light.spot_angle = rad_to_deg(to_near - to_far) * 0.5
	vision_light.spot_range = Vector2(height, detect_range).length() + 0.5
	vision_light.light_energy = light_energy
	vision_light.shadow_enabled = true   # houses and walls throw shadows where it can't see


func _setup_cone() -> void:
	_cone_mesh = ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cone = MeshInstance3D.new()
	_cone.mesh = _cone_mesh
	_cone.material_override = material
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cone.top_level = true   # drawn in world space, doesn't turn with the watchman
	add_child(_cone)
	_cone.global_transform = Transform3D.IDENTITY


# The light stays aimed as it is; the ground cone follows the field of view (narrower while
# watching a coin) and the colour of the light (patrol, alarm, noise)
func _update_view_cone(delta: float) -> void:
	_cone_angle = lerpf(_cone_angle, _current_view_angle(), minf(delta * 5.0, 1.0))
	_draw_cone()


# Fan of rays at eye height, like the check in _can_see_player: each ray stops at the first wall
func _draw_cone() -> void:
	if _cone_mesh == null:
		return
	var eye := global_position + Vector3.UP * eye_height
	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var reach := _current_detect_range()
	var half := deg_to_rad(_cone_angle)
	var space := get_world_3d().direct_space_state
	var apex := Vector3(global_position.x, _ground_y + 0.04, global_position.z)
	var color := vision_light.light_color

	var points: Array[Vector3] = []
	var alphas: Array[float] = []
	for i in cone_rays + 1:
		var dir := forward.rotated(Vector3.UP, lerpf(-half, half, float(i) / cone_rays))
		var dist := reach
		var query := PhysicsRayQueryParameters3D.create(eye, eye + dir * reach, 0b11)   # floor + houses/props
		query.exclude = [get_rid()]
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			dist = Vector2(hit.position.x - eye.x, hit.position.z - eye.z).length()
		points.append(apex + dir * dist)
		alphas.append(cone_alpha * lerpf(1.0, 0.33, dist / reach))

	_cone_mesh.clear_surfaces()
	_cone_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in cone_rays:
		_cone_mesh.surface_set_color(Color(color, cone_alpha))
		_cone_mesh.surface_add_vertex(apex)
		_cone_mesh.surface_set_color(Color(color, alphas[i]))
		_cone_mesh.surface_add_vertex(points[i])
		_cone_mesh.surface_set_color(Color(color, alphas[i + 1]))
		_cone_mesh.surface_add_vertex(points[i + 1])
	_cone_mesh.surface_end()
