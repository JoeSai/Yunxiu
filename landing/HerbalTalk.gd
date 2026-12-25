extends CanvasLayer
## An overlay in canvas coordinates. The caller owns input, proximity and the script.
const INK := Color("142827f7")
const GOLD := Color("d5b579")
const IVORY := Color("fff0d2")
const LINE := Color("b89d68aa")
const VERMILION := Color("a44931")
const WIDTH := 1184.0
const HEIGHT := 146.0

var _sheet := Control.new()
var _song := SystemFont.new()
var _keys := SystemFont.new()
var _portrait: Texture2D
var seal:="藥"
var _speaker := ""
var _line := ""
var _last := false
var _action := ""
var _receipt_left := 0.
var _point := Vector2.ZERO
var _hint := ""

func _init() -> void:
	layer = 24
	if DisplayServer.get_name() == "headless":
		add_child(_sheet)
		return
	_song.font_names = PackedStringArray(["Songti SC", "Noto Serif CJK SC", "STSong", "PingFang SC"])
	_song.font_weight = 600
	_keys.font_names = PackedStringArray(["PingFang SC", "Heiti SC", "Noto Sans CJK SC"])
	_keys.font_weight = 500
	_sheet.name = "MedicineScroll"
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_sheet)
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.draw.connect(_paint)
	_sheet.resized.connect(_sheet.queue_redraw)
	_sheet.hide()

func setup(portrait: Texture2D) -> void:
	_portrait = portrait
	_sheet.queue_redraw()

func show_hint(at: Vector2, label: String) -> void:
	if is_receiving() or not _line.is_empty():return
	_point = at.round()
	_hint = label if not label.is_empty() else "交谈"
	_sheet.show()
	_sheet.queue_redraw()

func hide_hint() -> void:
	_hint = ""
	if _line.is_empty() and not is_receiving():_sheet.hide()

func show_line(speaker: String, line: String, last: bool = false, action: String = "") -> void:
	_cancel_receipt()
	_speaker = speaker
	_line = line
	_last = last
	_action = action
	_hint = ""
	_sheet.show()
	_sheet.queue_redraw()

func dismiss() -> void:
	_cancel_receipt()
	_hint = ""
	_line = ""
	_sheet.hide()

func is_receiving() -> bool:
	return _receipt_left > 0.

func show_receipt() -> void:
	_hint = ""
	_line = ""
	_receipt_left = 1.65
	_sheet.modulate.a = 0.
	_sheet.show()
	_sheet.queue_redraw()

func _cancel_receipt() -> void:
	_receipt_left = 0.
	_sheet.modulate.a = 1.

func _process(delta: float) -> void:
	if not is_receiving():return
	_receipt_left -= delta
	if _receipt_left <= 0.:
		dismiss()
		return
	_sheet.modulate.a = smoothstep(0.,.18,1.65-_receipt_left)*smoothstep(0.,.29,_receipt_left)

func _frame(rect: Rect2, cut: float, fill: Color, edge: Color) -> void:
	var a := rect.position
	var b := rect.end
	var x := Vector2(cut,0)
	var y := Vector2(0,cut)
	var c := Vector2(b.x,a.y)
	var d := Vector2(a.x,b.y)
	var path := PackedVector2Array([a+x,c-x,c+y,b-y,b-x,d+x,d-y,a+y])
	_sheet.draw_colored_polygon(path,fill)
	path.append(path[0])
	_sheet.draw_polyline(path,edge,1.2,true)

func _text(face: Font, text: String, x: float, y: float, px: int, tint: Color) -> float:
	var baseline := roundf(y+.5*(face.get_ascent(px)-face.get_descent(px)))
	_sheet.draw_string(face,Vector2(x,baseline),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)
	return face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

func _key(x: float, y: float, key: String) -> void:
	var w := 44. if key=="Esc" else 28.
	_frame(Rect2(x,y-13,w,26),4.,Color("263e37"),GOLD)
	var dx := (w-_keys.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x)*.5
	_text(_keys,key,x+roundf(dx),y,18,IVORY)

