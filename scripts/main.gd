extends Node2D

# SORTLINE - Planta operacional do nivel 1
# Visual: piso em placas, zonas com sombra/brilho, faixas de circulacao
# e esteira animada (chevrons deslizam no sentido do fluxo).

const FLOOR_COLOR := Color("#555B5A")
const FLOOR_LINE := Color(1, 1, 1, 0.07)
const WALL_COLOR := Color("#758083")
const CAMERA_MOVE_SPEED := 520.0
const CAMERA_MIN_ZOOM := 0.75
const CAMERA_MAX_ZOOM := 1.65
const CAMERA_ZOOM_STEP := 0.1
const WAREHOUSE_ATLAS := preload("res://assets/warehouse_atlas.png")

var _time := 0.0
var _dragging_camera := false
@onready var _camera: Camera2D = $Camera2D


func _process(delta: float) -> void:
	_time += delta
	var move := Vector2(
		maxf(Input.get_action_strength("ui_right"), 1.0 if Input.is_key_pressed(KEY_D) else 0.0) - maxf(Input.get_action_strength("ui_left"), 1.0 if Input.is_key_pressed(KEY_A) else 0.0),
		maxf(Input.get_action_strength("ui_down"), 1.0 if Input.is_key_pressed(KEY_S) else 0.0) - maxf(Input.get_action_strength("ui_up"), 1.0 if Input.is_key_pressed(KEY_W) else 0.0)
	)
	if move.length_squared() > 0.0:
		_camera.position += move.normalized() * CAMERA_MOVE_SPEED * delta / _camera.zoom.x
		_camera.position.x = clampf(_camera.position.x, 30.0, 1250.0)
		_camera.position.y = clampf(_camera.position.y, 30.0, 690.0)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT:
			_dragging_camera = mouse_button.pressed
			get_viewport().set_input_as_handled()
			return
		if not mouse_button.pressed:
			return
		if mouse_button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_camera_zoom(_camera.zoom.x + CAMERA_ZOOM_STEP)
			get_viewport().set_input_as_handled()
		elif mouse_button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_camera_zoom(_camera.zoom.x - CAMERA_ZOOM_STEP)
			get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion and _dragging_camera:
		var mouse_motion := event as InputEventMouseMotion
		_camera.position -= mouse_motion.relative / _camera.zoom.x
		_camera.position.x = clampf(_camera.position.x, 30.0, 1250.0)
		_camera.position.y = clampf(_camera.position.y, 30.0, 690.0)
		get_viewport().set_input_as_handled()


func _set_camera_zoom(value: float) -> void:
	var zoom_value := clampf(value, CAMERA_MIN_ZOOM, CAMERA_MAX_ZOOM)
	_camera.zoom = Vector2.ONE * zoom_value


