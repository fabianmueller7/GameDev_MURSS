class_name ParanoidComponent
extends Node
## Paranoid guards look back over their shoulder now and then while patrolling. They turn around
## slowly (so the player sees it coming and has time to get out of sight), look back for a moment
## and turn forward again. While looking back they see less far.

@export var look_back_interval := 3.5      # Seconds walking normally between two look-backs
@export var turn_time := 1.0               # Seconds for turning around (and again for turning back)
@export var look_back_duration := 0.8      # Seconds looking straight back
@export var look_back_range_scale := 0.5   # Sees only this part of detect_range while looking back

enum Phase { WALK, TURN_BACK, LOOK, TURN_FORWARD }

var phase := Phase.WALK
var phase_timer := 0.0
var look := 0.0        # 0 = looking ahead, 1 = looking straight back
var turn_side := 1.0   # over the left or the right shoulder (random each time)


# Called every frame while the guard walks its patrol. Returns how far (in radians) the guard
# looks away from its walking direction.
func process_behavior(_enemy: CharacterBody3D, delta: float) -> float:
	phase_timer += delta
	match phase:
		Phase.WALK:
			look = 0.0
			if phase_timer >= look_back_interval:
				turn_side = 1.0 if randf() < 0.5 else -1.0
				_next(Phase.TURN_BACK)
		Phase.TURN_BACK:
			look = smoothstep(0.0, 1.0, phase_timer / turn_time)
			if phase_timer >= turn_time:
				_next(Phase.LOOK)
		Phase.LOOK:
			look = 1.0
			if phase_timer >= look_back_duration:
				_next(Phase.TURN_FORWARD)
		Phase.TURN_FORWARD:
			look = 1.0 - smoothstep(0.0, 1.0, phase_timer / turn_time)
			if phase_timer >= turn_time:
				_next(Phase.WALK)
	return PI * look * turn_side


func _next(next_phase: Phase) -> void:
	phase = next_phase
	phase_timer = 0.0


# Factor for the enemy's detect_range right now (the enemy applies it, detect_range itself stays unchanged)
func detect_range_scale() -> float:
	return lerpf(1.0, look_back_range_scale, look)
