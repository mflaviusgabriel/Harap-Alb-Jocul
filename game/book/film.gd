extends Control
signal finished
signal action(id:String)
var buttons:Array[Button] = []
var serving := false
var menu_elapsed := 0.
var previous_limit := -1
var credits:Button
var portal:SubViewport
var selected := 0
var trace := 0.
var layer:Control
const ITEMS := ["Începe povestea","Mod prezentare","Revezi introducerea","Setări","Credite","Ieșire","Continuă","Încarcă"]
const IDS := ["start","guide","replay","settings","credits","exit","continue","load"]

func start_menu(reduced:bool,lite:bool) -> void:
	still = reduced
	simple = lite
	serif.font_names = PackedStringArray(["Palatino Linotype","Georgia","Times New Roman"])
	score = preload("res://sound/score.gd").new()
	add_child(score)
	score.setup("OFF")
	end_line = 10. + score.duration
	printed.resize(7)
	_landscape()
	enter_menu(true)

func apply_options(reduced:bool,lite:bool) -> void:
	still = reduced
	simple = lite
	portal.size = Vector2i(960,600) if simple else Vector2i(1600,1000)
	portal.get_child(0).size = portal.size
	shader.set_shader_parameter("simple",simple)
	portal.render_target_update_mode = SubViewport.UPDATE_ONCE if still else SubViewport.UPDATE_WHEN_VISIBLE

func enter_menu(instant:bool) -> void:
	if serving:
		return
	serving = true
	previous_limit = Engine.max_fps
	Engine.max_fps = 60
	score.enter_menu(instant)
	if instant or move < 1.:
		t = end_line + 4.5
		move = 1.
		opened = 1.
		headline = 1.
		center = Vector2(221,0)
		pitch = 0.
		roll = 0.
		distance = 625.
		shader.set_shader_parameter("travel",1.)
		shader.set_shader_parameter("heading",1.)
		shader.set_shader_parameter("ink",1.)
	if logo:
		logo.stop()
		logo.hide()
		shade.hide()
	for child in get_children():
		if child is SubViewport and child != portal:
			child.queue_free()
	for i in printed.size():
		if i!=7:
			printed[i]=null
	menu_elapsed = 2. if instant or still else 0.
	layer = Control.new()
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(layer)
	layer.size = Vector2(1280,800)
	var skin := Theme.new()
	skin.default_font = serif
	skin.default_font_size = 30
	for state in ["normal","hover","focus","pressed","disabled","hover_pressed"]:
		skin.set_stylebox(state,"Button",StyleBoxEmpty.new())
	for key in ["font_color","font_pressed_color","font_hover_color","font_focus_color"]:
		skin.set_color(key,"Button",Color("fff1d2") if key=="font_color" else Color("ffce77"))
	skin.set_color("font_outline_color","Button",Color("19150fea"))
	skin.set_constant("outline_size","Button",4)
	layer.theme=skin
	var order := [6,0,7,1,2,3,4,5]
	for i in ITEMS.size():
		var b:=Button.new()
		b.text=ITEMS[i]
		b.size=Vector2(384,43)
		b.position=Vector2(154,331+order.find(i)*47)
		if i == 6:
			b.disabled = not has_bookmark()
		b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		b.focus_entered.connect(_mark.bind(i))
		b.mouse_entered.connect(b.grab_focus)
		b.pressed.connect(_choose.bind(i))
		layer.add_child(b)
		buttons.append(b)
	if buttons[6].disabled:
		order.erase(6)
	for n in order.size():
		var b := buttons[order[n]]
		b.focus_neighbor_top=b.get_path_to(buttons[order[n-1]])
		b.focus_neighbor_bottom=b.get_path_to(buttons[order[(n+1)%order.size()]])
		b.focus_next=b.focus_neighbor_bottom
		b.focus_previous=b.focus_neighbor_top
	buttons[order[0]].grab_focus()
	_update_menu(0.)

func has_bookmark() -> bool:
	if not DirAccess.dir_exists_absolute("user://player-saves"):
		return false
	for file in DirAccess.get_files_at("user://player-saves"):
		if file.ends_with(".json") or file.ends_with(".json.bak"):
			return true
	return false


func _exit_tree() -> void:
	if previous_limit>=0:
		Engine.max_fps=previous_limit

