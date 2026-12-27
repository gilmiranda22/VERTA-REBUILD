extends CanvasLayer

# HUD da simulacao: estatisticas ao vivo + controles de pausa/velocidade/reinicio.
# Fica em PROCESS_MODE_ALWAYS para funcionar com o jogo pausado.

const PANEL_BG := Color(0.06, 0.08, 0.10, 0.90)
const PANEL_EDGE := Color(1, 1, 1, 0.16)
const ACCENT := Color("#2F80ED")
const TEXT_MAIN := Color("#F2F5F7")
const TEXT_DIM := Color("#9FB0BC")
const SPEED_VALUES := [1.0, 2.0, 4.0]
const ROUTE_CHART_SCRIPT := preload("res://scripts/route_chart.gd")
const PACKAGE_STATUS_CHART_SCRIPT := preload("res://scripts/package_status_chart.gd")
const SAMPLE_INTERVAL := 1.0   # s da simulacao entre amostras de throughput
const RATE_WINDOW := 60.0      # s de simulacao da janela da taxa (pacotes/min)

var _ops: Node = null
var _poll := 0.0
var _paused := false
var _speed_index := 0

var _status_label: Label
var _time_value: Label
var _pallets_value: Label
var _pallets_bar: ProgressBar
var _cages_value: Label
var _belt_value: Label
var _fishing_value: Label
var _keeper_value: Label
var _pause_button: Button
var _speed_buttons: Array[Button] = []
var _legend_panel: PanelContainer
var _cage_chips: Dictionary = {}
var _chart_panel: PanelContainer
var _chart = null
var _package_monitor: PanelContainer
var _package_status_chart: PackageStatusChart
var _package_status_count_labels: Dictionary = {}
var _package_status_list_labels: Dictionary = {}
var _package_chart_mode := "pizza"
var _package_pie_button: Button
var _package_columns_button: Button
var _samples: Array = []  # [{t: float, counts: Dictionary}]
var _last_sample_t := -999.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Garante estado limpo caso a cena seja recarregada apos pausa/velocidade.
	get_tree().paused = false
	Engine.time_scale = 1.0
	_ops = get_node_or_null("../Operations")
	_build_top_bar()
	_build_chart_panel()
	_build_legend()
	_build_cage_strip()
	_build_package_monitor()
	_refresh(true)


func _process(delta: float) -> void:
	_poll += delta
	if _poll >= 0.12:
		_poll = 0.0
		_refresh(false)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		match key.keycode:
			KEY_SPACE:
				_toggle_pause()
				get_viewport().set_input_as_handled()
			KEY_1:
				_set_speed(0)
			KEY_2:
				_set_speed(1)
			KEY_3:
				_set_speed(2)
			KEY_R:
				_restart()
			KEY_L:
				_legend_panel.visible = not _legend_panel.visible
			KEY_G:
				_toggle_chart_panel()
			KEY_TAB:
				_toggle_package_monitor()
				get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- construcao

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = PANEL_EDGE
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func _make_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.4))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	return label


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 13)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(1, 1, 1, 0.10)
	normal.border_color = Color(1, 1, 1, 0.22)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 5
	normal.content_margin_bottom = 5
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1, 1, 1, 0.20)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = ACCENT
	pressed.border_color = ACCENT.lightened(0.2)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", TEXT_MAIN)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	return button


func _stat_box(caption: String) -> Label:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var cap := _make_label(caption, 9, TEXT_DIM)
	var val := _make_label("--", 16, TEXT_MAIN)
	box.add_child(cap)
	box.add_child(val)
	return val


func _separator() -> VSeparator:
	var sep := VSeparator.new()
	var line := StyleBoxLine.new()
	line.color = Color(1, 1, 1, 0.14)
	line.thickness = 1
	sep.add_theme_stylebox_override("separator", line)
	return sep


