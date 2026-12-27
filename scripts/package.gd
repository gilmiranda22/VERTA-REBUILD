class_name VertaPackage
extends Node2D

const STATUS_TO_STATION := "a caminho da estação"
const STATUS_TO_DISPATCH := "para despachar"
const STATUS_IN_CART := "no carrinho"

var package_id := 0
var route := "A1"
var on_pallet := false
var labelled := false
var status := STATUS_TO_STATION

func configure(id: int, assigned_route: String) -> void:
	package_id = id
	route = assigned_route
	queue_redraw()

func _draw() -> void:
	var box := Rect2(-8, -6, 16, 12)
	# Sombra + corpo de papelao com luz lateral
	draw_rect(Rect2(box.position + Vector2(1.5, 2.0), box.size), Color(0, 0, 0, 0.3))
	draw_rect(box, Color("#D89A45"))
	draw_rect(Rect2(box.position, Vector2(5, box.size.y)), Color("#E8B25E"))
	draw_rect(Rect2(box.position + Vector2(box.size.x - 4, 0), Vector2(4, box.size.y)), Color("#BE8136"))
	draw_rect(box, Color("#382A1C"), false, 1.0)
	# Fita de fechamento
	draw_line(Vector2(0, -5), Vector2(0, 5), Color("#F4D28B"), 2.5)
	draw_line(Vector2(-7, 0), Vector2(7, 0), Color("#F4D28B", 0.6), 1.0)
	if labelled and not on_pallet:
		# Etiqueta com id + rota; cor da faixa conforme a rota (A/B/C)
		var text := "%03d %s" % [package_id, route]
		var font := ThemeDB.fallback_font
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
		var tag := Rect2(-w * 0.5 - 3.0, -17.0, w + 6.0, 10.0)
		draw_rect(tag, Color(0, 0, 0, 0.45))
		var route_color := Color("#F58220")
		if route.begins_with("B"):
			route_color = Color("#0EA3DC")
		elif route.begins_with("C"):
			route_color = Color("#26B95E")
		draw_rect(Rect2(tag.position, Vector2(3, tag.size.y)), route_color)
		draw_string(font, tag.position + Vector2(5, 8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color.WHITE)