func _draw() -> void:
	# Fundo externo amplo para acompanhar o deslocamento e o zoom da câmera.
	draw_rect(Rect2(-900, -700, 3080, 2120), Color("#171C20"))

	# Piso de concreto em placas do atlas, com variantes limpas e recondicionadas.
	draw_rect(Rect2(32, 34, 1216, 654), Color(0, 0, 0, 0.45))
	var floor_tiles := [Rect2(110, 28, 192, 192), Rect2(390, 28, 192, 192), Rect2(670, 28, 192, 192), Rect2(950, 28, 192, 192), Rect2(1230, 28, 192, 192)]
	for row in range(6):
		for col in range(10):
			var variant := 0
			if (col * 3 + row * 5) % 11 == 0:
				variant = 1
			elif (col + row * 2) % 13 == 0:
				variant = 2
			elif (col * 2 + row) % 17 == 0:
				variant = 3
			var dest := Rect2(30 + col * 122, 30 + row * 110, 122, 110)
			draw_texture_rect_region(WAREHOUSE_ATLAS, dest, floor_tiles[variant], Color.WHITE)
	# Algumas manchas e fissuras passam por cima das placas como desgaste de uso.
	_draw_repair_patch(Rect2(270, 255, 76, 31), Color("#707775", 0.42))
	_draw_repair_patch(Rect2(850, 430, 92, 25), Color("#6C706C", 0.40))
	_draw_crack(Vector2(792, 190), [Vector2(10, 8), Vector2(6, 19), Vector2(17, 27), Vector2(21, 39)])
	_draw_crack(Vector2(925, 612), [Vector2(9, 4), Vector2(16, 15), Vector2(29, 18), Vector2(35, 29)])

	# Faixas de circulacao (tracejado amarelo)
	_draw_dashed_line(Vector2(55, 245), Vector2(1085, 245), Color("#D9A62E", 0.55))
	_draw_dashed_line(Vector2(55, 478), Vector2(1085, 478), Color("#D9A62E", 0.35))
	_draw_dashed_line(Vector2(462, 80), Vector2(462, 660), Color(1, 1, 1, 0.16))

	# Limites externos
	draw_rect(Rect2(30, 30, 1220, 660), Color("#252C2D"), false, 9.0)
	draw_rect(Rect2(30, 30, 1220, 660), WALL_COLOR, false, 5.0)
	draw_rect(Rect2(35, 35, 1210, 650), Color("#C3B9A0", 0.22), false, 1.0)
	_draw_wall_repairs()
	_draw_repaired_windows()
	_draw_atlas_walls()

	# DOCA DE DESCARGA (com faixa de perigo na base)
	draw_area(Rect2(60, 65, 130, 100), Color("#1E2226"), "DOCA", "DESCARGA")
	_draw_hazard_stripes(Rect2(60, 148, 130, 17))

	# QUATRO AREAS DE STAGE-IN, UMA VAGA DE PALETE EM CADA
	draw_area(Rect2(60, 165, 155, 64), Color("#6E7478"), "", "")
	_draw_text("STAGE-IN FLOW HACK", Vector2(65, 177), 10, Color.WHITE)
	draw_area(Rect2(65, 180, 70, 44), Color("#858C90"), "AREA 1", "1 PALETE")
	draw_area(Rect2(140, 180, 70, 44), Color("#858C90"), "AREA 2", "1 PALETE")

	# FLOW HACKS E RECEBIMENTO
	# Os recebimentos levam os pacotes direto dos flow hacks para a esteira.
	_draw_belt(Rect2(240, 335, 595, 46))
	_draw_text("9", Vector2(315, 364), 15, Color.WHITE)
	# Consoles de triagem e impressoras metálicas em vista superior.
	draw_texture_rect_region(WAREHOUSE_ATLAS, Rect2(122, 236, 98, 58), Rect2(680, 738, 530, 260), Color.WHITE)
	draw_texture_rect_region(WAREHOUSE_ATLAS, Rect2(122, 350, 98, 58), Rect2(680, 738, 530, 260), Color.WHITE)
	_draw_text("5", Vector2(165, 274), 13, Color.WHITE)
	_draw_text("6", Vector2(165, 388), 13, Color.WHITE)
	draw_texture_rect_region(WAREHOUSE_ATLAS, Rect2(195, 294, 50, 42), Rect2(280, 770, 192, 216), Color.WHITE)
	draw_texture_rect_region(WAREHOUSE_ATLAS, Rect2(195, 338, 50, 42), Rect2(280, 770, 192, 216), Color.WHITE)
	_draw_text("A01", Vector2(115, 331), 12, Color.WHITE)
	_draw_text("A02", Vector2(115, 365), 12, Color.WHITE)
	_draw_text("FLOW HACK", Vector2(122, 232), 9, Color.WHITE)
	_draw_text("FLOW HACK", Vector2(122, 346), 9, Color.WHITE)

	# Areas 3 e 4 ficam abaixo do flow hack 6.
	draw_area(Rect2(65, 425, 70, 48), Color("#858C90"), "AREA 3", "1 PALETE")
	draw_area(Rect2(140, 425, 70, 48), Color("#858C90"), "AREA 4", "1 PALETE")

	# TRES STAGE-INS DE PESCA
	draw_area(Rect2(330, 405, 95, 50), Color("#626D76"), "STAGE PESCA A", "CAPACIDADE: 10")
	draw_area(Rect2(520, 405, 95, 50), Color("#626D76"), "STAGE PESCA B", "CAPACIDADE: 10")
	draw_area(Rect2(710, 405, 95, 50), Color("#626D76"), "STAGE PESCA C", "CAPACIDADE: 10")

	# GAIOLAS DE SEPARACAO
	draw_route_cages(190, 520, "A")
	draw_route_cages(395, 520, "B")
	draw_route_cages(600, 520, "C")

	# MESA DE ROLETES DO GOLEIRO
	var berenice_rect := Rect2(835, 322, 120, 64)
	draw_area(berenice_rect, Color("#52616B"), "BERENICE DO", "GOLEIRO")
	for roller_y in [343.0, 356.0, 369.0]:
		draw_line(Vector2(843, roller_y), Vector2(947, roller_y), Color("#B9C5C8", 0.8), 3.0)
		draw_line(Vector2(843, roller_y + 3), Vector2(947, roller_y + 3), Color("#1F292D", 0.9), 1.0)

	# GAIOLAS ILIMITADAS DO GOLEIRO, UMA POR PREFIXO DE ROTA
	for index in range(3):
		var route_letter: String = ["A", "B", "C"][index]
		draw_area(Rect2(1015, 295 + index * 105, 85, 75), Color("#236E69"), "GAIOLA " + route_letter, "SEM LIMITE")

	# ESTACIONAMENTO DE EXPEDICAO (vagas)
	draw_area(Rect2(1120, 90, 105, 490), Color("#E79AB8"), "EXPEDICAO", "")
	for i in range(5):
		var y := 150.0 + i * 86.0
		draw_line(Vector2(1132, y), Vector2(1213, y), Color(1, 1, 1, 0.35), 2.0)