func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _panel_style())
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 8
	bar.offset_right = -8
	bar.offset_top = 8
	bar.offset_bottom = 58
	add_child(bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	bar.add_child(row)

	# Titulo + status
	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 0)
	var title := _make_label("VERTA: REBUILD", 17, TEXT_MAIN)
	_status_label = _make_label("● EM OPERAÇÃO", 11, Color("#3DDC84"))
	title_box.add_child(title)
	title_box.add_child(_status_label)
	row.add_child(title_box)
	row.add_child(_separator())

	_time_value = _stat_box("TEMPO")
	row.add_child(_time_value.get_parent())

	var pallet_box := VBoxContainer.new()
	pallet_box.add_theme_constant_override("separation", 2)
	pallet_box.add_child(_make_label("PALETES PROCESSADOS", 9, TEXT_DIM))
	_pallets_value = _make_label("--", 15, TEXT_MAIN)
	pallet_box.add_child(_pallets_value)
	_pallets_bar = ProgressBar.new()
	_pallets_bar.min_value = 0
	_pallets_bar.max_value = 10
	_pallets_bar.value = 0
	_pallets_bar.show_percentage = false
	_pallets_bar.custom_minimum_size = Vector2(120, 8)
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(1, 1, 1, 0.12)
	bar_bg.set_corner_radius_all(4)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = ACCENT
	bar_fill.set_corner_radius_all(4)
	_pallets_bar.add_theme_stylebox_override("background", bar_bg)
	_pallets_bar.add_theme_stylebox_override("fill", bar_fill)
	pallet_box.add_child(_pallets_bar)
	row.add_child(pallet_box)
	row.add_child(_separator())

	_cages_value = _stat_box("PACOTES → GAIOLAS")
	row.add_child(_cages_value.get_parent())
	_belt_value = _stat_box("NA ESTEIRA")
	row.add_child(_belt_value.get_parent())
	_fishing_value = _stat_box("EM PESCA")
	row.add_child(_fishing_value.get_parent())
	_keeper_value = _stat_box("NA BERENICE")
	row.add_child(_keeper_value.get_parent())

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	# Controles
	_pause_button = _make_button("❚❚ Pausar")
	_pause_button.tooltip_text = "Pausar/continuar (Espaço)"
	_pause_button.pressed.connect(_toggle_pause)
	row.add_child(_pause_button)

	var speed_group := ButtonGroup.new()
	for i in range(SPEED_VALUES.size()):
		var b := _make_button("%dx" % int(SPEED_VALUES[i]))
		b.toggle_mode = true
		b.button_group = speed_group
		b.tooltip_text = "Velocidade %dx (%d)" % [int(SPEED_VALUES[i]), i + 1]
		b.pressed.connect(_set_speed.bind(i))
		_speed_buttons.append(b)
		row.add_child(b)
	_speed_buttons[0].button_pressed = true

	var restart_button := _make_button("⟳ Reiniciar")
	restart_button.tooltip_text = "Reiniciar simulação (R)"
	restart_button.pressed.connect(_restart)
	row.add_child(restart_button)

	var chart_button := _make_button("Gráficos")
	chart_button.tooltip_text = "Mostrar/ocultar throughput por rota (G)"
	chart_button.pressed.connect(_toggle_chart_panel)
	row.add_child(chart_button)

	var legend_button := _make_button("Legenda")
	legend_button.tooltip_text = "Mostrar/ocultar legenda (L)"
	legend_button.pressed.connect(func() -> void: _legend_panel.visible = not _legend_panel.visible)
	row.add_child(legend_button)


func _build_chart_panel() -> void:
	_chart_panel = PanelContainer.new()
	_chart_panel.add_theme_stylebox_override("panel", _panel_style())
	# Area livre do galpao, entre o stage-in de paletes e a expedicao.
	_chart_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_chart_panel.offset_left = 462
	_chart_panel.offset_top = 66
	_chart_panel.offset_right = 1092
	_chart_panel.offset_bottom = 272
	add_child(_chart_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	_chart_panel.add_child(box)
	box.add_child(_make_label("THROUGHPUT POR ROTA — pacotes/min (últimos 60s de simulação)", 11, TEXT_DIM))
	_chart = ROUTE_CHART_SCRIPT.new()
	_chart.custom_minimum_size = Vector2(0, 150)
	_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_chart)


