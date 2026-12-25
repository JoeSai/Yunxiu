extends Node
## Third-person follow for the landing. Runs after Walker and before EightWalk.
## No input bindings, actor transforms, view angles or zoom settings are replaced.
const SHOPS := [
	# Door centre X/Z, outward yaw, clear half-width, then depth and half frontage.
	[Vector4(9.8,-11.,0.,2.9), 8.22, 5.4], # 听雨茶楼
	[Vector4(-9.3,-11.,0.,2.4), 7.22, 4.2], # 百草堂
	[Vector4(-27.,10.4,PI,2.3), 6.62, 4.1], # 酒肆
	[Vector4(-6.5,13.,PI/2.,2.4), 6.82, 4.25], # 望江客栈
]
var walker
var village
var reach := -1.
var last := Vector3.ZERO

func _ready() -> void:
	process_physics_priority=15
	walker=get_parent()
	village=walker.get_parent()

func _physics_process(dt: float) -> void:
	if not walker.is_physics_processing() or walker.distance<=.001 or walker.swimming:
		reach=-1.
		return
	var cam:Camera3D=village.cam
	var sole:Vector3=walker.global_position
	var p:Vector3=sole-village.BASE
	var back:=Vector3.BACK.rotated(Vector3.UP,walker.yaw)
	var zoom:float=walker.distance
	var tilt:float=-walker.pitch
	var porch:=0.
	var sideways:=0.
	var rear_limit:=INF
	for shop in SHOPS:
		var door:Vector4=shop[0]
		var offset:=(p-Vector3(door.x,0.,door.y)).rotated(Vector3.UP,-door.z)
		var room_depth:float=shop[1]
		var half_width:float=shop[2]
		if offset.z < -room_depth-.28 or offset.z>11. or absf(offset.x)>half_width+.36:continue
		var local_back:=back.rotated(Vector3.UP,-door.z)
		# Descend only on the approach to the opening. Walking along the
		# river should keep the full street view even beside a large shop.
		var inside:=(1.-smoothstep(-.7,.3,offset.z))*(1.-smoothstep(half_width-.2,half_width+.36,absf(offset.x)))
		var entry:=(1.-smoothstep(.06,3.55,offset.z))*(1.-smoothstep(door.w-.23,door.w+1.07,absf(offset.x)))
		# When looking out, the camera crosses the door before the player.
		var reverse:=smoothstep(.08,.84,-local_back.z)
		var setback:=minf(8.,zoom*.70)*maxf(0.,-local_back.z)
		var intercept:=offset.x+local_back.x*maxf(0.,offset.z)/maxf(.15,-local_back.z)
		var exit_view:=reverse*(1.-smoothstep(setback-.45,setback+3.,offset.z))
		exit_view*=1.-smoothstep(door.w-.25,door.w+1.08,absf(intercept))
		porch=maxf(porch,maxf(inside,maxf(entry,exit_view)))
		if inside<=0.:continue
		# Leave room for the rear shelves, but allow a much wider orbit
		# across the hall than when looking through the door.
		if local_back.z<-.05:
			var depth_to_shelf:=room_depth-.77
			rear_limit=minf(rear_limit,maxf(.32,offset.z+depth_to_shelf)/(-local_back.z))
		var span:=lerpf(half_width-.42,door.w-.35,smoothstep(.1,.94,local_back.z))
		var gap:=maxf(.78,span-offset.x*signf(local_back.x))
		sideways=maxf(sideways,inside*absf(local_back.x)/gap)
	porch*=1.-smoothstep(1.74,2.65,p.y)
	var bank:=smoothstep(2.16,5.82,absf(p.z))*(1.-smoothstep(7.46,9.18,absf(p.z)))
	bank*=1.-smoothstep(4.08,7.29,absf(p.x))
	bank*=smoothstep(.03,.88,-back.z*signf(p.z))
	# Keep the skyline above the bridge, along the stairs and looking out
	# across the western water. Ease back to the street view by the shops.
	var avenue:=(1.-smoothstep(2.7,5.8,absf(p.x)))*(1.-smoothstep(14.,20.,p.z))
	avenue*=lerpf(1.,smoothstep(-.24,.86,back.z),smoothstep(1.5,8.,absf(p.z)))
	avenue*=smoothstep(-32.,-23.,p.z)
	var water:=smoothstep(7.,14.,-p.x)*smoothstep(.17,.87,back.x)
	# A low street view also keeps the upright sprite at its natural height.
	# Raise it only slightly to clear the arch as the walker leaves the bridge.
	var vista:=maxf(avenue,water)*(1.-porch)
	var follow:=1.-smoothstep(.05,.8,absf(tilt-.54))
	var plaza:=smoothstep(5.2,9.,p.z)*(1.-smoothstep(14.1,18.,p.z))*vista
	cam.fov=lerpf(54.,49.,porch)
	var lower:=lerpf(.197,.255,vista)+.055*plaza
	var pitch:=clampf(tilt+lerpf(.17*bank,lerpf(-lower,-.183,bank),follow),-.5,1.30)
	var length:=zoom*lerpf(1.+.035*bank,lerpf(.98,.957,vista),follow)
	var radius:=lerpf(length*cos(pitch),zoom*.70*cos((tilt-.54)*.7),porch)
	var lift:=1.34+length*sin(pitch)
	var room_lift:=clampf(1.26+zoom*(.135+(tilt-.54)*.28),.59,3.42-p.y)
	lift=lerpf(lift,room_lift,porch)
	var requested:=radius
	radius/=pow(1.+pow(radius*sideways,6.),1./6.)
	# A low pivot can see under a beam. Keep the eye high when the rear
	# wall shortens the boom so both boots and crown fit in a 49 degree view.
	var origin:=sole+Vector3.UP*1.19
	var desired:=sole+back*radius+Vector3.UP*lift
	var limit:=minf(rear_limit,clearance(origin,desired,radius))
	if reach<0. or last.distance_squared_to(sole)>1.:
		reach=limit
	reach=minf(limit,lerpf(reach,limit,1.-exp(-10.*dt)))
	last=sole
	var ease:=smoothstep(0.,1.,reach/maxf(requested,.01))
	var close:=1.-smoothstep(1.55,3.75,reach)
	var rise:=lerpf(1.19,lift,ease)
	rise=lerpf(rise,2.17,close*smoothstep(.1,2.5,zoom))
	var eye:=sole+back*reach+Vector3.UP*rise
	var clear:=clearance(origin,eye,reach)
	if clear<reach:
		eye=origin.lerp(eye,clear/maxf(.001,reach))
	var dy:=eye.y-sole.y
	var dx:=maxf(.001,Vector2(eye.x-sole.x,eye.z-sole.z).length())
	var top:=atan2(dy-1.76,dx)
	var bottom:=atan2(dy,dx)
	var framing:=lerpf(lerpf(.115,.163+.014*vista+.032*plaza,follow),.062,porch)
	var bias:=minf(framing,maxf(0.,deg_to_rad(cam.fov*.5)-.5*(bottom-top)-.052))
	cam.global_position=eye
	cam.global_rotation=Vector3(-.5*(bottom+top)+bias,walker.yaw,0.)

func clearance(start:Vector3, end:Vector3, radius:float) -> float:
	var space:=walker.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	var query:=PhysicsRayQueryParameters3D.create(start,end,1)
	var hit:=space.intersect_ray(query)
	if hit.is_empty():return radius
	return maxf(.01,radius*(start.distance_to(hit.position)-.2)/maxf(.001,start.distance_to(end)))
