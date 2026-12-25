extends Node3D

@onready var cam:Camera3D=$Camera
@onready var walker=$Walker
var mirror:Camera3D
var pond:SubViewport
var breeze:=1.
var elapsed:=0.
var terrain:=PackedFloat32Array()
var nature:Dictionary
var wind_materials:Array[ShaderMaterial]=[]
var breeze_audio: AudioStreamPlayer
var water_audio: AudioStreamPlayer
var marker:MeshInstance3D
var show_feet=false
var auto_marker=true
var closing=false
var land_body:StaticBody3D

func _ready():
	terrain=FileAccess.get_file_as_bytes("res://art/topography.bin").to_float32_array()
	nature=JSON.parse_string(FileAccess.get_file_as_string("res://nature.json"))
	add_collision()
	if DisplayServer.get_name()!="headless":
		pond=SubViewport.new()
		pond.size=Vector2i(800,450)
		pond.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		add_child(pond)
		mirror=Camera3D.new()
		mirror.cull_mask=1
		mirror.far=1450.
		pond.add_child(mirror)
		$Lake.mesh.material.set_shader_parameter("reflection",pond.get_texture())
	for id in ["leaf","grass","bloom","cloth"]:
		wind_materials.append(load("res://art/"+id+".tres"))
	for i in $Windward.mesh.get_surface_count():
		var source=$Windward.mesh.surface_get_material(i)
		if source.get_shader_parameter("style")==2:
			var unique=source.duplicate()
			unique.set_shader_parameter("style",12)
			wind_materials.append(unique)
			$Windward.set_surface_override_material(i,unique)
	get_tree().auto_accept_quit=false
	if mirror:soundscape()
	marker=MeshInstance3D.new()
	marker.name="Footprint"
	marker.mesh=PlaneMesh.new()
	marker.mesh.size=Vector2(1.18,1.18)
	marker.material_override=ShaderMaterial.new()
	marker.material_override.shader=preload("res://art/foot.gdshader")
	marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.visible=false
	add_child(marker)
	var litter=preload("res://Litter.gd").new()
	$Leaves.add_child(litter)
	litter.setup(self)
	var roosts=[Vector2(2.4,10.6),Vector2(-2.65,9.4),Vector2(-17.6,20.4),Vector2(-24.9,13.1),Vector2(57.,-24.),Vector2(60.,-59.),Vector2(-49.,-26.),Vector2(-48.,-21.),Vector2(39.,-70.),Vector2(17.,16.7),Vector2(-14.,36.),Vector2(29.,15.),Vector2(-37.,19.)]
	for i in roosts.size():
		var bird=preload("res://Egret.tscn").instantiate()
		$Birds.add_child(bird)
		var point=roosts[i]
		bird.build(self,Vector3(point.x,height_at(point.x,point.y),point.y))
		if i>=6:
			bird.position=Vector3(randf_range(-29.,24.),randf_range(27.,39.),randf_range(-76.,-19.))
			bird.trips=randi_range(1,4)
			bird.roam()


func height_at(x:float,z:float)->float:
	var u=clampf(2.*x+256.,0.,510.999)
	var v=clampf(2.*z+352.,0.,526.999)
	var i=floori(u)+512*floori(v)
	var f=u-floorf(u)
	return lerpf(lerpf(terrain[i],terrain[i+1],f),lerpf(terrain[i+512],terrain[i+513],f),v-floorf(v))

func solid(shape:Shape3D,pos:Vector3):
	var collider=CollisionShape3D.new()
	collider.shape=shape
	collider.position=pos
	land_body.add_child(collider)
	return collider

