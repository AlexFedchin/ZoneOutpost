class_name Credit
extends Control
## The Zone's money: credits, written "K". Where there is room, a badge stands beside the sum:
## a hexagon with a K cut into it, like a stamped coupon.

const SIGN := "K"

## A sum as text: "1840 K".
static func text(n: int) -> String:
	return "%d %s" % [n, SIGN]

## The badge, drawn on any canvas item: centre, radius, colour.
static func badge(ci: CanvasItem, at: Vector2, r: float, c: Color) -> void:
	var hexa := PackedVector2Array()
	for i in 7:
		hexa.append(at + Vector2.from_angle(PI / 6.0 + TAU * i / 6.0) * r)
	ci.draw_colored_polygon(hexa.slice(0, 6), Color(c, 0.16))
	ci.draw_polyline(hexa, c, maxf(1.5, r * 0.14), true)
	var w := maxf(1.6, r * 0.2)
	var x := at.x - r * 0.3
	ci.draw_line(Vector2(x, at.y - r * 0.5), Vector2(x, at.y + r * 0.5), c, w, true)
	ci.draw_line(Vector2(x + w * 0.3, at.y + r * 0.04), Vector2(at.x + r * 0.36, at.y - r * 0.5), c, w, true)
	ci.draw_line(Vector2(x + r * 0.22, at.y - r * 0.1), Vector2(at.x + r * 0.38, at.y + r * 0.5), c, w, true)

var tone := Color(1.0, 0.76, 0.33)

func _init(px := 24.0, c := Color(1.0, 0.76, 0.33)) -> void:
	tone = c
	custom_minimum_size = Vector2(px, px)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	badge(self, size * 0.5, minf(size.x, size.y) * 0.46, tone)
