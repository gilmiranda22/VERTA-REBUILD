
extends Node2D

# SORTLINE - Planta operacional do nivel 1

const FLOOR_COLOR = Color("#252B30")
const WALL_COLOR = Color("#68737B")

func _draw():

	# Piso do galpao
	draw_rect(
		Rect2(30, 30, 1220, 660),
		FLOOR_COLOR
	)

	# Limites externos
	draw_rect(
		Rect2(30, 30, 1220, 660),
		WALL_COLOR,
		false,
		5
	)

	# DOCA DE DESCARGA
	draw_area(
		Rect2(60, 100, 130, 125),
		Color("#17191B"),
		"DOCA",
		"DESCARGA"
	)

	# STAGE IN DE PALETES
	draw_area(
		Rect2(230, 85, 210, 140),
		Color("#696D70"),
		"STAGE-IN PALETES",
		"CAPACIDADE: 8"
	)

	# FLOW HACKS E IMPRESSORAS
	draw_area(
		Rect2(65, 265, 85, 42),
		Color("#85001C"),
		"FLOW HACK A",
		""
	)
	draw_area(
		Rect2(65, 315, 85, 42),
		Color("#85001C"),
		"FLOW HACK B",
		""
	)
	draw_area(
		Rect2(160, 265, 65, 42),
		Color("#4F83A0"),
		"IMPRESSORA A",
		""
	)
	draw_area(
		Rect2(160, 315, 65, 42),
		Color("#4F83A0"),
		"IMPRESSORA B",
		""
	)
	draw_area(
		Rect2(65, 385, 160, 72),
		Color("#66467D"),
		"AREA DE INDUCAO",
		"DESCOMPACTAR PALETES"
	)

	# ESTEIRA TRANSPORTADORA
	draw_area(
		Rect2(240, 335, 595, 46),
		Color("#ED1C24"),
		"ESTEIRA",
		""
	)

	# TRES STAGE-INS DE PESCA, UM AO LADO DE CADA PESCADOR
	draw_area(Rect2(330, 405, 95, 50), Color("#565F67"), "STAGE PESCA A", "CAPACIDADE: 10")
	draw_area(Rect2(520, 405, 95, 50), Color("#565F67"), "STAGE PESCA B", "CAPACIDADE: 10")
	draw_area(Rect2(710, 405, 95, 50), Color("#565F67"), "STAGE PESCA C", "CAPACIDADE: 10")

	# GAIOLAS DE SEPARACAO
	draw_route_cages(190, 500, "A")
	draw_route_cages(395, 500, "B")
	draw_route_cages(600, 500, "C")

	# GOLEIRO
	draw_area(
		Rect2(855, 300, 105, 75),
		Color("#20AD50"),
		"GOLEIRO",
		""
	)

	# GAIOLAS DO GOLEIRO
	for i in range(3):
		draw_area(
			Rect2(990, 295 + i * 105, 85, 75),
			Color("#0799D0"),
			"SAIDA",
			str(i + 1)
		)

	# ESTACIONAMENTO DE EXPEDICAO
	draw_area(
		Rect2(1100, 90, 125, 490),
		Color("#F5A6C5"),
		"EXPEDICAO",
		""
	)

	# Identificacao do projeto
	draw_string(
		ThemeDB.fallback_font,
		Vector2(55, 65),
		"SORTLINE - SERVICE CENTER",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		22,
		Color.WHITE
	)


func draw_area(rect: Rect2, color: Color, title: String, subtitle: String):

	draw_rect(rect, color)
	var title_size = 10 if title.length() > 10 else 13

	draw_rect(
		rect,
		Color.WHITE,
		false,
		2
	)

	draw_string(
		ThemeDB.fallback_font,
		rect.position + Vector2(6, 23),
		title,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		title_size,
		Color.WHITE
	)

	if subtitle != "":
		draw_string(
			ThemeDB.fallback_font,
			rect.position + Vector2(6, 39),
			subtitle,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			11,
			Color.WHITE
		)


func draw_route_cages(x: float, y: float, route: String):

	# Seis gaiolas por rota: 3 colunas e 2 fileiras

	for row in range(2):
		for col in range(3):

			var cage_x = x + col * 48
			var cage_y = y + row * 65

			draw_rect(
				Rect2(cage_x, cage_y, 42, 55),
				Color("#F58220")
			)

			draw_rect(
				Rect2(cage_x, cage_y, 42, 55),
				Color.WHITE,
				false,
				2
			)

			draw_string(
				ThemeDB.fallback_font,
				Vector2(cage_x + 13, cage_y + 33),
				route + str(row * 3 + col + 1),
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				14,
				Color.WHITE
			)

	draw_string(
		ThemeDB.fallback_font,
		Vector2(x, y - 12),
		"ROTA " + route,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		16,
		Color.WHITE
	)

