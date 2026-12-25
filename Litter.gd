extends MultiMeshInstance3D

const LIMIT=460
var forest=[]
var world:Node3D
var flakes=[]
var cursor=0
var generation=0.
var settled=0
var quayside=false

func setup(scene:Node3D):
	world=scene
	quayside=world.has_method("quay_floor")
	var blade=SurfaceTool.new()
	blade.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shape=[Vector3(-.095,0,0),Vector3(-.021,.012,-.046),Vector3(.022,.004,-.062),Vector3(.083,.018,0),Vector3(.028,0,.052),Vector3(-.024,.011,.032)]
	for j in shape.size():
		for pt in [Vector3(0,.019,0),shape[j],shape[(j+1)%shape.size()]]:
			blade.set_normal(Vector3.UP)
			blade.add_vertex(pt)
	var material=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.backlight_enabled=true
	material.backlight=Color(.38,.26,.14)
	blade.set_material(material)
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_colors=true
	multimesh.mesh=blade.commit()
	multimesh.instance_count=LIMIT
	multimesh.visible_instance_count=0
	for tr in world.nature.trees:
		if tr[4]>=0:forest.append(tr)

func drop(tr):
	var start=Vector3(tr[0],tr[1],tr[2])
	var angle=randf()*TAU
	start+=Vector3(cos(angle)*.29,randf_range(.49,.81),sin(angle)*.29)*tr[3]
	var colors=[Color("bac45b"),Color("ff6523"),Color("ffbe34"),Color("ffb4bf")]
	if quayside:colors=[Color("a1904e"),Color("b86430"),Color("d29a43"),Color("dba585")]
	var flake=[start,randf_range(.85,1.45),randf()*TAU,0.,randf_range(.72,1.23)]
	if cursor>=flakes.size():
		flakes.append(flake)
		multimesh.visible_instance_count=flakes.size()
	else: flakes[cursor]=flake
	multimesh.set_instance_color(cursor,colors[int(tr[4])])
	cursor=(cursor+1)%LIMIT

func _physics_process(dt):
	generation+=dt
	if generation>.21:
		generation=0.
		for tr in forest:
			var dist=Vector2(tr[0]-world.walker.position.x,tr[2]-world.walker.position.z).length()
			if dist<43. and randf()<(.29 if tr[4]>0 else .085)*world.breeze: drop(tr)
	for i in flakes.size():
		var fl=flakes[i]
		if fl[3]<0.:continue
		if fl[3]>0.:
			fl[3]+=dt
			if fl[3]<9.:continue
			multimesh.set_instance_transform(i,Transform3D(Basis(),Vector3(0,-80,0)))
			fl[3]=-1.
			continue
		var pos:Vector3=fl[0]
		fl[2]+=dt*2.9
		var t:float=fl[2]
		pos+=Vector3(.51*world.breeze+.53*sin(t),-fl[1]+.24*sin(t*1.73),.48*cos(.79*t))*dt
		var rot=Basis.from_euler(Vector3(.75*sin(t),1.41*t,.81*cos(t*1.3)))
		var ground=maxf(0.,world.height_at(pos.x,pos.z))
		if absf(pos.x+21.)<5. and absf(pos.z-17.)<1.8:ground=maxf(ground,21.05)
		if absf(pos.x+21.)<6. and pos.z>7. and pos.z<70.:
			var river_x=-21.+1.95*sin((pos.z-17.)*.215)*smoothstep(19.,26.,pos.z)-1.7*smoothstep(0.,7.,11.-pos.z)
			if absf(pos.x-river_x)<2.18+.43*cos((pos.z-17.)*.36):
				var surface=20.53+.103*(pos.z-17.)
				if ground<surface and pos.y<surface+.04:
					pos.y=surface+.034
					pos.z-=dt*1.22
					rot=Basis(Vector3.UP,t*.32)
		if quayside:ground=world.quay_floor(pos,ground)
		if pos.y<=ground+.043:
			pos.y=ground+.043
			fl[3]=.01
			settled+=1
			rot=Basis(Vector3.UP,t)
		fl[0]=pos
		multimesh.set_instance_transform(i,Transform3D(rot.scaled(Vector3.ONE*fl[4]),pos))
