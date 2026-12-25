extends "res://Horizon.gd"

const BASE := Vector3(43, 1.72, -46.5)
const SPAWN_OFFSET := Vector3(0, 0.25, 9.3)
const WALK_DISTANCE := 9.8
var docks:Node3D
var pieces=[]
var wheel
var site
var surface=ShaderMaterial.new()
var traveller
var herbalist
var villagers

func _ready():
	seed(97256)
	$Sail4.position+=Vector3(-29,0,-14)
	super()
	auto_marker=true
	show_feet=false
	docks=Node3D.new()
	docks.name="云汀渡"
	add_child(docks)
	docks.position=BASE
	site=JSON.parse_string(FileAccess.get_file_as_string("res://landing/site.json"))
	surface.shader=preload("res://landing/finish.gdshader")
	surface.set_shader_parameter("pigment",preload("res://art/brush.png"))
	for p in site.parts:part(p)
	for c in site.solid:
		var shape=BoxShape3D.new()
		shape.size=v(c[1])
		var col=solid(shape,BASE+v(c[0]))
		col.rotation=Vector3(c[3],c[2],0)
	for key in site.spots:
		var m=Marker3D.new()
		m.name=key
		docks.add_child(m)
		m.position=v(site.spots[key])
	if DisplayServer.get_name()!="headless":
		for line in site.sign:lettering(line)
		vapour("听雨茶楼",Vector3(7.38,1.276,-14.179),.264,.484,.22,1.14)
		vapour("Trades",Vector3(-5.18,1.21,15.83),1.06,1.48,.26,2.18)
		for pt in [Vector3(14.17,1.04,-8.34),Vector3(-5.32,1.04,9.41)]:
			vapour("Market",pt,.34,.54,.31,1.46)
	for t in site.tree:
		$Leaves.get_child(0).forest.append([BASE.x+t[0],BASE.y+t[1],BASE.z+t[2],t[3],t[4]])
	for i in site.light.size():
		var lamp=site.light[i]
		var light=OmniLight3D.new()
		docks.add_child(light)
		light.position=v(lamp)
		light.light_color=Color("ffb970") if i<4 or i%2 else Color("ffdbac")
		light.omni_range=4.9 if i>=4 else 3.85
		light.shadow_enabled=i==5
		light.shadow_bias=.025
		light.shadow_normal_bias=.42
		light.light_energy=(1.13 if i%2 else 1.72) if i>=4 else .69
	apply_dawn()
	foliage("leaf",4)
	foliage("grass",5)
	$Dawn.directional_shadow_max_distance=88
	cam.fov=49
	cam.attributes.dof_blur_near_enabled=false
	cam.attributes.dof_blur_far_distance=34.
	cam.attributes.dof_blur_far_transition=64.
	spawn()
	if FileAccess.file_exists("res://landing/walk/manifest.json"):
		traveller=preload("res://landing/EightWalk.gd").new()
		traveller.name="EightWalk"
		walker.add_child(traveller)
		if traveller.loaded:
			auto_marker=false
			show_feet=false
			var framing=preload("res://landing/VillageWalkCamera.gd").new()
			framing.name="VillageWalkCamera"
			walker.add_child(framing)
			if ResourceLoader.exists("res://landing/herbal/full.png"):
				herbalist=preload("res://landing/Herbalist.gd").new()
				herbalist.name="Herbalist"
				add_child(herbalist)
			if FileAccess.file_exists("res://landing/life/manifest.json"):
				villagers=preload("res://landing/VillageLife.gd").new()
				villagers.name="VillageLife"
				add_child(villagers)
			if FileAccess.file_exists("res://landing/harbor/manifest.json"):
				var harbor=preload("res://landing/Harbor.gd").new()
				harbor.name="Harbor"
				add_child(harbor)
	DisplayServer.window_set_title("云岫长歌  ·  云汀渡    WASD 行走    拖动转向    滚轮远近    E 交谈    V 步行视角    R 回桥头    Esc 菜单")
var grove: AudioStreamPlayer

func soundscape():
	super()
	grove = ambience(preload("res://landing/Grove.wav"))


func village_ambience(dt: float):
	var p: Vector3 = walker.position - BASE
	var indoors := 0.0
	# 房间与镜头使用同一组门口和进深数据。
	for shop in preload("res://landing/VillageWalkCamera.gd").SHOPS:
		var door: Vector4 = shop[0]
		var offset := (p - Vector3(door.x, 0, door.y)).rotated(Vector3.UP, -door.z)
		if absf(offset.x) < shop[2] and -offset.z < shop[1]:
			indoors = maxf(indoors, smoothstep(-0.5, 2.3, -offset.z))
	var shelter := indoors * 12.0 + (4.0 if walker.in_dialogue else 0.0)
	var near_canal := 1.0 - smoothstep(1.8, 12.0, absf(p.z))
	var waterfront := smoothstep(11.0, 25.0, -p.x)
	fade_layer(water_audio, -29.0 + 19.0 * maxf(near_canal, waterfront) - shelter, dt)
	fade_layer(grove, -11.0 - shelter, dt)
	fade_layer(breeze_audio, -17.0 + breeze - shelter, dt)


