extends Node2D
func _draw() -> void:
	draw_set_transform(Vector2(120,120))
	for i in range(12,0,-1):
		draw_circle(Vector2(15,9),67+i*2,Color(0,0,0,.065))
	for r in 67:
		var col := Color("47250e").lerp(Color("fcc067"),pow(absf(cos(.13*r)),6.))
		draw_circle(Vector2.ZERO,67-r,col)
	for i in 61:
		draw_circle(Vector2(-.21*i,-i*.7),36,Color("be7840").lerp(Color("ffdf96"),i/61.))
	draw_circle(Vector2(-13,-42),26,Color("efae51"))
	draw_circle(Vector2(-13,-42),18,Color("ffdb83"))
	draw_line(Vector2(-13,-42),Vector2(-14,-53),Color("321e0c"),4)