func _mark(i:int) -> void:
	selected=i
	trace=0.
	if menu_elapsed>1. and not still:
		Engine.max_fps=60

func _choose(i:int) -> void:
	score.cue()
	if i!=4:
		action.emit(IDS[i])
		return
	set_menu_enabled(false)
	credits=Button.new()
	credits.text="Înapoi   ·   Esc"
	credits.size=Vector2(250,56)
	credits.position=Vector2(221,615)
	credits.theme=layer.theme
	credits.pressed.connect(_dismiss_credits)
	add_child(credits)
	credits.grab_focus()

func _unhandled_input(event:InputEvent) -> void:
	if credits and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_dismiss_credits()

func _dismiss_credits() -> void:
	credits.queue_free()
	credits=null
	set_menu_enabled(true)
	buttons[4].grab_focus()

func set_menu_enabled(enabled:bool) -> void:
	layer.visible=enabled

func _update_menu(delta:float) -> void:
	menu_elapsed+=delta
	trace=1. if still else minf(trace+delta*5.,1.)
	for i in buttons.size():
		buttons[i].modulate.a=1. if still else smoothstep(-.16+i*.06,.38+i*.06,menu_elapsed)
	if menu_elapsed>2. and trace>=1. and Engine.max_fps!=30:
		Engine.max_fps=30
	if still:
		if portal.render_target_update_mode==SubViewport.UPDATE_WHEN_VISIBLE:
			portal.render_target_update_mode=SubViewport.UPDATE_ONCE
	else:
		shader.set_shader_parameter("seconds",18.3+sin((t-18.3)*.06)*16.67)
	queue_redraw()

func _frontispiece() -> void:
	var gold:=Color("f7c275",headline)
	var ivory:=Color("fff0ca",headline)
	_type("POVESTEA LUI",346,125,35,ivory)
	_type("HARAP-ALB",346,219,92,ivory)
	_type("Ion Creangă",346,283,36,gold)
	for side in [-1,1]:
		draw_line(Vector2(346+side*123,272),Vector2(346+side*202,272),gold,1.3,true)
		var x:float=346+side*210
		draw_colored_polygon([Vector2(x-6,272),Vector2(x,266),Vector2(x+6,272),Vector2(x,278)],gold)
	if not serving:
		return
	if credits:
		var lines := [
			"Filament Studios",
			"După basmul lui Ion Creangă",
			"Muzică · Kevin MacLeod și Filament Studios",
			"Ilustrații realizate cu ajutorul IA",
			"v1.0.0 · Voce și subtitrări" if ResourceLoader.exists("res://sound/V9.wav") else "v1.0.0 · Muzică și subtitrări",
			"Vocea de la intro este generată cu IA." if ResourceLoader.exists("res://sound/V9.wav") else "Această copie nu include vocea de la intro.",
			"Licențe și surse în CREDITS.md",
		]
		for i in lines.size():
			_type(lines[i],346,365+i*38,24 if i>0 else 31,ivory)
	elif layer.visible:
		var y := buttons[selected].position.y + 21.5
		var length:=serif.get_string_size(ITEMS[selected],HORIZONTAL_ALIGNMENT_LEFT,-1,30).x*.5+21.
		var color:=Color("ffcc79",buttons[selected].modulate.a)
		for side in [-1,1]:
			var x:float=346.+side*length
			draw_line(Vector2(x,y),Vector2(x+side*43.*trace,y),color,1.5,true)
			draw_colored_polygon([Vector2(x-5,y),Vector2(x,y-5),Vector2(x+5,y),Vector2(x,y+5)],color)
		var version: String = ProjectSettings.get_setting("application/config/version")
		_type("FILAMENT STUDIOS     ·     " + version,346,749,17,Color("f0d7a9",buttons[5].modulate.a))


const W := 442.0
const H := 580.0
const QUOTE := "Amu cică era odată într-o țară un crai, care avea trei feciori."
const DESK := preload("res://book/desk.png")
const COVER := preload("res://book/cover.png")
var t := 0.0
var subtitles := true
var still := false
var simple := false
var score
var shade: ColorRect
var logo: VideoStreamPlayer
var serif := SystemFont.new()
var printed: Array[Texture2D] = []
var shader := ShaderMaterial.new()
var move := 0.0
var opened := 0.0
var end_line := 0.0
var center := Vector2.ZERO
var roll := 0.0
var pitch := 0.0
var distance := 0.0
var light := 1.0
var headline := 0.0