# Narrow lanceolate leaves, curved stems and a small cluster of red fruit.
func _sprig(root: Vector2, scale_x: float, scale_y: float) -> void:
	var stem := PackedVector2Array()
	for i in 9:
		var t := i/8.
		stem.append(root+Vector2(scale_x*(32.*t+18.*sin(PI*t)),scale_y*(-85.*t)))
	_sheet.draw_polyline(stem,Color("bda36dbb"),1.5,true)
	var tips := [Vector2(-8,-28),Vector2(37,-9),Vector2(-22,-28),
		Vector2(35,-18),Vector2(-14,-26),Vector2(24,-25),Vector2(-4,-25)]
	for i in tips.size():
		var v: Vector2 = tips[i]*Vector2(scale_x,scale_y)
		var n := v.orthogonal()*.17
		var a := stem[i+1]
		var shade := Color("779379bb") if i%2 else Color("90a07fbb")
		_sheet.draw_colored_polygon(PackedVector2Array([a,a+.28*v+n,a+.64*v+n,a+v,
			a+.66*v-n*.55,a+.33*v-n*.8]),shade)
		_sheet.draw_line(a,a+v*.87,Color("d7c28699"),.9,true)
	for d in [Vector2(1,0),Vector2(8,4),Vector2(8,-5)]:
		_sheet.draw_circle(stem[8]+d*Vector2(scale_x,scale_y),3.8*scale_y,Color("bd6445"),true,-1,true)

func _paint() -> void:
	var bounds := _sheet.size
	if bounds.x<1. or bounds.y<1.:return
	if is_receiving():
		_sheet.draw_set_transform(Vector2(bounds.x*.5-176.,bounds.y*.075).round())
		_frame(Rect2(-2,3,356,68),12.,Color("100f0c60"),Color("100f0c40"))
		_frame(Rect2(0,0,352,68),11.,INK,GOLD)
		_frame(Rect2(5,5,342,58),8.,Color("14282550"),LINE)
		_sprig(Vector2(18,55),.52,.42)
		_sprig(Vector2(334,55),-.52,.42)
		_text(_song,"获得",68,34,23,GOLD)
		_text(_song,"金疮药",136,34,28,IVORY)
		_text(_keys,"× 1",241,34,23,GOLD)
		return
	if _line.is_empty():
		if _hint.is_empty():return
		var w := ceilf(_keys.get_string_size(_hint,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x)+75.
		var px := clampf(_point.x,w*.5+10.,bounds.x-w*.5-10.)
		var py := clampf(_point.y,72.,bounds.y-10.)
		_sheet.draw_set_transform(Vector2(px-w*.5,py-63.).round())
		_frame(Rect2(0,0,w,48),8.,INK,GOLD)
		_key(13.,24.,"E")
		_text(_keys,_hint,53.,24.,23,IVORY)
		_sheet.draw_colored_polygon(PackedVector2Array([Vector2(w*.5-7,51),
			Vector2(w*.5,58),Vector2(w*.5+7,51)]),GOLD)
		return

	var factor := minf(1.,(bounds.x-48.)/WIDTH)
	_sheet.draw_set_transform(Vector2((bounds.x-WIDTH*factor)*.5,bounds.y-HEIGHT*factor-21.).round(),0.,Vector2.ONE*factor)
	_frame(Rect2(-3,4,WIDTH+6,HEIGHT+2),15.,Color("120f0d65"),Color("100f0c40"))
	_frame(Rect2(0,0,WIDTH,HEIGHT),13.,INK,GOLD)
	_frame(Rect2(6,6,WIDTH-12,HEIGHT-12),9.,Color("12252448"),LINE)
	var center := Vector2(118,54)
	_sheet.draw_circle(center,83.,Color("172926"),true,-1,true)
	_sheet.draw_circle(center,78.,Color("94794a"),true,-1,true)
	_sheet.draw_arc(center,81.,0,TAU,96,GOLD,1.3,true)
	_sprig(Vector2(105,129),-1.14,.98)
	_sprig(Vector2(142,130),1.03,.83)
	if _portrait and _portrait.get_height()>0:
		var original := _portrait.get_size()
		var fitted := original*minf(194./original.x,191./original.y)
		var corner := Vector2(center.x-fitted.x*.5,HEIGHT-7.-fitted.y).round()
		_sheet.draw_texture_rect(_portrait,Rect2(corner,fitted),false)
	_sheet.draw_line(Vector2(34,139),Vector2(201,139),GOLD,1.3,true)
	var x := 226.
	var end := x+_text(_song,_speaker,x,33.,31,GOLD)
	_frame(Rect2(end+14.,20.,26.,26.),2.,VERMILION,Color("cb7952"))
	_text(_song,seal,end+17.,33.,20,IVORY)
	_sheet.draw_line(Vector2(end+56.,34.),Vector2(WIDTH-34.,34.),LINE,1.,true)
	var px := 31
	while px>20 and _song.get_string_size(_line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>WIDTH-x-30.:
		px-=1
	_text(_song,_line,x,78.,px,IVORY)
	var caption := _action if not _action.is_empty() else ("结束" if _last else "继续")
	var button_x := WIDTH-191.-ceilf(_keys.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x)
	_key(button_x,118.,"E")
	_text(_keys,caption,button_x+37.,118.,19,IVORY)
	_key(WIDTH-121.,118.,"Esc")
	_text(_keys,"退出",WIDTH-68.,118.,19,Color("d7ceb5"))
