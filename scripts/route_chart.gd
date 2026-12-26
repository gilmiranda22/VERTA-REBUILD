class_name RouteChart
extends Control

# Grafico de throughput por rota:
# - Barras: pacotes acumulados por gaiola (A1..C6) com taxa recente (pacotes/min).
# - Linhas: historico acumulado por letra de rota (A/B/C) na janela de tempo.

const ROUTE_COLORS := {
	"A": Color("#F58220"),
	"B": Color("#0EA3DC"),
	"C": Color("#26B95E"),
}
const TEXT_MAIN := Color("#F2F5F7")
const TEXT_DIM := Color("#9FB0BC")

var counts: Dictionary = {}
var rates: Dictionary = {}
var series: Dictionary = {}  # letra -> PackedVector2Array (t, total_acumulado)
var window_end := 0.0


func set_data(p_counts: Dictionary, p_rates: Dictionary, p_series: Dictionary, p_end: float) -> void:
	counts = p_counts
	rates = p_rates
	series = p_series
	window_end = p_end
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var w := size.x
	var h := size.y
	if w < 50.0 or h < 50.0:
		return

	# ---------- Barras por rota (3 colunas: A, B, C) ----------
	var max_count := 1
	for value in counts.values():
		max_count = maxi(max_count, int(value))

	var bars_h := h * 0.58
	var col_w := w / 3.0
	var letters := ["A", "B", "C"]
	for gi in range(letters.size()):
		var letter: String = letters[gi]
		var color: Color = ROUTE_COLORS[letter]
		var col_x := float(gi) * col_w
		var total := 0
		for n in range(1, 7):
			total += int(counts.get("%s%d" % [letter, n], 0))
		_draw_text(font, letter + " · " + str(total), Vector2(col_x + 4, 12), 11, color)

		var row_h := (bars_h - 16.0) / 6.0
		for n in range(6):
			var route := "%s%d" % [letter, n + 1]
			var count := int(counts.get(route, 0))
			var rate := float(rates.get(route, 0.0))
			var y := 16.0 + float(n) * row_h
			_draw_text(font, route, Vector2(col_x + 4, y + row_h - 3.0), 10, TEXT_DIM)
			var track := Rect2(col_x + 30.0, y + 2.0, col_w - 92.0, row_h - 5.0)
			draw_rect(track, Color(1, 1, 1, 0.08))
			if count > 0:
				var fill_w := track.size.x * float(count) / float(max_count)
				draw_rect(Rect2(track.position, Vector2(fill_w, track.size.y)), color)
			var label_y := y + row_h - 3.0
			draw_string(font, Vector2(track.end.x + 5, label_y), str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, TEXT_MAIN)
			if rate > 0.05:
				var count_w := font.get_string_size(str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
				draw_string(font, Vector2(track.end.x + 9.0 + count_w, label_y), "%.1f/min" % rate, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, TEXT_DIM)
		if gi > 0:
			draw_line(Vector2(col_x, 4), Vector2(col_x, bars_h), Color(1, 1, 1, 0.08), 1.0)

	# ---------- Linhas historicas por letra ----------
	var spark_top := bars_h + 8.0
	var spark_h := h - spark_top - 12.0
	draw_line(Vector2(0, spark_top), Vector2(w, spark_top), Color(1, 1, 1, 0.10), 1.0)
	_draw_text(font, "ACUMULADO POR ROTA (90s)", Vector2(4, spark_top + 11), 9, TEXT_DIM)

	var plot := Rect2(4, spark_top + 14, w - 76.0, spark_h - 16.0)
	if plot.size.x > 10.0 and plot.size.y > 4.0:
		var t_min := window_end - 90.0
		for points in series.values():
			if not points.is_empty():
				t_min = maxf(t_min, points[0].x)
		var t_span := maxf(window_end - t_min, 1.0)
		var y_max := 1.0
		for points in series.values():
			for point in points:
				y_max = maxf(y_max, point.y)
		# Grade + eixo
		draw_rect(plot, Color(1, 1, 1, 0.05))
		draw_line(plot.position, Vector2(plot.position.x, plot.end.y), Color(1, 1, 1, 0.14), 1.0)
		draw_line(Vector2(plot.position.x, plot.end.y), plot.end, Color(1, 1, 1, 0.14), 1.0)
		_draw_text(font, str(int(y_max)), Vector2(plot.end.x + 4, plot.position.y + 8), 9, TEXT_DIM)
		_draw_text(font, "0", Vector2(plot.end.x + 4, plot.end.y), 9, TEXT_DIM)

		var drawn_any := false
		for letter in letters:
			var points: PackedVector2Array = series.get(letter, PackedVector2Array())
			if points.size() < 2:
				continue
			drawn_any = true
			var color: Color = ROUTE_COLORS[letter]
			var prev := _map_point(points[0], plot, t_min, t_span, y_max)
			for i in range(1, points.size()):
				var cur := _map_point(points[i], plot, t_min, t_span, y_max)
				draw_line(prev, cur, color, 1.6)
				prev = cur
			draw_circle(prev, 2.4, color)

		var legend_x := plot.end.x + 24.0
		var legend_y := plot.position.y + 4.0
		for letter in letters:
			var points: PackedVector2Array = series.get(letter, PackedVector2Array())
			var last_total := 0.0
			if not points.is_empty():
				last_total = points[points.size() - 1].y
			draw_rect(Rect2(legend_x, legend_y - 7, 8, 8), ROUTE_COLORS[letter])
			_draw_text(font, "%s %d" % [letter, int(last_total)], Vector2(legend_x + 12, legend_y + 1), 10, TEXT_MAIN)
			legend_y += 14.0

		if not drawn_any:
			_draw_text(font, "coletando amostras...", Vector2(plot.position.x + 6, plot.position.y + 14), 10, TEXT_DIM)


func _map_point(point: Vector2, plot: Rect2, t_min: float, t_span: float, y_max: float) -> Vector2:
	var fx := clampf((point.x - t_min) / t_span, 0.0, 1.0)
	var fy := clampf(point.y / y_max, 0.0, 1.0)
	return Vector2(plot.position.x + fx * plot.size.x, plot.end.y - fy * plot.size.y)


func _draw_text(font: Font, text: String, pos: Vector2, font_size: int, color: Color) -> void:
	draw_string(font, pos + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, 0.4))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