func _toggle_chart_panel() -> void:
	if _chart_panel != null:
		_chart_panel.visible = not _chart_panel.visible


func _monitor_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1B1721")
	style.border_color = Color("#F58220")
	style.set_border_width_all(3)
	style.set_corner_radius_all(7)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 12
	return style


func _build_package_monitor() -> void:
	_package_monitor = PanelContainer.new()
	_package_monitor.add_theme_stylebox_override("panel", _monitor_panel_style())
	_package_monitor.set_anchors_preset(Control.PRESET_CENTER)
	_package_monitor.offset_left = -570
	_package_monitor.offset_top = -320
	_package_monitor.offset_right = 570
	_package_monitor.offset_bottom = 320
	_package_monitor.mouse_filter = Control.MOUSE_FILTER_STOP
	_package_monitor.visible = false
	add_child(_package_monitor)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	_package_monitor.add_child(content)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	content.add_child(header)
	var title_box := VBoxContainer.new()
	title_box.add_child(_make_label("MONITOR DE SEPARAÇÃO", 20, TEXT_MAIN))
	title_box.add_child(_make_label("Pacotes agrupados pelo status atual · atualização ao vivo", 10, TEXT_DIM))
	header.add_child(title_box)
	var header_spacer := Control.new()
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(header_spacer)
	_package_pie_button = _make_button("Pizza")
	_package_pie_button.toggle_mode = true
	_package_pie_button.pressed.connect(_set_package_chart_mode.bind("pizza"))
	header.add_child(_package_pie_button)
	_package_columns_button = _make_button("Colunas")
	_package_columns_button.toggle_mode = true
	_package_columns_button.pressed.connect(_set_package_chart_mode.bind("colunas"))
	header.add_child(_package_columns_button)
	var close_button := _make_button("Fechar · TAB")
	close_button.pressed.connect(_toggle_package_monitor)
	header.add_child(close_button)
	_set_package_chart_mode("pizza")

	var chart_panel := PanelContainer.new()
	var chart_style := _panel_style()
	chart_style.border_color = Color("#704522")
	chart_panel.add_theme_stylebox_override("panel", chart_style)
	content.add_child(chart_panel)
	_package_status_chart = PACKAGE_STATUS_CHART_SCRIPT.new() as PackageStatusChart
	_package_status_chart.custom_minimum_size = Vector2(0, 172)
	_package_status_chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chart_panel.add_child(_package_status_chart)

	var groups_row := HBoxContainer.new()
	groups_row.add_theme_constant_override("separation", 10)
	groups_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(groups_row)
	var statuses := [
		[VertaPackage.STATUS_TO_STATION, Color("#F58220")],
		[VertaPackage.STATUS_TO_DISPATCH, Color("#43A5F5")],
		[VertaPackage.STATUS_IN_CART, Color("#61C554")]
	]
	for entry in statuses:
		var status: String = entry[0]
		var color: Color = entry[1]
		var card := PanelContainer.new()
		var card_style := _panel_style()
		card_style.bg_color = Color("#24212C")
		card_style.border_color = color.darkened(0.35)
		card.add_theme_stylebox_override("panel", card_style)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		groups_row.add_child(card)

		var card_content := VBoxContainer.new()
		card_content.add_theme_constant_override("separation", 6)
		card.add_child(card_content)
		var group_header := HBoxContainer.new()
		group_header.add_child(_make_label(status, 13, color))
		var count_spacer := Control.new()
		count_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		group_header.add_child(count_spacer)
		var count_label := _make_label("0", 15, TEXT_MAIN)
		group_header.add_child(count_label)
		card_content.add_child(group_header)
		var separator := HSeparator.new()
		card_content.add_child(separator)
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		card_content.add_child(scroll)
		var list_label := _make_label("Nenhum pacote", 11, TEXT_MAIN)
		list_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		scroll.add_child(list_label)
		_package_status_count_labels[status] = count_label
		_package_status_list_labels[status] = list_label


