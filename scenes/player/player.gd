extends CharacterBody3D


const SPEED = 5.0
const JUMP_VELOCITY = 6.5
const SENSITIVITY = 0.003

#dash
const DASH_SPEED = 20.0
const DASH_DURATION = 0.3
const DASH_COOLDOWN = 0.6
var is_dashing = false
var can_dash = true

#slide
const SLIDE_SPEED = 15.0
const SLIDE_FRICTION = 15.0 #more friction, less slide
const MIN_SLIDE_SPEED = 4.0 #sliding ends if speed drops below this
const SLIDE_STEER = 2.5
const SLIDE_COOLDOWN = 0.3
var is_sliding = false
var slide_dir = Vector3.ZERO
var current_slide_speed = 0.0
var can_slide = true

#slide camera
const STAND_HEAD_Y = 1.6
const SLIDE_HEAD_Y = 0.8
const STAND_HEIGHT = 2.0
const SLIDE_HEIGHT = 1.0

#head bobs
const BOB_FREQ = 3.0
const BOB_AMP = 0.08
var t_bob = 0.0

@onready var head = $Head
@onready var camera = $Head/Camera3D
@onready var col_shape = $CollisionShape3D

func _ready():
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _unhandled_input(event):
	if event is InputEventMouseMotion:
		head.rotate_y(-event.relative.x * SENSITIVITY)
		camera.rotate_x(-event.relative.y * SENSITIVITY)
		camera.rotation.x = clamp(camera.rotation.x, deg_to_rad(-40), deg_to_rad(60))

func _physics_process(delta: float) -> void:
	# Add the gravity.
	if not is_on_floor() and not is_dashing:
		velocity += get_gravity() * delta

	# Get the input direction and handle the movement/deceleration.
	# As good practice, you should replace UI actions with custom gameplay actions.
	var input_dir := Input.get_vector("left", "right", "up", "down")
	var direction = (head.transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
		
	if Input.is_action_just_pressed("dash") and can_dash and direction != Vector3.ZERO:
		if is_sliding:
			stop_slide()
		start_dash(direction)
	
	if Input.is_action_just_pressed("slide") and is_on_floor and not is_sliding:
		start_slide(direction)
	elif Input.is_action_just_released("slide") and is_sliding:
		stop_slide()
	
	# Handle jump.
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY
		if is_sliding:
			stop_slide()
			
	if is_dashing:
		camera.transform.origin = camera.transform.origin.lerp(Vector3.ZERO, delta * 15.0)
	elif is_sliding:
		var right_vec = head.transform.basis.x.normalized()
		slide_dir = (slide_dir + right_vec * input_dir.x * SLIDE_STEER * delta).normalized()
		
		current_slide_speed = move_toward(current_slide_speed, 0.0, SLIDE_FRICTION * delta)
			
		velocity.x = slide_dir.x * current_slide_speed
		velocity.z = slide_dir.z * current_slide_speed
		
		if current_slide_speed <= MIN_SLIDE_SPEED or not is_on_floor():
			stop_slide()
			
		camera.transform.origin = camera.transform.origin.lerp(Vector3.ZERO, delta * 15.0)
	else:
		if is_on_floor():
			if direction:
				velocity.x = direction.x * SPEED
				velocity.z = direction.z * SPEED
			else:
				velocity.x = move_toward(velocity.x, 0, SPEED)
				velocity.z = move_toward(velocity.z, 0, SPEED)
		
			t_bob += delta * velocity.length() * float(is_on_floor())
			camera.transform.origin = _headbob(t_bob)
		else:
			if direction:
				var air_speed = max(SPEED, Vector3(velocity.x, 0, velocity.z).length())
				velocity.x = lerp(velocity.x, direction.x * air_speed, 3.0 * delta)
				velocity.z = lerp(velocity.z, direction.z * air_speed, 3.0 * delta)
			camera.transform.origin = camera.transform.origin.lerp(Vector3.ZERO, delta * 15.0)
	
	#camera stuff
	var target_head_y = SLIDE_HEAD_Y if is_sliding else STAND_HEAD_Y
	head.position.y = lerp(head.position.y, target_head_y, 15.0 * delta)

	if col_shape and col_shape.shape is CapsuleShape3D:
		var target_h = SLIDE_HEIGHT if is_sliding else STAND_HEIGHT
		col_shape.shape.height = lerp(col_shape.shape.height, target_h, 15.0 * delta)
		col_shape.position.y = col_shape.shape.height / 2.0
	
	move_and_slide()
	
func _headbob(time) -> Vector3:
	var pos = Vector3.ZERO
	pos.y = sin(time * BOB_FREQ) * BOB_AMP
	pos.x = cos(time * BOB_FREQ / 2) * BOB_AMP
	return pos

func start_dash(dash_dir: Vector3) -> void:
	is_dashing = true
	can_dash = false
		
	velocity.x = dash_dir.x * DASH_SPEED
	velocity.z = dash_dir.z * DASH_SPEED
	velocity.y = 0.0
	
	await get_tree().create_timer(DASH_DURATION).timeout
	is_dashing = false
	
	await get_tree().create_timer(DASH_COOLDOWN).timeout
	can_dash = true
	
func start_slide(wish_dir: Vector3) -> void:
	is_sliding = true
	can_slide = false
	
	if wish_dir != Vector3.ZERO:
		slide_dir = wish_dir
	else:
		slide_dir = -head.transform.basis.z.normalized()
		slide_dir.y = 0
		slide_dir = slide_dir.normalized()
	
	var current_horiz_speed = Vector3(velocity.x, 0, velocity.z).length()
	current_slide_speed = max(SLIDE_SPEED, current_horiz_speed)

func stop_slide() -> void:
	if not is_sliding:
		return
	is_sliding = false
	
	await get_tree().create_timer(SLIDE_COOLDOWN).timeout
	can_slide = true
	
	
