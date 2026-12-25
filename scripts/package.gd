class_name VertaPackage
extends Node2D

var package_id := 0
var route := "A1"
var on_pallet := false
var labelled := false

func configure(id: int, assigned_route: String) -> void:
	package_id = id
	route = assigned_route
	queue_redraw()

func _draw() -> void:
	var box := Rect2(-8, -6, 16, 12)
	draw_rect(box, Color("#D89A45"))
	draw_rect(box, Color("#382A1C"), false, 1.0)
	draw_line(Vector2(0, -5), Vector2(0, 5), Color("#F4D28B"), 1.5)
	if labelled and not on_pallet:
		draw_string(ThemeDB.fallback_font, Vector2(-14, -9), "%03d %s" % [package_id, route], HORIZONTAL_ALIGNMENT_LEFT, 30, 7, Color.WHITE)