func _toggle_package_monitor() -> void:
	if _package_monitor != null:
		_package_monitor.visible = not _package_monitor.visible
		if _package_monitor.visible:
			_refresh_package_monitor()


func _set_package_chart_mode(mode: String) -> void:
	_package_chart_mode = mode
	if _package_pie_button != null:
		_package_pie_button.button_pressed = mode == "pizza"
	if _package_columns_button != null:
		_package_columns_button.button_pressed = mode == "colunas"
	if _package_status_chart != null:
		_package_status_chart.chart_mode = mode
		_package_status_chart.queue_redraw()


func _build_legend() -> void:
	_legend_panel = PanelContainer.new()
	_legend_panel.add_theme_stylebox_override("panel", _panel_style())
	_legend_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_legend_panel.offset_left = 8
	_legend_panel.offset_top = -228
	_legend_panel.offset_right = 188
	_legend_panel.offset_bottom = -44
	add_child(_legend_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	_legend_panel.add_child(box)
	box.add_child(_make_label("LEGENDA", 11, TEXT_DIM))
	var entries := [
		[Color("#1E2226"), "Doca de descarga"],
		[Color("#6E7478"), "Stage-in flow hack (4 vagas)"],
		[Color("#9A0B2A"), "Flow hacks 5 e 6"],
		[Color("#5E97B5"), "Recebimento A01/A02"],
		[Color("#C22A30"), "Esteira"],
		[Color("#626D76"), "Stage de pesca A/B/C"],
		[Color("#F58220"), "Gaiolas de rotas"],
		[Color("#26B95E"), "Goleiro"],
		[Color("#E79AB8"), "Expedição"],
	]
	for entry in entries:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		var swatch := ColorRect.new()
		swatch.color = entry[0]
		swatch.custom_minimum_size = Vector2(14, 12)
		line.add_child(swatch)
		line.add_child(_make_label(entry[1], 11, TEXT_MAIN))
		box.add_child(line)


func _build_cage_strip() -> void:
	var panel := PanelContainer.new()
	var style := _panel_style()
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 196
	panel.offset_right = -8
	panel.offset_top = -34
	panel.offset_bottom = -8
	add_child(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	row.add_child(_make_label("GAIOLAS:", 11, TEXT_DIM))
	for letter in ["A", "B", "C"]:
		for n in range(1, 7):
			var route := "%s%d" % [letter, n]
			var chip := _make_label("%s 0" % route, 11, TEXT_DIM)
			_cage_chips[route] = chip
			row.add_child(chip)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	row.add_child(_make_label("Espaço pausa · 1/2/3 vel. · R reinicia · G gráficos · L legenda", 10, TEXT_DIM))


# ------------------------------------------------------------------- acoes

func _toggle_pause() -> void:
	_paused = not _paused
	get_tree().paused = _paused
	if not _paused:
		Engine.time_scale = SPEED_VALUES[_speed_index]
	_pause_button.text = "▶ Continuar" if _paused else "❚❚ Pausar"
	_update_status(false)
	_refresh(false)


func _set_speed(index: int) -> void:
	_speed_index = clampi(index, 0, SPEED_VALUES.size() - 1)
	if not _paused:
		Engine.time_scale = SPEED_VALUES[_speed_index]
	if _speed_buttons.size() > _speed_index:
		_speed_buttons[_speed_index].button_pressed = true


func _restart() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


# ------------------------------------------------------------------- dados

func _update_status(complete: bool) -> void:
	if complete:
		_status_label.text = "✔ FLUXO CONCLUÍDO"
		_status_label.add_theme_color_override("font_color", Color("#3DDC84"))
	elif _paused:
		_status_label.text = "❚❚ PAUSADO"
		_status_label.add_theme_color_override("font_color", Color("#F5A623"))
	else:
		_status_label.text = "● EM OPERAÇÃO · %dx" % int(Engine.time_scale)
		_status_label.add_theme_color_override("font_color", Color("#3DDC84"))


func _refresh(_force: bool) -> void:
	if _ops == null or not _ops.has_method("get_stats"):
		return
	var s: Dictionary = _ops.call("get_stats")
	var elapsed := float(s.get("elapsed", 0.0))
	var minutes := int(elapsed) / 60
	var seconds := int(elapsed) % 60
	_time_value.text = "%02d:%02d" % [minutes, seconds]
	_pallets_value.text = "%d / %d" % [int(s.get("pallets_processed", 0)), int(s.get("total_pallets", 10))]
	_pallets_bar.max_value = float(int(s.get("total_pallets", 10)))
	_pallets_bar.value = float(int(s.get("pallets_processed", 0)))
	_cages_value.text = "%d / %d" % [int(s.get("packages_to_cages", 0)), int(s.get("total_packages", 200))]
	_belt_value.text = str(int(s.get("packages_on_belt", 0)))
	_fishing_value.text = str(int(s.get("packages_fishing", 0)))
	_keeper_value.text = str(int(s.get("packages_goalkeeper", 0)))

	var counts: Dictionary = s.get("cage_counts", {})
	for route in _cage_chips.keys():
		var chip: Label = _cage_chips[route]
		var count := int(counts.get(route, 0))
		chip.text = "%s %d" % [route, count]
		chip.add_theme_color_override("font_color", TEXT_MAIN if count > 0 else TEXT_DIM)

	_update_chart(elapsed, counts)
	_update_status(bool(s.get("complete", false)))
	_refresh_package_monitor()


func _refresh_package_monitor() -> void:
	if _ops == null or not _ops.has_method("get_package_status_groups"):
		return
	var groups: Dictionary = _ops.call("get_package_status_groups")
	var chart_counts := {}
	for status in _package_status_list_labels.keys():
		var packages: Array = groups.get(status, [])
		chart_counts[status] = packages.size()
		var count_label: Label = _package_status_count_labels[status]
		count_label.text = str(packages.size())
		var list_label: Label = _package_status_list_labels[status]
		if packages.is_empty():
			list_label.text = "Nenhum pacote"
		else:
			var package_lines := ""
			for package_item in packages:
				if not package_lines.is_empty():
					package_lines += "\n"
				package_lines += str(package_item)
			list_label.text = package_lines
	if _package_status_chart != null:
		_package_status_chart.set_data(chart_counts, _package_chart_mode)


func _update_chart(elapsed: float, counts: Dictionary) -> void:
	if _chart == null:
		return
	if elapsed < _last_sample_t:
		_samples.clear()
		_last_sample_t = -999.0
	if _samples.is_empty() or elapsed - _last_sample_t >= SAMPLE_INTERVAL:
		_samples.append({"t": elapsed, "counts": counts.duplicate()})
		_last_sample_t = elapsed
	while _samples.size() > 2 and float(_samples[0]["t"]) < elapsed - 120.0:
		_samples.pop_front()

	# Taxa (pacotes/min) por rota sobre a janela movel.
	var base: Dictionary = _samples[0]
	for sample in _samples:
		if float(sample["t"]) <= elapsed - RATE_WINDOW:
			base = sample
	var delta_t := elapsed - float(base["t"])
	var base_counts: Dictionary = base["counts"]
	var rates := {}
	for route in counts.keys():
		var delta := int(counts[route]) - int(base_counts.get(route, 0))
		rates[route] = float(delta) * 60.0 / delta_t if delta_t >= 5.0 else 0.0

	# Serie historica acumulada por letra de rota.
	var series := {"A": PackedVector2Array(), "B": PackedVector2Array(), "C": PackedVector2Array()}
	for sample in _samples:
		var totals := {"A": 0, "B": 0, "C": 0}
		for route in sample["counts"].keys():
			totals[route.substr(0, 1)] = int(totals[route.substr(0, 1)]) + int(sample["counts"][route])
		for letter in totals.keys():
			series[letter].append(Vector2(float(sample["t"]), float(totals[letter])))

	_chart.set_data(counts, rates, series, elapsed)

