extends Node3D
## Three villagers, each with their own animation.
signal sound_cue(key:String, gain:float, pan:float)
const HOME:={"fruit":Vector3(4.,0.,11.05),"tea":Vector3(8.35,.32,-16.63),"porter":Vector3(-6.75,0.,-8.22)}
const EDGE:=6.75
const SPEED:=1.03
const STOP:=3.0
const PATH_LENGTH:=2.*EDGE
const LEG:=PATH_LENGTH/SPEED
const STRIDE:=PATH_LENGTH/10.0
const BASE_PATH:="res://landing/life/"
var loaded:=false
var cast:={}
var world
var walker
enum Service { WAITING, GREETING, POURING, READY, OFFERING, SERVED }
const TEA_READY:=32
const VISIT_RESET:=5.
# Service belongs to a visit, not the dialogue box. Never restart on E.

var clock:=10.60
var rest_on_bank:=false
var blocked:=0.
var sounds:={}
var talk
var active:=""
var still:=0.
var hear:=""
var previous_creak:=-1
var focus:=0.
var last_talk:=""

func _ready():
	process_physics_priority=45
	process_priority=55
	world=get_parent()
	walker=world.walker
	position=world.BASE
	var manifest=JSON.parse_string(FileAccess.get_file_as_string(BASE_PATH+"manifest.json"))
	if not manifest is Dictionary or not manifest.get("people") is Array:return
	for info in manifest.people:
		var id:String=info.id
		if not HOME.has(id) or cast.has(id):return
		var image:=(load(BASE_PATH+id+".png") as Texture2D).get_image()
		if not image:return
		var cols:=int(info.cols)
		var frames:=int(info.frames)
		var rows:=ceili(float(frames)/cols)
		if image.get_width()%cols or image.get_height()%rows:return
		var size:=Vector2(image.get_width()/cols,image.get_height()/rows)
		var unit:float=info.metres/info.pixels
		var actor:=Node3D.new()
		actor.name=id
		actor.position=HOME[id]
		add_child(actor)
		var sprite:MeshInstance3D=world.traveller.standing_sprite(actor,image,info.metres)
		sprite.name="Sprite"
		sprite.mesh.size=size*unit
		sprite.position.y=(info.foot-size.y*.5)*unit
		sprite.material_override.set_shader_parameter("cell_size",size)
		var body:=StaticBody3D.new()
		body.name="Body"
		var shape:=CylinderShape3D.new()
		shape.height=info.metres
		shape.radius=.25 if id=="porter" else .285
		var collision:=CollisionShape3D.new()
		collision.shape=shape
		collision.position.y=shape.height*.5
		body.add_child(collision)
		actor.add_child(body)
		var mug:Texture2D
		if id!="porter":
			var rect:=Rect2i(0,5,int(size.x),192)
			rect.position.x=10 if id=="fruit" else 42
			rect.size.x=201
			var head:=image.get_region(rect)
			head.fix_alpha_edges()
			mug=ImageTexture.create_from_image(head)
		else:
			for sign_x in [-1,1]:
				var shade:MeshInstance3D=actor.get_node("ContactShadow").duplicate()
				actor.add_child(shade)
				shade.position.x=sign_x*.9
				shade.position.y=.014
				shade.scale=Vector3(.65,1.,.48)
				shade.transparency=.63
		actor.set_meta("frame",0)
		actor.set_meta("facing",1)
		cast[id]={"node":actor,"sprite":sprite,"info":info,"cols":cols,"frames":frames,"portrait":mug,
			"state":Service.WAITING,"seconds":0.,"away":0.,"request":false,"pours":0}
		if id=="tea":pose(cast[id],TEA_READY)
	if cast.size()!=HOME.size():return
	talk=preload("res://landing/HerbalTalk.gd").new()
	add_child(talk)
	if DisplayServer.get_name()!="headless":
		for key in ["basket","creak","pour","cup"]:
			var pl:=AudioStreamPlayer3D.new()
			pl.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
			pl.panning_strength = 1.8
			var path:String=("res://landing/cues/life_"+key+".wav")
			pl.stream=load(path)
			add_child(pl)
			sounds[key]=pl
	loaded=true
	move_porter(0.)

