extends "res://Horizon.gd"
var rush: AudioStreamPlayer
var flap: AudioStreamPlayer
var last_frame := -1
var airborne=false
var dawn_materials=[]

func set_airborne(active):
	airborne=active
	for shader in dawn_materials:shader.set_shader_parameter("airborne",active)

func _ready():
	seed(97256)
	super()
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
	$Dawn.rotation_degrees=Vector3(-20.,-161.,0.)
	$Dawn.light_energy=2.77
	$Dawn.directional_shadow_max_distance=125.
	$Dawn.light_color=Color(1.,.865,.681)
	var env=$World.environment
	env.ambient_light_energy=.58
	env.ambient_light_color=Color(.784,.852,.957)
	env.tonemap_exposure=.84
	env.adjustment_saturation=.908
	env.adjustment_contrast=1.048
	env.glow_intensity=.345
	if pond:pond.size=Vector2i(1440,810)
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
				m.set_shader_parameter("camera_clearance",false)
				swaps[source]=m
				if m.get_shader_parameter("style") in [0,1,8]:
					dawn_materials.append(m)
					m.set_shader_parameter("airborne",airborne)
				if source in wind_materials:wind_materials.append(m)
			part.set_surface_override_material(i,swaps[source])
	set_airborne(true)
	walker.process_mode=Node.PROCESS_MODE_DISABLED
	walker.collision_layer=0
	auto_marker=false
	cam.attributes.dof_blur_near_enabled=false
	cam.attributes.dof_blur_far_enabled=false
	DisplayServer.window_set_title("云岫长歌")
	add_child(pilot)
	add_child(menu)
	menu.open(false)

var pilot=preload("res://flight/Pilot.gd").new()
var menu=preload("res://Menu.gd").new()

func back_to_menu():
	if menu.panel.visible:
		if menu.started: menu.fly()
	else:
		menu.open(true)

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel"):
		back_to_menu()
	elif pilot.active:
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_R: pilot.reset()
				KEY_H:
					menu.help_enabled=not menu.help_enabled
					menu.hint.visible=menu.help_enabled
		if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			pilot.yaw-=event.screen_relative.x*.004
			pilot.pitch=clampf(pilot.pitch+event.screen_relative.y*.003,-.15,.7)
		if event is InputEventMouseButton and event.pressed:
			if event.button_index==MOUSE_BUTTON_WHEEL_UP: pilot.distance=maxf(6.,pilot.distance-.8)
			if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: pilot.distance=minf(17.,pilot.distance+.8)


func soundscape():
	super()
	rush = ambience(preload("res://art/Rush.wav"))
	flap = AudioStreamPlayer.new()
	flap.stream = preload("res://flight/Feathers.wav")
	add_child(flap)


func _process(dt):
	super(dt)
	if closing or not rush or pilot.wing_frames.is_empty():
		return
	var speed := absf(pilot.speed) if pilot.active else 0.0
	var fast := smoothstep(0.0, pilot.BOOST_SPEED, speed)
	var near_water := 1.0 - smoothstep(1.5, 7.5, pilot.position.y)
	var turn: float = absf(pilot.bank) / pilot.MAX_BANK
	var high := smoothstep(15.0, 62.0, pilot.position.y)
	fade_layer(breeze_audio, -10.0 - 5.0 * fast - 4.0 * high + breeze, dt)
	var rush_gain := 0.008 + 0.39 * fast + 0.08 * turn + 0.045 * high
	fade_layer(rush, linear_to_db(rush_gain), dt)
	rush.pitch_scale = 0.90 + 0.24 * fast + 0.035 * turn
	fade_layer(water_audio, linear_to_db(0.001 + near_water * (0.25 + 0.22 * fast)), dt)
	# 原动画两次下拍，后半段展翼滑翔。提前约 0.2 秒起音，跨帧时只触发一次。
	var frame: int = int(pilot.time * pilot.FRAME_RATE) % pilot.wing_frames.size()
	if frame < last_frame:
		last_frame = -1
	for start in [1, 37]:
		if last_frame < start and frame >= start:
			flap.pitch_scale = 0.97 if start == 1 else 1.04
			flap.volume_db = -8.5 + fast * 1.5 if pilot.active else -15.0
			flap.play()
	last_frame = frame
