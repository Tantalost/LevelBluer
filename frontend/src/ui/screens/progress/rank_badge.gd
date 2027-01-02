extends Control
## Decorative PvP emblem. Only the server assigns a rank.
func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var unit: float = floorf(minf(size.x/35.0,size.y/23.0))
	if unit < 1: return
	draw_set_transform((size-Vector2(35,23)*unit).round()*.5,0,Vector2.ONE*unit)
	var ink: Color = Color("050B18")
	var ice: Color = Color("8FF0E6")
	var blue: Color = Color("2E6BFF")
	for wing: int in 2:
		for feather: int in 3:
			for line: int in 3:
				var x: int = feather*2+line
				var width: int = 14-x
				var bar: Rect2 = Rect2(x if wing == 0 else 21, 4+feather*4+line,width,1)
				draw_rect(bar.grow_individual(1,0,1,1),ink)
				draw_rect(bar,ice if line==0 else blue)
	# Mirrored stepped shield with an inset lightning bolt.
	for y: int in 21:
		var half: int = 9-maxi(0,y-12)-maxi(0,3-y)
		var box: Rect2 = Rect2(17-half,y+1,2*half+1,1)
		draw_rect(Rect2(box.position-Vector2(1,0),box.size+Vector2(2,0)),ink)
		draw_rect(box,ice if y<12 else Color("4FE0D4"))
		if y>1 and half>3:
			draw_rect(Rect2(box.position+Vector2(2,0),box.size-Vector2(4,0)),blue if y<5 else Color("102040"))
	for i: int in 6:
		draw_rect(Rect2(18-i,5+i,4,1),Color("F3ECD6"))
		draw_rect(Rect2(18-i,11+i,4,1),ice)
	draw_rect(Rect2(14,10,7,2),Color("F3ECD6"))