func add_collision():
	land_body=StaticBody3D.new()
	land_body.name="Land"
	add_child(land_body)
	var heights=HeightMapShape3D.new()
	heights.map_width=512
	heights.map_depth=528
	var data=terrain.duplicate()
	for i in data.size(): data[i]*=2.
	heights.map_data=data
	solid(heights,Vector3(-.25,0,-44.25)).scale=Vector3.ONE*.5
	for item in [$ArhatSpire,$Wayside,$Bridges,$Ridge,$Sail0,$Sail1,$Sail2,$Sail3,$Sail4]:
		item.create_trimesh_collision()
	for b in [[-6.9,9,1.15],[-9.6,12,.87],[-7.74,11.7,.46],[7.9,9.3,.88],[8.7,10,.53],[8.,14.,.55],[3.7,13,.44]]:
		var rock=SphereShape3D.new()
		rock.radius=b[2]*.88
		solid(rock,Vector3(b[0],height_at(b[0],b[1])-.34*b[2],b[1]))
	for tr in nature.trees:
		var trunk=CylinderShape3D.new()
		trunk.height=tr[3]*.72
		trunk.radius=tr[3]*.052
		solid(trunk,Vector3(tr[0],tr[1]+tr[3]*.25,tr[2]))

func _process(dt):
	elapsed+=dt
	if breeze_audio:
		cam.attributes.dof_blur_amount=lerpf(.012,.052,smoothstep(.35,.94,-walker.pitch))
	breeze=.92+.38*sin(elapsed*1.37)+.26*sin(elapsed*.74)
	for mat in wind_materials:
		mat.set_shader_parameter("focus",walker.position+Vector3.UP)
		mat.set_shader_parameter("gust",breeze)
	$Stream.mesh.surface_get_material(0).set_shader_parameter("walker",walker.position)
	$Lake.mesh.material.set_shader_parameter("wake",walker.position)
	if mirror:
		mirror.position=cam.position*Vector3(1,-1,1)
		mirror.fov=cam.fov
		mirror.look_at((cam.position-cam.basis.z*100.)*Vector3(1,-1,1),cam.basis.y*Vector3(-1,1,-1))

func soundscape():
	breeze_audio = ambience(preload("res://art/Breeze.wav"))
	water_audio = ambience(preload("res://art/Brook.wav"))


func ambience(stream: AudioStreamWAV) -> AudioStreamPlayer:
	var layer := AudioStreamPlayer.new()
	# 按音频采样帧设置循环，立体声及压缩导入时不能用文件字节数。
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	layer.stream = stream
	layer.volume_db = -70.0
	add_child(layer)
	layer.play()
	return layer


func fade_layer(layer: AudioStreamPlayer, target_db: float, dt: float):
	var gain := lerpf(db_to_linear(layer.volume_db), db_to_linear(target_db), 1.0 - exp(-3.2 * dt))
	layer.volume_db = linear_to_db(gain)


func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_TAB:
			show_feet=not show_feet
			auto_marker=false
		if event.keycode==KEY_ESCAPE: back_to_menu()

func _physics_process(_dt):
	if auto_marker and Vector2(walker.velocity.x,walker.velocity.z).length()>.2: show_feet=true
	marker.visible=show_feet and walker.arm>1. and not walker.swimming
	if marker.visible:
		var p=walker.position
		var query=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.54,p-Vector3.UP*5.,1)
		var hit=get_world_3d().direct_space_state.intersect_ray(query)
		marker.visible=not hit.is_empty()
		if hit:
			marker.position=hit.position+hit.normal*.064
			marker.basis=Basis(Quaternion(Vector3.UP,hit.normal))*Basis(Vector3.UP,walker.get_node("Visual").rotation.y)

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST: shutdown()

func shutdown():
	if closing:return
	closing=true
	for child in get_children():
		if child is AudioStreamPlayer or child is AudioStreamPlayer3D:
			child.stop()
	await get_tree().create_timer(.21).timeout
	get_tree().quit()

func back_to_menu():
	get_tree().change_scene_to_file("res://Flight.tscn")

func _exit_tree():
	if pond:
		$Lake.mesh.material.set_shader_parameter("reflection",null)
