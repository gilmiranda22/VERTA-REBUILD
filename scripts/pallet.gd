class_name VertaPallet
extends Node2D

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

func take_contents() -> Array[VertaPackage]:
	var result := contents.duplicate()
	contents.clear()
	return result

func _draw() -> void:
	draw_rect(Rect2(-31, -20, 62, 40), Color("#9A6A37"))
	draw_rect(Rect2(-31, -20, 62, 40), Color("#3E2B18"), false, 2.0)
	for y in [-12.0, 0.0, 12.0]:
		draw_line(Vector2(-29, y), Vector2(29, y), Color("#D5A86A"), 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(-27, 28), "P%02d  %d/20" % [pallet_id, contents.size()], HORIZONTAL_ALIGNMENT_LEFT, 60, 8, Color.WHITE)