func _draw_text(text: String, pos: Vector2, size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	draw_string(font, pos + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.45))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw_repair_patch(rect: Rect2, color: Color) -> void:
	# Concreto de tonalidade diferente, com juntas e marcas de fixacao.
	draw_rect(Rect2(rect.position + Vector2(2, 2), rect.size), Color("#171B1B", 0.24))
	draw_rect(rect, color)
	draw_rect(rect, Color("#B5AA8D", 0.28), false, 1.0)
	var seam_x := rect.position.x + rect.size.x * 0.52
	draw_line(Vector2(seam_x, rect.position.y + 2), Vector2(seam_x, rect.end.y - 2), Color("#303635", 0.34), 1.0)
	for bolt in [Vector2(5, 5), Vector2(rect.size.x - 5, 5), Vector2(5, rect.size.y - 5), Vector2(rect.size.x - 5, rect.size.y - 5)]:
		draw_circle(rect.position + bolt, 1.4, Color("#C1B694", 0.64))


func _draw_crack(origin: Vector2, offsets: Array) -> void:
	var previous := origin
	for offset_value: Vector2 in offsets:
		var next_point: Vector2 = origin + offset_value
		draw_line(previous, next_point, Color("#262C2B", 0.72), 2.0)
		draw_line(previous + Vector2(0, 1), next_point + Vector2(0, 1), Color("#A9A18C", 0.35), 1.0)
		previous = next_point


func _draw_atlas_walls() -> void:
	# Parede de metal civil recuperado; alterna painel cego, vidro e chapa remendada.
	var wall_sources := [
		Rect2(58, 263, 282, 194), Rect2(376, 263, 282, 194),
		Rect2(694, 263, 282, 194), Rect2(1013, 263, 282, 194)
	]
	for index in range(8):
		var source: Rect2 = wall_sources[index % wall_sources.size()]
		var dest := Rect2(30 + index * 152, 30, 152, 45)
		draw_texture_rect_region(WAREHOUSE_ATLAS, dest, source, Color.WHITE)


