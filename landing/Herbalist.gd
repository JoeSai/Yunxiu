extends Node3D
## The shopkeeper and the conversation portrait use one illustration.
signal cue_played(cue: String)
const HEIGHT := 1.67
const NPC_NAME := "沈青禾"
const SPEAKER := "百草堂  ·  " + NPC_NAME
const LINES := [
	"方才有只白鹤，衔着半截染血的衣袖来找我。",
	"劳烦你把这包药带上山。那只鹤会给你引路。",
	"出门往石阶上走，到了湖边再向左拐。"
]
const ART := "res://landing/herbal/"
var loaded := false
var page := -1
var has_parcel := false
var ui := preload("res://landing/HerbalTalk.gd").new()
var world
var actor
var figure:MeshInstance3D
var sounds := {}
var focus := 0.

func _ready():
	process_physics_priority=30
	process_priority=60
	world=get_parent()
	actor=world.walker
	position=world.BASE+Vector3(-7.82,.32,-16.48)
	add_child(ui)
	var full:=(load(ART+"full.png") as Texture2D).get_image()
	var portrait:=(load(ART+"portrait.png") as Texture2D).get_image()
	if not full or not portrait:
		push_error("百草堂角色图未能载入")
		return
	figure=world.traveller.standing_sprite(self,full,HEIGHT)
	ui.setup(ImageTexture.create_from_image(portrait))
	var obstacle:=StaticBody3D.new()
	var collision:=CollisionShape3D.new()
	var shape:=CylinderShape3D.new()
	shape.radius=.26
	shape.height=HEIGHT
	collision.shape=shape
	collision.position.y=HEIGHT*.5
	obstacle.add_child(collision)
	add_child(obstacle)
	for key in ["talk","parcel"]:
		var path:String=("res://landing/cues/"+key+".wav")
		if DisplayServer.get_name()=="headless" or not ResourceLoader.exists(path):continue
		var sound:=AudioStreamPlayer.new()
		sound.stream=load(path)
		add_child(sound)
		sounds[key]=sound
	loaded=true

func cue(key:String):
	cue_played.emit(key)
	if sounds.has(key):
		var player: AudioStreamPlayer = sounds[key]
		player.volume_db = -6.0 if key == "talk" else -1.5
		player.pitch_scale = 0.90 + page * 0.09 if key == "talk" else 1.0
		player.play()

func can_talk() -> bool:
	var d:Vector3=actor.global_position-global_position
	if d.length_squared()>3.05*3.05 or absf(d.y)>.15 or not actor.is_on_floor():return false
	var cam:Camera3D=world.cam
	var head:=global_position+Vector3.UP*1.48
	return cam.is_position_in_frustum(head)

func close():
	actor.in_dialogue=false
	page=-1
	ui.dismiss()

func handle(event:InputEvent) -> bool:
	if not loaded:return false
	if event is InputEventMouse:return page>=0
	if not event is InputEventKey or not event.pressed or event.echo:return false
	if event.keycode==KEY_R:
		close()
		focus=0.
		return false
	if event.keycode==KEY_ESCAPE and page>=0:
		close()
		return true
	if event.keycode!=KEY_E:return page>=0
	if page<0:
		if not can_talk():return false
		actor.in_dialogue=true
		actor.velocity=Vector3.ZERO
		world.traveller.face_towards(global_position)
		page=2 if has_parcel else 0
	elif page==0:
		page=1
	else:
		var accept:=page==1 and not has_parcel
		close()
		if accept:
			has_parcel=true
			ui.show_receipt()
			cue("parcel")
		return true
	ui.show_line(SPEAKER,LINES[page],page==2,"收下药包" if page==1 else "")
	cue("talk")
	return true

func _physics_process(dt):
	if not loaded:return
	# Ease towards a paired waist-height composition from the standard entrance.
	# Leave free or first-person views alone, especially behind the shop counter.
	var delta_to_actor:Vector3=actor.global_position-global_position
	var can_frame:bool=actor.distance>2. and absf(wrapf(actor.yaw,-PI,PI))<.84 and delta_to_actor.x<-.62 and delta_to_actor.z>-.2
	focus=move_toward(focus,1. if page>=0 and can_frame else 0.,dt*1.55)
	if focus<=0.:return
	var cam:Camera3D=world.cam
	var middle:Vector3=(actor.global_position+global_position)*.5
	# At the first possible interaction distance, protect the foreground
	# character's feet from the scroll just as at the counter.
	middle.z+=maxf(0.,delta_to_actor.z-.8)*.5
	var target:=middle+Vector3.UP*.94
	var eye:=middle+Vector3(-.19,2.03,4.45)
	var t:=smoothstep(0.,1.,focus)
	cam.global_transform=cam.global_transform.interpolate_with(Transform3D(Basis.looking_at(target-eye),eye),t)
	cam.fov=lerpf(cam.fov,48.,t)

func _process(_dt):
	if not loaded:return
	var cam:Camera3D=world.cam
	figure.rotation.y=cam.global_rotation.y
	if page>=0 or ui.is_receiving():return
	if can_talk():
		var head:=cam.unproject_position(global_position+Vector3.UP*(HEIGHT+.07))
		ui.show_hint(head,NPC_NAME if not has_parcel else "再聊聊")
	else:ui.hide_hint()
