extends Node3D
## Distances are in metres along a closed lane. Each bird reaches each bend in turn.
const CENTER=Vector3(-8.04,-1.70,.06)
const FORWARD=Vector3(.4,0.,-.91651514)
const ACROSS=Vector3(.91651514,0.,.4)
const HALF:=1.91
const RADIUS:=.44
const LEN:=4.*HALF+TAU*RADIUS
const SCALE:=.42/182.
const DELAY:=[1.16,.83,.49,0.]
var birds:=[]
var previous:=[1.,1.,1.,1.]
var distance:=0.
var lead_frame:=0
var mode:="swim"

func build(world,atlas:Image,layout:Dictionary):
	# Padded sprite cells are packed independently before the common waterline is applied.
	var edges:=PackedInt32Array(layout.cuts)
	var pivots:=PackedInt32Array(layout.pivots)
	var height:=int(layout.cell_h)
	assert(edges.size()==5 and pivots.size()==4)
	assert(atlas.get_size()==Vector2i(8*edges[4],8*height))
	for i in 4:
		var w:int=edges[i+1]-edges[i]
		var sheet:=Image.create_empty(w*8,height*8,false,atlas.get_format())
		for k in int(layout.frames):
			var source:=Vector2i(k%8*edges[4]+edges[i],k/8*height)
			sheet.blit_rect(atlas,Rect2i(source,Vector2i(w,height)),Vector2i(k%8*w,k/8*height))
		var bird=Node3D.new()
		add_child(bird)
		var art:MeshInstance3D=world.traveller.standing_sprite(bird,sheet,.42)
		art.mesh.size=Vector2(w,height)*SCALE
		art.position.y=(float(layout.foot)-height*.5)*SCALE
		art.material_override.set_shader_parameter("cell_size",Vector2(w,height))
		bird.get_node("ContactShadow").visible=false
		var ring=MeshInstance3D.new()
		ring.mesh=PlaneMesh.new()
		ring.mesh.size=Vector2(.77,.35) if i==3 else Vector2(.4,.205)
		var m=ShaderMaterial.new()
		m.shader=Shader.new()
		m.shader.code="""shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float phase;
void fragment(){
float t=fract(phase);
float r=length((UV-.5)*2.);
ALBEDO=vec3(.70,.77,.64);
ALPHA=(1.-smoothstep(.015,.089,abs(r-.46-.51*t)))*.32*sin(t*3.14159);
}"""
		ring.material_override=m
		ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bird.add_child(ring)
		birds.append([bird,art,ring,Vector3((w*.5-pivots[i])*SCALE,art.position.y,0)])

func point(d:float)->Vector3:
	var s:=fposmod(d+HALF,LEN)
	var along:=HALF
	var across:=0.
	if s<2.*HALF:
		along=s-HALF
	elif s<2.*HALF+PI*RADIUS:
		var theta:=(s-2.*HALF)/RADIUS
		along+=RADIUS*sin(theta)
		across=RADIUS*(1.-cos(theta))
	elif s<4.*HALF+PI*RADIUS:
		along=3.*HALF+PI*RADIUS-s
		across=RADIUS*2.
	else:
		var theta:=(s-4.*HALF-PI*RADIUS)/RADIUS
		along=-HALF-RADIUS*sin(theta)
		across=RADIUS*(1.+cos(theta))
	return CENTER+FORWARD*along+ACROSS*across

func swim(seconds:float,cam:Camera3D):
	# Slow down for one feeding gesture per lap, then regain cruising speed.
	var phase:=fposmod(seconds-14.,LEN/.35)
	var feed:=smoothstep(.6,2.35,phase)-smoothstep(2.5,4.25,phase)
	distance=-.45+phase*.35-.079*feed
	lead_frame=mini(61,int((phase+.83)*12.))
	mode="feed" if lead_frame>=25 and lead_frame<=46 else "swim"
	var yaw:=cam.global_rotation.y
	var basis_face:=Basis(Vector3.UP,yaw)
	for i in 4:
		var bird:Node3D=birds[i][0]
		var art:MeshInstance3D=birds[i][1]
		var ring:MeshInstance3D=birds[i][2]
		var s:float=distance-DELAY[i]+(.0 if i==3 else .022*sin(seconds*2.4+i))
		bird.position=point(s)+ACROSS*([-.034,.078,-.068,0.][i]+.018*sin(seconds*1.17+i))
		var velocity:Vector3=(point(s+.005)-point(s-.005)).normalized()
		# Perspective at the bird's feet, independent of camera panning.
		var ray:Vector3=cam.global_position-bird.global_position
		var right:Vector3=Vector3(ray.z,0.,-ray.x).normalized() if cam.projection==Camera3D.PROJECTION_PERSPECTIVE else basis_face.x
		var projection:=right.dot(velocity)
		if absf(projection)>.02:previous[i]=signf(projection)
		var axes:Basis=basis_face
		axes.x*=float(previous[i])
		art.basis=axes
		art.position=axes*birds[i][3]
		var k:=lead_frame if i==3 else int(seconds*12.+i*11.)%62
		art.material_override.set_shader_parameter("cell",Vector2(k%8,k/8))
		var t:=fposmod(seconds*1.18+i*.32,1.)
		ring.position=Vector3.UP*.015-velocity*(.04+.071*t)
		ring.rotation.y=atan2(-velocity.z,velocity.x)
		ring.material_override.set_shader_parameter("phase",t)
	set_meta("frame",lead_frame)