func _draw_wall_repairs() -> void:
	# Chapas repintadas e rebites mostram reparos estruturais sem criar volume falso.
	for plate in [Rect2(318, 27, 74, 8), Rect2(765, 685, 96, 8), Rect2(25, 286, 9, 58), Rect2(1246, 475, 9, 72)]:
		draw_rect(Rect2(plate.position + Vector2(1, 2), plate.size), Color("#111617", 0.45))
		draw_rect(plate, Color("#627875"))
		draw_rect(plate, Color("#A9B6A8", 0.68), false, 1.0)
		if plate.size.x > plate.size.y:
			draw_circle(plate.position + Vector2(5, plate.size.y * 0.5), 1.5, Color("#D1B878"))
			draw_circle(plate.position + Vector2(plate.size.x - 5, plate.size.y * 0.5), 1.5, Color("#D1B878"))
		else:
			draw_circle(plate.position + Vector2(plate.size.x * 0.5, 5), 1.5, Color("#D1B878"))
			draw_circle(plate.position + Vector2(plate.size.x * 0.5, plate.size.y - 5), 1.5, Color("#D1B878"))


func _draw_repaired_windows() -> void:
	# Vidraças superiores com caixilhos recuperados e alguns painéis substituidos.
	for window_x in [480.0, 548.0, 616.0, 684.0]:
		var frame := Rect2(window_x, 35, 52, 14)
		draw_rect(frame, Color("#202A2C"))
		draw_rect(Rect2(frame.position + Vector2(3, 3), frame.size - Vector2(6, 6)), Color("#526C70"))
		draw_rect(Rect2(frame.position + Vector2(3, 3), Vector2(20, frame.size.y - 6)), Color("#82A9A5", 0.48))
		draw_line(Vector2(window_x + 26, 38), Vector2(window_x + 26, 46), Color("#C3B994", 0.8), 1.0)
		draw_rect(frame, Color("#A7B1A5", 0.72), false, 1.0)
	# Um painel opaco e parafusado marca uma substituicao provisoria.
	draw_rect(Rect2(684, 38, 20, 8), Color("#A47748"))
	draw_line(Vector2(686, 39), Vector2(702, 45), Color("#4B4540"), 1.0)


func _draw_dashed_line(from: Vector2, to: Vector2, color: Color) -> void:
	var dir := (to - from)
	var length := dir.length()
	if length <= 0.0:
		return
	dir = dir / length
	var step := 18.0
	var t := 0.0
	while t < length:
		var end_t: float = minf(t + 10.0, length)
		draw_line(from + dir * t, from + dir * end_t, color, 2.0)
		t += step


func _draw_hazard_stripes(rect: Rect2) -> void:
	draw_rect(rect, Color("#E3B51F"))
	for i in range(-1, int(rect.size.x / 14.0) + 2):
		var x := rect.position.x + float(i) * 14.0
		draw_line(Vector2(x, rect.end.y), Vector2(x + 10.0, rect.position.y), Color("#17191B"), 5.0)
	draw_rect(rect, Color(0, 0, 0, 0.18), false, 1.0)


func _draw_slot_grid(rect: Rect2, cols: int, rows: int) -> void:
	var cell := Vector2(rect.size.x / float(cols), rect.size.y / float(rows))
	for c in range(cols + 1):
		draw_line(rect.position + Vector2(cell.x * c, 0), rect.position + Vector2(cell.x * c, rect.size.y), Color(1, 1, 1, 0.14), 1.0)
	for r in range(rows + 1):
		draw_line(rect.position + Vector2(0, cell.y * r), rect.position + Vector2(rect.size.x, cell.y * r), Color(1, 1, 1, 0.14), 1.0)


