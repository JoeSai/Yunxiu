extends CharacterBody3D

signal entered_water
var in_dialogue := false
var swimming := false
var yaw := 0.0
var pitch := -0.242
var distance := 10.1
var arm := 10.1
var water_boost:=0.0
var jump_held := false
@export var speed := 2.13
@export var sprint := 3.35

func reset():
	position = Vector3(0,21.68,15)
	velocity = Vector3.ZERO
	yaw = 0.
	pitch = -.242
	distance = 10.1
	arm = distance

func _unhandled_input(event):
	if event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
		yaw -= event.screen_relative.x*.004
		pitch = clampf(pitch-event.screen_relative.y*.004,-1.28,.46)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: distance=maxf(0.,distance-1.)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: distance=minf(21.,distance+1.)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R: reset()
			KEY_V:
				distance = 0. if distance>0. else 10.1
				pitch = -.12 if distance==0. else -.49


func _physics_process(dt):
	if in_dialogue:
		walk(Vector3.ZERO,false,false,dt)
		update_camera(dt)
		return
	yaw += (float(Input.is_key_pressed(KEY_LEFT))-float(Input.is_key_pressed(KEY_RIGHT)))*dt*1.65
	pitch = clampf(pitch+(float(Input.is_key_pressed(KEY_UP))-float(Input.is_key_pressed(KEY_DOWN)))*dt,-1.28,.46)
	var axis=Vector3(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),0.,float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
	var jump=Input.is_key_pressed(KEY_SPACE)
	walk(axis.normalized().rotated(Vector3.UP,yaw),Input.is_key_pressed(KEY_SHIFT),jump and not jump_held,dt)
	jump_held=jump
	update_camera(dt)

func walk(direction:Vector3, running:bool, jump:bool, dt:float):
	if position.y < -.37 and not swimming:
		swimming=true
		water_boost=0.
		entered_water.emit()
	if position.y > -.17: swimming=false
	var pace=3.8 if swimming else (sprint if running else speed)
	var drive=direction*pace
	velocity.x=move_toward(velocity.x,drive.x,dt*32.)
	velocity.z=move_toward(velocity.z,drive.z,dt*32.)
	if swimming:
		if jump and water_boost<=0.:
			water_boost=.26
			velocity.y=6.
		if water_boost>0.:
			water_boost-=dt
			velocity.y-=dt*17.
		else:
			velocity.y=clampf((-1.01-position.y)*6.,-1.65,2.5)
	elif jump and is_on_floor(): velocity.y=7.55
	else: velocity.y=maxf(-32.,velocity.y-20.*dt)
	if direction.length_squared()>.01:
		$Visual.rotation.y=lerp_angle($Visual.rotation.y,atan2(-direction.x,-direction.z),1.-exp(-14.*dt))
	move_and_slide()
	position.x=clampf(position.x,-126.,125.5)
	position.z=clampf(position.z,-174.,85.5)
	if position.y < -7.: reset()

func update_camera(dt):
	var camera:Camera3D=get_node("../Camera")
	var pivot=position+Vector3.UP*1.54
	var basis_cam=Basis.from_euler(Vector3(pitch,yaw,0))
	var limit=distance
	if distance>0.:
		var query=PhysicsRayQueryParameters3D.create(pivot,pivot+basis_cam.z*distance,1)
		var hit=get_world_3d().direct_space_state.intersect_ray(query)
		if hit: limit=maxf(.0,pivot.distance_to(hit.position)-.35)
	arm=minf(limit,lerpf(arm,limit,1.-exp(-6.*dt)))
	camera.position=pivot+basis_cam.z*arm
	camera.position.y=maxf(.45,camera.position.y)
	camera.rotation=Vector3(pitch+minf(arm*.019,.176),yaw,0.)
