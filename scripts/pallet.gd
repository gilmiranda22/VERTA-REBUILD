class_name VertaPallet
extends Node2D

const WAREHOUSE_ATLAS := preload("res://assets/warehouse_atlas.png")

var pallet_id := 0
var contents: Array[VertaPackage] = []

func configure(id: int) -> void:
	pallet_id = id
	queue_redraw()

func add_package(package: VertaPackage) -> void:
	contents.append(package)
	add_child(package)
	var column := (contents.size() - 1) % 5
	var row := floori(float(contents.size() - 1) / 5.0)
	package.position = Vector2(-23 + column * 11.5, -13 + row * 7.5)
	package.scale = Vector2(0.48, 0.48)
	package.on_pallet = true
	package.labelled = false
	queue_redraw()

func take_contents() -> Array[VertaPackage]:
	var result := contents.duplicate()
	contents.clear()
	queue_redraw()
	return result

func _draw() -> void:
	var rect := Rect2(-34, -23, 68, 48)
	draw_texture_rect_region(WAREHOUSE_ATLAS, rect, Rect2(920, 526, 187, 169), Color.WHITE)
	# Placa de identificacao
	var text := "P%02d  %d/20" % [pallet_id, contents.size()]
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var plate := Rect2(-w * 0.5 - 4.0, 22.0, w + 8.0, 12.0)
	draw_rect(plate, Color(0, 0, 0, 0.45))
	draw_string(font, plate.position + Vector2(4, 9), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)