func spawn():
	walker.position = BASE + SPAWN_OFFSET
	walker.velocity=Vector3.ZERO
	walker.yaw=0.
	walker.pitch=-.54
	walker.distance = WALK_DISTANCE
	walker.arm=walker.distance
	if traveller and traveller.loaded:
		traveller.reset_pose()
func _input(event):
	if villagers and villagers.handle(event):
		get_viewport().set_input_as_handled()
		return
	if herbalist and herbalist.handle(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_V:
		walker.distance = 0.0 if walker.distance > 0.0 else WALK_DISTANCE
		walker.pitch=-.06 if not walker.distance else -.54
		get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and event.keycode==KEY_R:
		spawn()
		get_viewport().set_input_as_handled()
func v(a):
	return Vector3(a[0],a[1],a[2])
func points(f,n):
	var floats=f.get_buffer(n*12).to_float32_array()
	var pts=PackedVector3Array()
	pts.resize(n)
	for i in n:pts[i]=Vector3(floats[3*i],floats[3*i+1],floats[3*i+2])
	return pts
func part(p):
	var f=FileAccess.open("res://landing/"+p[1],FileAccess.READ)
	var count=int(p[2])
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=points(f,count)
	a[Mesh.ARRAY_NORMAL]=points(f,count)
	var bytes=f.get_buffer(count*4)
	var colors=PackedColorArray()
	colors.resize(count)
	for i in count:
		var k=i*4
		colors[i]=Color8(bytes[k],bytes[k+1],bytes[k+2],bytes[k+3])
	a[Mesh.ARRAY_COLOR]=colors
	var m=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	var inst=MeshInstance3D.new()
	inst.name=p[0]
	inst.mesh=m
	inst.material_override=surface
	docks.add_child(inst)
	pieces.append(inst)
	if inst.name=="Wheel":
		wheel=inst
		wheel.position=v(site.pivot)
func _process(dt):
	super(dt)
	if wheel:wheel.rotation.z=-elapsed*.34
	if grove and not closing: village_ambience(dt)

func apply_dawn():
	for id in ["CloudPalace","Heavenfall","Waterside"]:
		var part=MeshInstance3D.new()
		part.mesh=load("res://meshes/"+id+".res")
		if id=="Heavenfall":
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var water=ShaderMaterial.new()
			water.shader=preload("res://art/torrent.gdshader")
			water.set_shader_parameter("brush",load("res://art/brush.png"))
			part.material_override=water
		add_child(part)
	$Dawn.rotation_degrees=Vector3(-36.,-64.,0.)
	$Dawn.light_energy=2.79
	$Dawn.light_color=Color(1.,.886,.728)
	var env=$World.environment
	env.ambient_light_energy=.705
	env.ambient_light_color=Color(.805,.839,.94)
	env.tonemap_exposure=.875
	env.adjustment_saturation=.892
	env.adjustment_contrast=1.017
	env.glow_intensity=.55
	env.glow_hdr_threshold=.95
	env.fog_enabled=true
	env.fog_density=.00167
	env.fog_light_color=Color(.774,.716,.63)
	env.fog_light_energy=.64
	env.fog_sky_affect=.14
	if pond:pond.size=Vector2i(1280,720)
	# Limit the dawn palette to this scene. Keep the exploration scene intact.
	var ink=preload("res://art/dawn_paint.gdshader")
	var swaps={}
	for part in get_children():
		if not part is MeshInstance3D or not part.mesh:continue
		for i in part.mesh.get_surface_count():
			var source=part.get_active_material(i)
			if not source is ShaderMaterial or source.shader!=preload("res://art/paint.gdshader"):continue
			if not swaps.has(source):
				var m=ShaderMaterial.new()
				m.shader=ink
				for param in ["brush","stamp","style"]:
					var value=source.get_shader_parameter(param)
					if value!=null:m.set_shader_parameter(param,value)
				m.set_shader_parameter("camera_clearance",true)
				m.set_shader_parameter("built_quay",true)
				swaps[source]=m
				if m.get_shader_parameter("style") in [0,1,8]:
					m.set_shader_parameter("airborne",true)
				if source in wind_materials:wind_materials.append(m)
			part.set_surface_override_material(i,swaps[source])

func foliage(group,style):
	var stream=FileAccess.open_compressed("res://landing/"+group+".dat",FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
	var count=stream.get_length()/48
	var vert=get_vectors(stream,count,12,TYPE_PACKED_VECTOR3_ARRAY)
	var norms=get_vectors(stream,count,12,TYPE_PACKED_VECTOR3_ARRAY)
	var uv=get_vectors(stream,count,8,TYPE_PACKED_VECTOR2_ARRAY)
	var colors=get_vectors(stream,count,16,TYPE_PACKED_COLOR_ARRAY)
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=vert
	a[Mesh.ARRAY_NORMAL]=norms
	a[Mesh.ARRAY_TEX_UV]=uv
	a[Mesh.ARRAY_COLOR]=colors
	var inst=MeshInstance3D.new()
	inst.mesh=ArrayMesh.new()
	inst.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://landing/leaves.gdshader") if style==4 else preload("res://art/dawn_paint.gdshader")
	mat.set_shader_parameter("style",style)
	mat.set_shader_parameter("brush",preload("res://art/brush.png"))
	mat.set_shader_parameter("stamp",load("res://art/"+group+".png"))
	inst.material_override=mat
	wind_materials.append(mat)
	pieces[12].add_child(inst)

func lettering(line):
	var image=(load("res://landing/ink/"+line[0]+".png") as Texture2D).get_image()
	if not image or image.is_empty():return
	image.fix_alpha_edges()
	image.generate_mipmaps()
	var word=Sprite3D.new()
	word.texture=ImageTexture.create_from_image(image)
	word.shaded=false
	word.modulate=Color(.94,.926,.914)
	word.pixel_size=.949*line[2]/float(image.get_height())
	word.position=v(line[1])+Vector3(0,0,.004).rotated(Vector3.UP,line[3])
	word.rotation.y=line[3]
	word.alpha_cut=SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	word.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	word.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	word.double_sided=false
	var owner_name={"酒":"酒肆","果":"云果行","药":"百草堂","茶":"听雨茶楼","上联":"听雨茶楼","下联":"听雨茶楼"}.get(line[0],line[0])
	var building=docks.get_node(NodePath(owner_name))
	building.add_child(word)
func vapour(node,source,w,h,amount,width):
	var ribbon=MeshInstance3D.new()
	ribbon.mesh=QuadMesh.new()
	ribbon.mesh.size=Vector2(w,h)
	ribbon.mesh.center_offset=Vector3(0.,h*.5,0.)
	ribbon.position=source
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://landing/vapour.gdshader")
	mat.set_shader_parameter("wash",preload("res://art/brush.png"))
	mat.set_shader_parameter("seed",source.x*.18)
	mat.set_shader_parameter("spread",width)
	mat.set_shader_parameter("opacity",amount)
	ribbon.material_override=mat
	ribbon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ribbon.extra_cull_margin=h
	docks.get_node(NodePath(node)).add_child(ribbon)

func get_vectors(stream,count,stride,kind):
	var memory=PackedByteArray()
	memory.resize(8)
	memory.encode_u32(0,kind)
	memory.encode_u32(4,count)
	memory.append_array(stream.get_buffer(count*stride))
	return bytes_to_var(memory)

# Cut only the landing's instance of the hillside. Horizon and flight stay intact.
func in_town(x:float,z:float)->bool:
	return (absf(x)<2.35 and z>=-22.45 and z< -20.0) or (x>=-31.5 and x<=17. and z>=-20.3 and z<=18.45) or (absf(x)<6.42 and z>=18.4 and z<24.35)

func add_collision():
	for zi in range(211,309):
		for xi in range(279,377):
			var x=xi*.5-171.
			var z=zi*.5-129.5
			if in_town(x,z):
				var index=zi*512+xi
				terrain[index]=minf(terrain[index],BASE.y-.18)
	nature.trees=nature.trees.filter(func(t):return not in_town(t[0]-BASE.x,t[2]-BASE.z))
	super()
	# Retire the old river crossing and the rocks buried in the new quays.
	# Each body belongs to this walking scene. Do not edit the shared meshes.
	for inst in [$Bridges,$Ridge,$Wayside]:
		for body in inst.get_children():
			if not body is StaticBody3D: continue
			for col in body.get_children():
				if not col is CollisionShape3D or not col.shape is ConcavePolygonShape3D:continue
				var tris:PackedVector3Array=col.shape.get_faces()
				var keep:=PackedVector3Array()
				for i in range(0,tris.size(),3):
					var center:Vector3=(tris[i]+tris[i+1]+tris[i+2])/3.-BASE
					if inst==$Bridges and center.x>12.:continue
					if in_town(center.x,center.z) and center.y<16.48:continue
					keep.append(tris[i])
					keep.append(tris[i+1])
					keep.append(tris[i+2])
				if keep.size()==tris.size():continue
				var shape:=ConcavePolygonShape3D.new()
				shape.set_faces(keep)
				col.shape=shape

func quay_floor(pt:Vector3,ground:float)->float:
	var q=pt-BASE
	if in_town(q.x,q.z):
		if absf(q.x)<2.7 and absf(q.z)<5.67:return BASE.y+1.45*(1.-pow(q.z/5.67,2.))
		if absf(q.x+21.)<1.8 and absf(q.z)<5.15:return BASE.y+.64*(1.-pow(q.z/5.15,2.))
		if absf(q.x)<1.94 and q.z< -10.:return BASE.y+5.93*minf(1.,(-10.-q.z)/12.6)
		if absf(q.z)>4.2:return BASE.y
	return ground
