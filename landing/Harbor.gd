extends Node3D
# Each group keeps its recorded relative timing. All coordinates in dock space.
const ROOT="res://landing/harbor/"
const AT={"elder":Vector3(-4.68,0,10.59),"kitten":Vector3(-3.12,0,9.52),"fisher":Vector3(-11.28,-1.28,.24),"ducks":Vector3(-8.5,-1.703,.3),"chase":Vector3(-13,0,-6.05)}
var loaded:=false
var time:=0.0
var world
var groups:={}
var flock
var duck_call: AudioStreamPlayer3D
var next_call := 5.0
var take:=false
var run_at:=7.0
enum Routine { REST, BUSY, PAUSE }
var routines:={}
func activity(id:String,node:Node3D)->int:
	var r:Dictionary=routines[id]
	var d:float=world.walker.global_position.distance_to(node.global_position)
	var waiting:bool=time>=r.next
	var near:bool=d<(4.6 if id=="elder" else 3.83)
	if id=="fisher":near=true
	# The first visit can prompt a gesture. After that, finish and rest.
	if r.state==Routine.PAUSE and waiting:r.state=Routine.REST
	if r.state==Routine.REST and waiting and (near or time>r.next+8.):
		r.state=Routine.BUSY
		r.start=time
	if r.state==Routine.BUSY:
		var k:=floori((time-r.start)*12.)
		if k<62:return k
		r.state=Routine.PAUSE
		r.count+=1
		var rest:float={"elder":16.,"kitten":5.5,"fisher":7.}[id]
		r.next=time+rest+fposmod(3.73*r.count,5.)
	return 0
func _ready():
	world=get_parent()
	position=world.BASE
	process_priority=56
	var manifest=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"manifest.json"))
	for info in manifest.people:
		var id:String=info.id
		var im=(load(ROOT+id+".png") as Texture2D).get_image()
		if im==null:return
		if id=="ducks":
			flock=preload("res://landing/DuckFamily.gd").new()
			flock.name="ducks"
			add_child(flock)
			flock.build(world,im,info)
			if DisplayServer.get_name() != "headless":
				duck_call = AudioStreamPlayer3D.new()
				duck_call.stream = preload("res://landing/cues/ducks.wav")
				duck_call.unit_size = 7.0
				duck_call.max_distance = 24.0
				duck_call.volume_db = -5.0
				flock.birds[3][0].add_child(duck_call)
			continue
		var node=Node3D.new()
		node.name=id
		add_child(node)
		node.position=AT[id]
		var art:MeshInstance3D=world.traveller.standing_sprite(node,im,info.metres)
		var size=Vector2(im.get_size())/8.
		var unit:float=info.metres/info.pixels
		art.mesh.size=size*unit
		art.position.y=(info.foot-size.y*.5)*unit
		art.material_override.set_shader_parameter("cell_size",size)
		groups[id]=[node,art,int(info.frames)]
		if id!="chase":
			routines[id]={"state":Routine.REST,"start":0.,"count":0,"next":12.55 if id=="fisher" else 2.5}
		var shadow=node.get_node("ContactShadow")
		if id in ["kitten","chase"]:
			var second=shadow.duplicate()
			node.add_child(second)
			second.scale=Vector3(.71,1,.65)
		if id in ["elder","kitten"]:
			var solid=StaticBody3D.new()
			var col=CollisionShape3D.new()
			col.shape=CylinderShape3D.new()
			col.shape.radius=.35
			col.shape.height=1.
			col.position.y=.50
			node.add_child(solid)
			solid.add_child(col)
	# Close the open end between the two planks of the skiff.
	var stem=MeshInstance3D.new()
	stem.mesh=BoxMesh.new()
	stem.mesh.size=Vector3(.084,.91,.228)
	var wood=StandardMaterial3D.new()
	wood.albedo_color=Color("503725")
	wood.roughness=.92
	stem.material_override=wood
	stem.position=Vector3(-9.18,-1.41,.106)
	add_child(stem)
	loaded=groups.size()+1==AT.size() and flock!=null
func _physics_process(dt):
	time+=dt
func _process(_dt):
	if not loaded:return
	flock.swim(time,get_viewport().get_camera_3d())
	if duck_call and time >= next_call and not world.walker.in_dialogue:
		if world.walker.global_position.distance_to(duck_call.global_position) < 10.0:
			duck_call.pitch_scale = 1.0 + 0.05 * sin(time)
			duck_call.play()
			next_call = time + 17.0 + 4.0 * sin(time * 0.6)
	for id in groups:
		var data=groups[id]
		var n:Node3D=data[0]
		var a:MeshInstance3D=data[1]
		var yaw:float=get_viewport().get_camera_3d().global_rotation.y
		var side:=1.
		var k:=0
		match id:
			"elder","kitten","fisher":k=activity(id,n)
			"chase":
				var t:=fposmod(time-run_at,25.)
				var forward:=t<12.5
				var x:=clampf((t if forward else t-12.5)*2.95-13.,-13.,13.)
				n.position.x=x if forward else -x
				n.visible=absf(x)<12.98 and (not take or (time>=run_at and time<run_at+9.))
				side=(1. if forward else -1.)*(1. if world.cam.global_basis.x.x>=0. else -1.)
				k=int(t*12.)%62
		var axes=Basis(Vector3.UP,yaw)
		axes.x*=side
		a.basis=axes
		if id=="chase" or id=="kitten":
			n.get_child(1).position=axes*Vector3(.43 if id=="chase" else -.35,.02,0)
			n.get_child(2).position=axes*Vector3(-.61 if id=="chase" else .35,.02,0)
		a.material_override.set_shader_parameter("cell",Vector2(k%8,k/8))
		n.set_meta("frame",k)