func start(voice:String, reduced:bool, lite:bool) -> void:
	still = reduced
	simple = lite
	serif.font_names = PackedStringArray(["Palatino Linotype","Georgia","Times New Roman"])
	score = preload("res://sound/score.gd").new()
	add_child(score)
	score.setup(voice)
	end_line = 10.0 + score.duration
	_print_book()
	shade = ColorRect.new()
	shade.size = Vector2(1280,800)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.material = ShaderMaterial.new()
	shade.material.shader = preload("res://book/falloff.gdshader")
	add_child(shade)
	logo = VideoStreamPlayer.new()
	logo.expand = true
	logo.size = Vector2(1280,720)
	logo.position.y = 40
	logo.stream = preload("res://sound/b3.ogv")
	add_child(logo)
	logo.play()
	score.tick(0.0)

func set_volume(v:float) -> void:
	score.set_volume(v)

func _sheet(dim:Vector2i) -> SubViewport:
	var page := SubViewport.new()
	page.disable_3d = true
	page.size = dim
	page.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(page)
	printed.append(page.get_texture())
	return page

func _label(page:SubViewport, words:String, y:int, pt:int, ink:Color) -> void:
	var l := Label.new()
	l.text = words
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size.x = page.size.x
	l.position.y = y
	l.add_theme_font_override("font",serif)
	l.add_theme_font_size_override("font_size",pt)
	l.add_theme_color_override("font_color",ink)
	if ink.r > .8:
		l.add_theme_color_override("font_shadow_color",Color("3c1408"))
		l.add_theme_constant_override("shadow_offset_y",4)
	page.add_child(l)

func _print_book() -> void:
	var paper := NoiseTexture2D.new()
	paper.width = 512
	paper.height = 512
	var grain := FastNoiseLite.new()
	grain.frequency = .35
	paper.noise = grain
	for i in 7:
		var page := _sheet(Vector2i(884,1160))
		var bg := TextureRect.new()
		bg.size = page.size
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.texture = COVER if i==0 else DESK
		page.add_child(bg)
		if i==0:
			_label(page,"ION CREANGĂ",157,54,Color("ffe5a0"))
			_label(page,"POVESTEA LUI",330,70,Color("ffdc87"))
			_label(page,"HARAP-ALB",415,110,Color("ffe6a3"))
			_label(page,"—  ◇  —",590,48,Color("edbf66"))
		else:
			var wash := ColorRect.new()
			wash.size = page.size
			wash.color = Color("ffe9bcef")
			page.add_child(wash)
			var fibers := TextureRect.new()
			fibers.size = page.size
			fibers.texture = paper
			fibers.modulate.a = .09
			page.add_child(fibers)
			var red := Color("853420")
			var brown := Color("40261b")
			_label(page,"—   ◇   —",102,45,red)
			if i==1:
				_label(page,"I",245,95,red)
				_label(page,"Amu cică era odată\nîntr-o țară un crai,\ncare avea trei feciori.",443,64,brown)
			elif i>=4:
				if i!=4:
					var plate := TextureRect.new()
					plate.texture = load("res://assets/"+("prolog-pod" if i==5 else "codru")+".webp")
					plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					plate.size = Vector2(716,402)
					plate.position = Vector2(84,370)
					plate.modulate = Color(1.,.86,.64,.76)
					page.add_child(plate)
				else:
					_label(page,"◇",466,124,red)
			elif i==2:
				_label(page,"Povestea lui\nHarap-Alb",352,96,brown)
				_label(page,"ION CREANGĂ",732,43,red)
			else:
				_label(page,"ION CREANGĂ",184,36,brown)
				_label(page,"Povestea lui Harap-Alb",860,47,brown)
			_label(page,"◇",992,45,red)
	_landscape()
	var candlestick := _sheet(Vector2i(240,240))
	candlestick.transparent_bg = true
	candlestick.add_child(preload("res://book/candle.gd").new())