func sound(key:String,at:Vector3):
	var loc:Vector3=at-walker.global_position
	var gain:=.91*(1.-smoothstep(1.55,8.2,loc.length()))
	if gain<.045:return
	var pan:=clampf(loc.dot(world.cam.global_basis.x)*.14,-.68,.68)
	sound_cue.emit(key,gain,pan)
	if sounds.has(key):
		var player: AudioStreamPlayer3D = sounds[key]
		player.global_position = at + Vector3.UP
		player.volume_db = linear_to_db(gain) - (6.0 if key == "creak" else 1.0)
		player.play()

func pose(p:Dictionary,idx:int):
	if p.node.get_meta("frame")==idx:return
	p.node.set_meta("frame",idx)
	p.sprite.material_override.set_shader_parameter("cell",Vector2(idx%p.cols,floori(float(idx)/p.cols)))

func enter_service(p:Dictionary,state:Service):
	p.state=state
	p.seconds=0.

func serve(id:String,dt:float):
	var p:Dictionary=cast[id]
	var tea:=id=="tea"
	var local:Vector3=walker.global_position-world.BASE
	var dist:float=walker.global_position.distance_to(p.node.global_position)
	var inside:=local.z < -11.3 and local.z > -19.85 and local.x>5. and local.x<15.
	var arrives:bool=inside and dist<4.35 if tea else dist<3.35
	var gone:bool=not inside and dist>5.8 if tea else dist>6.
	p.away=p.away+dt if gone else 0.
	if p.away>VISIT_RESET and p.state!=Service.WAITING:
		enter_service(p,Service.WAITING)
		p.request=false
		p.pours=0
		pose(p,TEA_READY if tea else 0)
	if p.state==Service.WAITING and (arrives or p.request):
		enter_service(p,Service.POURING if tea else Service.GREETING)
	p.seconds+=dt
	var step:=floori(p.seconds*float(p.info.fps))
	match p.state:
		Service.GREETING:
			if step>=5 and int(p.node.get_meta("frame"))<5:sound("basket",p.node.global_position)
			pose(p,mini(step,p.frames-1))
			if step>=p.frames:enter_service(p,Service.SERVED)
		Service.POURING:
			# Lift the upright pot, tip it, then bring it back upright.
			step=floori(p.seconds*17.)
			var idx:=TEA_READY-step if step<5 else step-5
			if step>=14 and p.pours==0:
				sound("pour",p.node.global_position)
				p.pours=1
			pose(p,mini(idx,TEA_READY))
			if step>=TEA_READY+5:enter_service(p,Service.READY)
		Service.READY:
			if gone:
				p.request=false
				enter_service(p,Service.SERVED)
			elif p.request and active==id:
				enter_service(p,Service.OFFERING)
				sound("cup",p.node.global_position)
		Service.OFFERING:
			pose(p,mini(TEA_READY+step,p.frames-1))
			if TEA_READY+step>=p.frames:enter_service(p,Service.SERVED)

func move_porter(dt:float):
	var p:Dictionary=cast.porter
	var a:Node3D=p.node
	var delta:Vector3=walker.global_position-a.global_position
	if rest_on_bank and absf(a.position.x+EDGE)<.001 and clock>2.*(LEG+STOP)-.04:
		pose(p,4)
		return
	var heading:int=a.get_meta("facing")
	# Give way to the player along the narrow lane. Do not shove the walker.
	var in_path:=absf(delta.z)<.60 and absf(delta.y)<1.3 and delta.x*heading>=0. and absf(delta.x)<1.14
	var moving:=fmod(clock,LEG+STOP)<LEG
	if in_path and moving:
		blocked+=dt
		if blocked<1.75:return
		# Turn at the current position and walk back towards the previous stop.
		clock=(LEG+STOP if heading>0 else 0.)+(EDGE-heading*a.position.x)/SPEED
		blocked=0.
	else:blocked=0.
	clock=fposmod(clock+dt,2.*(LEG+STOP))
	var direction:=1 if clock<LEG+STOP else -1
	var along:=fmod(clock,LEG+STOP)
	var meters:=minf(PATH_LENGTH,along*SPEED)
	a.position.x=direction*(meters-EDGE)
	var phase:=meters/STRIDE
	# Frames 4 and 16 of this 24-frame, two-step cycle bring both feet together.
	var idx:=posmod(roundi(phase*p.frames)+4,p.frames)
	if along>=LEG:idx=4
	pose(p,idx)
	a.set_meta("facing",direction)
	var bucket:=floori(phase)
	if bucket!=previous_creak and along<LEG and bucket%2==0 and dt>0.:
		sound("creak",a.global_position)
	previous_creak=bucket

