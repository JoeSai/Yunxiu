extends CanvasLayer

var panel=Control.new()
var hint=Label.new()
var first=Button.new()
var started=false
var help_enabled=true
var song=SystemFont.new()

func _ready():
	song.font_names=PackedStringArray(["Songti SC","STSong","Noto Serif CJK SC","SimSun","PingFang SC"])
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade=TextureRect.new()
	var wash=GradientTexture2D.new()
	wash.gradient=Gradient.new()
	wash.gradient.colors=PackedColorArray([Color("071e21f0"),Color("10292daa"),Color("0d222300")])
	wash.gradient.offsets=PackedFloat32Array([0.,.3,.71])
	shade.texture=wash
	panel.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column=VBoxContainer.new()
	panel.add_child(column)
	column.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	column.offset_left=143
	column.offset_right=490
	column.offset_top=-211
	column.offset_bottom=211
	column.add_theme_constant_override("separation",16)
	var title=Label.new()
	title.text="云岫长歌"
	title.add_theme_font_override("font",song)
	title.add_theme_font_size_override("font_size",86)
	title.modulate=Color("fff1d4")
	column.add_child(title)
	var line=ColorRect.new()
	line.color=Color("e4c586aa")
	line.custom_minimum_size=Vector2(340,2)
	column.add_child(line)
	column.add_spacer(false).custom_minimum_size.y=19
	option(column,first,"御鹤飞行",fly)
	option(column,Button.new(),"漫步云汀渡",village)
	option(column,Button.new(),"退出游戏",get_parent().shutdown)
	add_child(hint)
	hint.text="W / S  前进后退     A / D  转向     空格 / Q  升降     Shift  加速     R  复位     H  提示     Esc  菜单"
	hint.add_theme_font_size_override("font_size",21)
	hint.add_theme_constant_override("outline_size",5)
	hint.add_theme_color_override("font_outline_color",Color("0e2426b0"))
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top=-70
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func option(column,b,caption,action):
	column.add_child(b)
	b.text=caption
	b.custom_minimum_size.y=65
	b.add_theme_font_override("font",song)
	b.add_theme_font_size_override("font_size",30)
	b.add_theme_color_override("font_color",Color("ffefd1"))
	for state in ["normal","hover","focus","pressed"]:
		var style=StyleBoxFlat.new()
		style.bg_color=Color("16333280") if state=="normal" else Color("94502deb")
		style.border_width_left=3
		style.border_color=Color("e2be81")
		b.add_theme_stylebox_override(state,style)
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(action)

func open(resume):
	get_parent().pilot.active=false
	first.text="继续飞行" if resume else "御鹤飞行"
	panel.show()
	hint.hide()
	first.grab_focus()

func fly():
	started=true
	panel.hide()
	hint.visible=help_enabled
	get_parent().pilot.active=true

func village():
	get_tree().change_scene_to_file("res://Landing.tscn")
