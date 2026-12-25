extends CharacterBody3D

enum Mode { REST, RISE, ROAM, RETURN, LAND }
var mode=Mode.REST
var home:Vector3
var destination:Vector3
var world:Node3D
var phase=0.
var timer=0.
var cruise=6.
var trips=0
var wings=[]
var tips=[]
var model=Node3D.new()
var neck:MeshInstance3D
var legs:MeshInstance3D
var startled=false
var landings=0

func part(parent:Node3D,id:String)->MeshInstance3D:
	var mesh_node=MeshInstance3D.new()
	mesh_node.mesh=load("res://meshes/"+id+".res")
	mesh_node.name=id
	parent.add_child(mesh_node)
	return mesh_node

func build(scene:Node3D,roost:Vector3):
	world=scene
	home=roost+Vector3.UP*.38
	position=home
	timer=randf_range(5.,31.)
	cruise=randf_range(5.1,8.3)
	phase=randf()*TAU
	rotation.y=phase
	collision_layer=4
	collision_mask=1
	motion_mode=MOTION_MODE_FLOATING
	var hull=CollisionShape3D.new()
	hull.shape=SphereShape3D.new()
	hull.shape.radius=.16
	add_child(hull)
	add_child(model)
	part(model,"Egret")
	neck=part(model,"Neck")
	legs=part(model,"Legs")
	for side in [-1,1]:
		var pivot=Node3D.new()
		pivot.scale.x=side
		model.add_child(pivot)
		var wing=part(pivot,"Wing")
		wings.append(wing)
		var tip=part(wing,"Tips")
		tip.position=Vector3(.47,.115,-.18)
		tips.append(tip)
	pose(1.)

func take_off(alarm:bool):
	mode=Mode.RISE
	startled=alarm
	timer=randf_range(1.65,2.7)
	trips=randi_range(2,5)
	var away=global_position-world.walker.position
	destination=position+Vector3(away.x,0,away.z).normalized()*3.+Vector3.UP*13.

func roam():
	mode=Mode.ROAM
	timer=randf_range(5.,11.)
	destination=Vector3(randf_range(-32.,28.),randf_range(23.,41.),randf_range(-83.,-12.))
	trips-=1

func pose(dt):
	var fold=mode==Mode.REST
	var reach=clampf(velocity.length()/3.,0.,1.)
	legs.rotation.x=-1.46*reach
	neck.rotation.x=lerp_angle(neck.rotation.x,-.42*reach+.135*sin(phase*.32),minf(1.,dt*7.))
	var glide=mode==Mode.ROAM and sin(phase*.126)>.11
	for i in 2:
		var wing:MeshInstance3D=wings[i]
		wing.rotation.y=lerp_angle(wing.rotation.y,-1.32 if fold else 0.,minf(1.,dt*10.))
		wing.rotation.z=lerp_angle(wing.rotation.z,0. if fold else (.14 if glide else .27+.99*sin(phase)),minf(1.,dt*24.))
		tips[i].rotation.y=lerp_angle(tips[i].rotation.y,1.89 if fold else 0.,minf(1.,dt*9.))
		tips[i].rotation.z=0. if fold or glide else -.32-.45*cos(phase)
		wing.scale=wing.scale.lerp(Vector3(.57,.63,.37) if fold else Vector3.ONE,minf(1.,dt*9.))

func _physics_process(dt):
	phase+=dt*(3. if mode==Mode.REST else 16.)
	timer-=dt
	var distance=position.distance_to(world.walker.position)
	if mode==Mode.REST:
		if distance<4.4 or timer<=0.: take_off(distance<4.4)
		pose(dt)
		return
	if mode==Mode.RISE and (timer<0. or position.y>home.y+11.): roam()
	if mode==Mode.ROAM and (timer<0. or position.distance_to(destination)<2.):
		if trips>0: roam()
		else:
			mode=Mode.RETURN
			destination=home+Vector3.UP*11.
			timer=28.
	if mode==Mode.RETURN:
		if position.distance_to(destination)<1.4:
			mode=Mode.LAND
			destination=home
			timer=8.
		elif timer<0.: roam()
	if mode==Mode.LAND:
		if distance<4.4 or timer<0.: take_off(distance<4.4)
		elif position.distance_to(home)<.12:
			position=home
			mode=Mode.REST
			velocity=Vector3.ZERO
			timer=randf_range(10.,34.)
			landings+=1
			model.rotation=Vector3.ZERO
			return
	var to_goal=destination-position
	var steering=to_goal.normalized()
	if mode==Mode.ROAM or mode==Mode.RETURN:
		for other in get_parent().get_children():
			if other==self:continue
			var delta_pos=position-other.position
			if delta_pos.length_squared()<10.: steering+=delta_pos.normalized()*(1.-delta_pos.length()/3.2)
		var ahead=position+steering*5.
		var clearance=world.height_at(ahead.x,ahead.z)+9.
		if ahead.distance_to(Vector3(46.,ahead.y,-84.))<10.:clearance=54.
		if ahead.y<clearance and to_goal.length()>5.: steering.y+=1.85
	var pace=minf(cruise,to_goal.length()*1.6)
	if mode==Mode.LAND:pace=minf(3.4,to_goal.length()*2.2)
	velocity=velocity.move_toward(steering.normalized()*pace,dt*12.)
	if Vector2(velocity.x,velocity.z).length()>.14:
		var turn=angle_difference(rotation.y,atan2(-velocity.x,-velocity.z))
		rotation.y+=clampf(turn,-2.7*dt,2.7*dt)
		model.rotation.z=lerpf(model.rotation.z,clampf(turn,-.48,.48),dt*4.)
	model.rotation.x=clampf(velocity.y*.056,-.27,.29)
	move_and_slide()
	pose(dt)