func _physics_process(dt):
	if not loaded:return
	move_porter(dt)
	serve("fruit",dt)
	serve("tea",dt)
	frame_conversation(dt)
	var v:Vector3=walker.velocity
	still=still+dt if v.length_squared()<.02 else 0.

func frame_conversation(dt:float):
	# For the usual approach, bring both people into the same eye-level shot.
	# Never swing a hand-rotated or first-person view through a wall.
	var cam:Camera3D=world.cam
	if not active.is_empty():last_talk=active
	if last_talk.is_empty():return
	var hero:Vector3=walker.global_position
	var shop:Vector3=cast[last_talk].node.global_position
	var offset:=hero-shop
	var from_aisle:bool=offset.x>.68 if last_talk=="tea" else offset.x<-.68
	var zoom:bool=from_aisle and absf(wrapf(walker.yaw,-PI,PI))<.8 and walker.distance>=3. and absf(offset.z)<2.85
	focus=move_toward(focus,1. if zoom and not active.is_empty() else 0.,dt*1.65)
	if focus<=0. or offset.length_squared()>13.:
		focus=0.
		if active.is_empty():last_talk=""
		return
	var centre:Vector3=(hero+shop)*.5
	centre.z+=maxf(0.,absf(offset.z)-.76)*.5
	var target:=centre+Vector3.UP*.96
	var view:=centre+Vector3(.15 if last_talk=="tea" else -.18,2.07,4.78)
	var ratio:=smoothstep(0.,1.,focus)
	cam.global_transform=cam.global_transform.interpolate_with(Transform3D(Basis.looking_at(target-view),view),ratio)
	cam.fov=lerpf(cam.fov,48.,ratio)

func _process(_dt):
	if not loaded:return
	var cam:Camera3D=world.cam
	for id in cast:
		var p:Dictionary=cast[id]
		var axes:=Basis(Vector3.UP,cam.global_rotation.y)
		if id=="porter":
			# Preserve the direction of travel when the player looks back.
			var side:=1 if cam.global_basis.x.x>=0. else -1
			axes.x*=side*int(p.node.get_meta("facing"))
		p.sprite.basis=axes
	if not active.is_empty():return
	hear=listener()
	if hear.is_empty() or still<.52:
		talk.hide_hint()
	else:
		var p:Dictionary=cast[hear]
		var pos:Vector3=p.node.global_position+Vector3.UP*(p.info.metres+.065)
		var nickname := String(p.info.name).rsplit("·", true, 1)[-1].strip_edges()
		talk.show_hint(cam.unproject_position(pos), nickname)

func listener() -> String:
	if walker.in_dialogue or not walker.is_on_floor():return ""
	for id in ["fruit","tea"]:
		var other:Vector3=cast[id].node.global_position
		var d:Vector3=walker.global_position-other
		if absf(d.y)<.165 and d.length_squared()<2.62*2.62 and world.cam.is_position_in_frustum(other+Vector3.UP*1.45):
			return id
	return ""

func handle(event:InputEvent)->bool:
	if not loaded:return false
	if event is InputEventMouse:return not active.is_empty()
	if not event is InputEventKey or not event.pressed or event.echo:return false
	if not active.is_empty():
		if event.keycode in [KEY_ESCAPE,KEY_E,KEY_R]:
			active=""
			walker.in_dialogue=false
			talk.dismiss()
			still=0.
		return event.keycode!=KEY_R
	if event.keycode!=KEY_E:return false
	var id:=listener()
	if id.is_empty():return false
	var p:Dictionary=cast[id]
	active=id
	walker.in_dialogue=true
	walker.velocity=Vector3.ZERO
	world.traveller.face_towards(p.node.global_position)
	if p.state!=Service.SERVED:p.request=true
	talk.setup(p.portrait)
	talk.seal = p.info.seal
	var line: String = p.info.line
	if id == "tea":
		if world.herbalist and world.herbalist.has_parcel:
			line = p.info.parcel_line
		elif p.state == Service.READY:
			line = p.info.ready_prefix + line
	talk.show_line(p.info.name,line,true)
	return true