func _landscape() -> void:
	portal = _sheet(Vector2i(960,600) if simple else Vector2i(1600,1000))
	portal.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var canvas := ColorRect.new()
	canvas.size = portal.size
	shader.shader = preload("res://book/kingdom.gdshader")
	for key in {"hills":"sky","palace":"court","oak":"trees","clouds":"cloud"}:
		var file:String = {"hills":"sky","palace":"court","oak":"trees","clouds":"cloud"}[key]
		shader.set_shader_parameter(key,load("res://book/"+file+".png"))
	shader.set_shader_parameter("simple",simple)
	canvas.material = shader
	portal.add_child(canvas)
	portal.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE

func _process(delta:float) -> void:
	if not score:
		return
	t += delta
	score.tick(t)
	if serving:
		_update_menu(delta)
		return
	logo.visible = t < 1.8
	shade.visible = not logo.visible and move<1.
	if t >= end_line+4.5:
		finished.emit()
		return
	opened = smoothstep(5.65,7.63,t) if not still else float(t>=6.8)
	move = smoothstep(end_line-.45,end_line+3.68,t)
	if still:
		move = float(t >= end_line+1.6)
	headline = smoothstep(end_line+3.42,end_line+4.4,t)
	var settle := 0.0 if still else 1.0-smoothstep(1.8,5.55,t)
	center = Vector2(34.0*(1.-opened)+221.*move,0.)
	roll = (-.113+.066*opened)*(1.-move) if not still else 0.
	pitch = (.315+.23*settle-.19*opened)*(1.-move) if not still else 0.
	# Dolly through the illustration plane. Interpolate projected size logarithmically.
	distance = (1920.+330.*settle+200.*opened)*pow(625./2120.,move)
	light = 1. if still else .985+.019*sin(9.*t)+.01*sin(16.34*t)
	shade.material.set_shader_parameter("strength",(1.-move)*smoothstep(1.86,3.2,t))
	shade.material.set_shader_parameter("flicker",light)
	shader.set_shader_parameter("ink",smoothstep(9.85,end_line+.3,t))
	shader.set_shader_parameter("seconds",0. if still else t)
	shader.set_shader_parameter("travel",move)
	shader.set_shader_parameter("heading",headline)
	queue_redraw()

func _p(x:float,y:float,z:float) -> Vector2:
	var v := (Vector2(x,y)-center).rotated(roll)
	var k := 1920./(distance-v.y*sin(pitch)-z*cos(pitch))
	return Vector2(640,400)+Vector2(v.x,v.y*cos(pitch)-z*sin(pitch))*k

func _rect3(x:float,y:float,w:float,h:float,z:float) -> PackedVector2Array:
	return PackedVector2Array([_p(x,y,z),_p(x+w,y,z),_p(x+w,y+h,z),_p(x,y+h,z)])

const UVS := [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]
func _quad(points:PackedVector2Array,c:Color,tex:Texture2D=null) -> void:
	draw_polygon(points,PackedColorArray([c]),PackedVector2Array(UVS),tex)

func _leaf(turn:float, bend:float, z:float, front:int, back:int) -> void:
	var n := 12 if simple else 36
	if absf(bend)<.001:
		n = 6 if simple else 16
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var tris := PackedInt32Array()
	var material_id := -1
	var x := 0.
	var a := _p(x,-H*.5,z)
	var b := _p(x,H*.5,z)
	for i in n:
		var u := float(i)/n
		var v := float(i+1)/n
		var angle := PI*turn+bend*(1.-u-v)
		x += W/n*cos(angle)
		z += W/n*sin(angle)
		var c := _p(x,-H*.5,z)
		var d := _p(x,H*.5,z)
		var reverse := c.x < a.x
		var idx := back if reverse else front
		var left := 1.-u if reverse else u
		var right := 1.-v if reverse else v
		var value := (.57+.43*absf(cos(angle)))*light*(1.-.33*exp(-19.*u))
		if idx==0:
			value *= 1.13
		var color := Color(value,value*.975,value*.92)
		if material_id != idx and points.size()>0:
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),tris,points,colors,uv,PackedInt32Array(),PackedFloat32Array(),printed[material_id].get_rid())
			points.clear()
			tris.clear()
			colors.clear()
			uv.clear()
		material_id = idx
		var m := points.size()
		points.append_array(PackedVector2Array([a,c,d,b]))
		colors.append_array(PackedColorArray([color,color,color,color]))
		uv.append_array(PackedVector2Array([Vector2(left,0),Vector2(right,0),Vector2(right,1),Vector2(left,1)]))
		tris.append_array(PackedInt32Array([m,m+1,m+2,m,m+2,m+3]))
		a=c
		b=d
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),tris,points,colors,uv,PackedInt32Array(),PackedFloat32Array(),printed[material_id].get_rid())