func _draw_belt(rect: Rect2) -> void:
	# Modulo industrial do atlas, com destaque animado para indicar movimento.
	var belt_source := Rect2(112, 533, 472, 151)
	var belt_dest := Rect2(rect.position.x, rect.position.y - 16, rect.size.x, rect.size.y + 32)
	draw_rect(Rect2(belt_dest.position + Vector2(4, 6), belt_dest.size), Color(0, 0, 0, 0.42))
	draw_texture_rect_region(WAREHOUSE_ATLAS, belt_dest, belt_source, Color.WHITE)
	# Chevrons animados no sentido do fluxo
	var offset := fposmod(_time * 55.0, 36.0)
	var cx := rect.position.x + 14.0 - offset
	while cx < rect.end.x - 6.0:
		var cy := rect.position.y + rect.size.y * 0.5
		draw_line(Vector2(cx, cy - 8), Vector2(cx + 8, cy), Color(1, 1, 1, 0.38), 2.0)
		draw_line(Vector2(cx + 8, cy), Vector2(cx, cy + 8), Color(1, 1, 1, 0.38), 2.0)
		cx += 36.0
	_draw_text("ESTEIRA", rect.position + Vector2(8, -6), 11, Color(1, 1, 1, 0.75))


func draw_area(rect: Rect2, color: Color, title: String, subtitle: String) -> void:
	# Volume baixo de equipamento, pintura gasta e pontos de fixacao.
	var depth := 5.0
	draw_rect(Rect2(rect.position + Vector2(4, 7), rect.size), Color("#111617", 0.42))
	draw_colored_polygon(PackedVector2Array([
		rect.position + Vector2(0, rect.size.y), rect.end,
		rect.end + Vector2(0, depth), rect.position + Vector2(0, rect.size.y + depth)
	]), color.darkened(0.34))
	draw_colored_polygon(PackedVector2Array([
		rect.position + Vector2(rect.size.x, 0), rect.end,
		rect.end + Vector2(0, depth), rect.position + Vector2(rect.size.x, depth)
	]), color.darkened(0.48))
	draw_rect(rect, color)
	draw_rect(Rect2(rect.position + Vector2(3, 3), rect.size - Vector2(6, 6)), Color("#D9D3B8", 0.07), false, 1.0)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 3)), Color("#E2D7B5", 0.20))
	draw_rect(Rect2(rect.position + Vector2(0, rect.size.y - 3), Vector2(rect.size.x, 3)), Color("#151B1B", 0.30))
	draw_rect(rect, Color("#D5D8CC", 0.72), false, 2.0)
	if rect.size.x > 55 and rect.size.y > 35:
		for bolt_x in [rect.position.x + 6, rect.end.x - 6]:
			draw_circle(Vector2(bolt_x, rect.position.y + 6), 1.5, Color("#D1B878", 0.8))

	var title_size := 10 if title.length() > 10 else 13
	_draw_text(title, rect.position + Vector2(7, 22), title_size, Color.WHITE)
	if subtitle != "":
		_draw_text(subtitle, rect.position + Vector2(7, 38), 11, Color(1, 1, 1, 0.82))


func draw_route_cages(x: float, y: float, route: String) -> void:
	_draw_text("ROTA " + route, Vector2(x, y - 10), 15, Color(1, 1, 1, 0.9))
	for row in range(2):
		for col in range(3):
			var cage_x := x + col * 48.0
			var cage_y := y + row * 65.0
			var rect := Rect2(cage_x, cage_y, 42, 55)
			draw_rect(Rect2(rect.position + Vector2(3, 4), rect.size), Color(0, 0, 0, 0.35))
			draw_texture_rect_region(WAREHOUSE_ATLAS, rect, Rect2(1203, 526, 187, 169), Color.WHITE)
			var label := route + str(row * 3 + col + 1)
			var font := ThemeDB.fallback_font
			var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			var pill := Rect2(cage_x + (42.0 - w - 8.0) * 0.5, cage_y + 38, w + 8.0, 15)
			draw_rect(pill, Color(0, 0, 0, 0.35))
			draw_string(font, pill.position + Vector2(4, 12), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

