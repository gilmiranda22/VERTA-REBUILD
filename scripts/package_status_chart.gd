class_name PackageStatusChart
extends Control

const LABELS := ["a caminho da estação", "para despachar", "no carrinho"]
const COLORS := [Color("#F58220"), Color("#43A5F5"), Color("#61C554")]
const TEXT_MAIN := Color("#F2F5F7")
const TEXT_DIM := Color("#AEB7C2")

var values: Array[int] = [0, 0, 0]
var chart_mode := "pizza"

func set_data(counts: Dictionary, new_mode: String) -> void:
	values = [
		int(counts.get(LABELS[0], 0)),
		int(counts.get(LABELS[1], 0)),
		int(counts.get(LABELS[2], 0))
	]
	chart_mode = new_mode
	queue_redraw()

func _draw() -> void:
	var font := ThemeDB.fallback_font
	var total := values[0] + values[1] + values[2]
	if chart_mode == "colunas":
		_draw_columns(font, total)
	else:
		_draw_pie(font, total)

func _draw_pie(font: Font, total: int) -> void:
	var center := Vector2(105, size.y * 0.5)
	var radius := minf(74.0, size.y * 0.40)
	var start_angle := -PI * 0.5
	if total > 0:
		for index in range(values.size()):
			var sweep := TAU * float(values[index]) / float(total)
			if sweep > 0.0:
				var points := PackedVector2Array([center])
				var segment_count := maxi(3, ceili(sweep * 16.0))
				for step in range(segment_count + 1):
					var angle := start_angle + sweep * float(step) / float(segment_count)
					points.append(center + Vector2(cos(angle), sin(angle)) * radius)
				draw_colored_polygon(points, COLORS[index])
				start_angle += sweep
	else:
		draw_circle(center, radius, Color("#3A3C46"))

	draw_circle(center, radius * 0.47, Color("#211E29"))
	_draw_text(font, str(total), center + Vector2(-14, 2), 18, TEXT_MAIN)
	_draw_text(font, "pacotes", center + Vector2(-25, 20), 10, TEXT_DIM)
	var legend_x := 220.0
	var legend_y := 36.0
	for index in range(LABELS.size()):
		draw_rect(Rect2(legend_x, legend_y - 10, 12, 12), COLORS[index])
		_draw_text(font, LABELS[index], Vector2(legend_x + 22, legend_y), 12, TEXT_MAIN)
		_draw_text(font, "%d  (%d%%)" % [values[index], roundi(100.0 * float(values[index]) / float(total)) if total > 0 else 0], Vector2(legend_x + 22, legend_y + 18), 10, TEXT_DIM)
		legend_y += 47.0

func _draw_columns(font: Font, total: int) -> void:
	var chart_rect := Rect2(32, 18, maxf(size.x - 60.0, 120.0), maxf(size.y - 48.0, 80.0))
	draw_line(Vector2(chart_rect.position.x, chart_rect.end.y), chart_rect.end, Color(1, 1, 1, 0.24), 1.0)
	var max_value := maxi(total, 1)
	var slot_width := chart_rect.size.x / 3.0
	for index in range(values.size()):
		var bar_width := minf(54.0, slot_width * 0.48)
		var bar_height := chart_rect.size.y * float(values[index]) / float(max_value)
		var x := chart_rect.position.x + slot_width * (float(index) + 0.5) - bar_width * 0.5
		var y := chart_rect.end.y - bar_height
		if bar_height > 0.0:
			draw_rect(Rect2(x, y, bar_width, bar_height), COLORS[index])
		_draw_text(font, str(values[index]), Vector2(x + 8.0, y - 5.0), 11, TEXT_MAIN)
		var short_label: String = ["A caminho", "Despachar", "No carrinho"][index]
		_draw_text(font, short_label, Vector2(chart_rect.position.x + slot_width * float(index) + 3.0, chart_rect.end.y + 18.0), 10, TEXT_DIM)

func _draw_text(font: Font, text: String, position: Vector2, font_size: int, color: Color) -> void:
	draw_string(font, position + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, 0.5))
	draw_string(font, position, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