func _candle() -> void:
	var base := _p(-531,-170,-40)
	var scale_px := 1920./distance
	draw_set_transform(base,0.,Vector2.ONE*scale_px)
	draw_texture(printed[8],Vector2(-120,-120))
	for i in range(24,0,-1):
		draw_circle(Vector2(-14,-58),i*6,Color(1.,.55,.09,.019))
	for i in 32:
		var f := i/32.
		draw_circle(Vector2(-14.+(light-1.)*135.*f,-54.-32.*f),10.*(1.-f*f),Color("fff6cc"))
	draw_set_transform(Vector2.ZERO)

func _table() -> void:
	_quad(_rect3(-1230,-790,2460,1580,-42),Color(.66,.59,.56),DESK)
	_candle()
	for side in [1,-1]:
		if side<0 and opened<.5:
			continue
		var amount := 1. if side==1 else smoothstep(.5,.99,opened)
		for j in range(9,0,-1):
			_quad(_rect3(-j*2.+10,-292-j*1.35+15,side*452.*amount+j*3,590+j*3,-41),Color(0.,0.,0.,.09))
		for j in 6:
			_quad(_rect3(0,-297,450*side*amount,594,-40+j),Color("44170c") if j<5 else Color("913723"))
		if side==1:
			for j in 19:
				_quad(_rect3(0,-287,439.-j*.13,574,-34+j*1.83),Color("ce9d5a") if j%2==0 else Color("f5d192"))
	# Rounded leather binding.
	for j in 18:
		var a := PI*j/18.
		_quad(_rect3(-19.*sin(a),-296,22,592,-39.+j*2.35),Color("611b0d").lightened(.1*sin(a)))
	if opened<.001:
		_leaf(0,0,10,0,2)
		return
	_leaf(0,0,1,3,1)
	var mat := _rect3(13,-130,416,260,1.3)
	_quad(_rect3(10,-133,422,266,1.2),Color("aa7939"))
	_quad(mat,Color.WHITE,printed[7])
	if t>=9.94:
		_leaf(1.,-.095,6.,2,1)
		return
	if opened<.5:
		_quad(_rect3(0,-290,W*(1.-2.*opened),580,2),Color(.14,.04,.02,.38))
	else:
		_leaf(opened,0.,9.,0,4)
	var count := 3 if simple else 6
	var turns: Array[float] = []
	for j in count:
		var delay := 1.7*j/(count-1)
		var q := smoothstep(6.91+delay,8.24+delay,t)
		if still:
			q = float(q>.5)
		turns.append(q)
	for j in count:
		var q := turns[j]
		if q>.5 and (j==count-1 or turns[j+1]<1.):
			_leaf(q,.38*sin(PI*q)-.095*q,3.+j*.68,2,1 if j==count-1 else 4+j%3)
	for j in range(count-1,-1,-1):
		var q := turns[j]
		if q<=.5 and (j==0 or turns[j-1]>0.):
			_leaf(q,.38*sin(PI*q),6.-j*.6,2 if j==0 else 4+j%3,4)
	if opened<.5:
		_leaf(opened,0.,9.,0,2)

func _type(text:String, x:float, y:float, pt:int, color:Color) -> void:
	var pos := Vector2(x-serif.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x*.5,y)
	draw_string(serif,pos+Vector2(1,3),text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,Color(0.,0.,0.,.7*color.a))
	draw_string(serif,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,color)

func _draw() -> void:
	var screen := Rect2(0,0,1280,800)
	draw_rect(screen,Color.BLACK)
	if t<1.8 or not score:
		return
	if move<.99999:
		_table()
	else:
		_quad(_rect3(13,-130,416,260,1.3),Color.WHITE,printed[7])
	if headline>0.:
		_frontispiece()
	if subtitles and t>=10. and t<=end_line+.26:
		draw_rect(Rect2(164,666,952,58),Color("0c1315ef"))
		_type(QUOTE,640,705,30,Color("fff2d5"))
	var alpha := 1.-smoothstep(1.84,3.37,t)
	draw_rect(screen,Color(0,0,0,alpha))
