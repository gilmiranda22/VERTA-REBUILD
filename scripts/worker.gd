class_name VertaWorker
extends CharacterBody2D

@export var walk_speed := 92.0
@export var character_model: WorkerCharacterModel

var role_name := "FUNCIONARIO"
var uniform_color := Color("#236B78")
var using_pallet_jack := false
var _destination := Vector2.ZERO
var _walking := false
var _carrying_item := false
var _facing := 0 # frente, costas, esquerda, direita
var _action := "idle"
var _frame := 0
var _anim_clock := 0.0
var _action_token := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func configure(new_role: String, new_color: Color, pallet_jack: bool = false, model: WorkerCharacterModel = null) -> void:
	role_name = new_role
	uniform_color = new_color
	using_pallet_jack = pallet_jack
	character_model = model
	queue_redraw()


func walk_path(points: PackedVector2Array) -> void:
	for point in points:
		_destination = point
		if global_position.distance_to(point) <= 2.0:
			continue
		_walking = true
		_set_action("walk" if not _carrying_item else "carry_walk")
		while _walking:
			await get_tree().physics_frame


func carry(item: Node2D, local_offset: Vector2 = Vector2(24, -5)) -> void:
	item.reparent(self, true)
	item.position = local_offset
	_carrying_item = true
	if not _walking:
		_set_action("idle_carry")


func drop(item: Node2D, new_parent: Node2D, target: Vector2) -> void:
	item.reparent(new_parent, true)
	item.global_position = target
	_carrying_item = false
	if not _walking and not _action.begins_with("scan"):
		_set_action("idle")


func play_action(action_name: String, duration: float = 0.65) -> void:
	_action_token += 1
	var current_token := _action_token
	_set_action(action_name)
	await get_tree().create_timer(duration).timeout
	if current_token == _action_token and not _walking:
		_set_action("idle_carry" if _carrying_item else "idle")


func set_pallet_jack(active: bool) -> void:
	using_pallet_jack = active
	queue_redraw()


func set_facing(direction: Vector2) -> void:
	if absf(direction.x) > absf(direction.y):
		_facing = 2 if direction.x < 0.0 else 3
	else:
		_facing = 1 if direction.y < 0.0 else 0
	queue_redraw()


func _set_action(action_name: String) -> void:
	_action = action_name
	_frame = 0
	_anim_clock = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	_anim_clock += delta
	var frame_time := 0.10 if _walking else 0.18
	if _action.begins_with("scan"):
		frame_time = 0.09
	if _anim_clock >= frame_time:
		_anim_clock = 0.0
		_frame += 1
		queue_redraw()


func _physics_process(_delta: float) -> void:
	if not _walking:
		velocity = Vector2.ZERO
		return

	var offset := _destination - global_position
	if offset.length() <= 3.0:
		global_position = _destination
		velocity = Vector2.ZERO
		_walking = false
		_set_action("idle_carry" if _carrying_item else "idle")
		return

	if absf(offset.x) > absf(offset.y):
		_facing = 2 if offset.x < 0.0 else 3
	else:
		_facing = 1 if offset.y < 0.0 else 0
	velocity = offset.normalized() * walk_speed
	move_and_slide()
	queue_redraw()


func _draw() -> void:
	if character_model != null and character_model.sprite_sheet != null:
		_draw_sprite_character()
	else:
		_draw_legacy_character()


func _draw_sprite_character() -> void:
	var font := ThemeDB.fallback_font
	var label_w := font.get_string_size(role_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var pill := Rect2(-label_w * 0.5 - 4.0, -61.0, label_w + 8.0, 12.0)
	draw_rect(pill, Color(0, 0, 0, 0.68))
	draw_rect(pill, Color("#B8C7C4", 0.52), false, 1.0)
	draw_string(font, pill.position + Vector2(4, 9), role_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)

	var row := WorkerCharacterModel.ROW_IDLE
	var frame_count := 4
	var frame_index := _frame
	match _action:
		"walk":
			row = WorkerCharacterModel.ROW_WALK
			frame_count = 8
			if _facing < 2:
				row = WorkerCharacterModel.ROW_DIRECTIONAL
				frame_count = 12
				frame_index = _facing * 3 + posmod(_frame, 3)
		"carry_walk":
			row = WorkerCharacterModel.ROW_CARRY_WALK
			frame_count = 8
			if _facing < 2:
				row = WorkerCharacterModel.ROW_DIRECTIONAL_CARRY
				frame_count = 12
				frame_index = _facing * 3 + posmod(_frame, 3)
		"scan_package":
			row = WorkerCharacterModel.ROW_SCAN_PACKAGE
			frame_count = 6
		"scan_cage":
			row = WorkerCharacterModel.ROW_SCAN_CAGE
			frame_count = 6
		"idle_carry":
			row = WorkerCharacterModel.ROW_IDLE_CARRY
			frame_count = 4
		"idle":
			row = WorkerCharacterModel.ROW_IDLE
			frame_count = 4
	if _facing < 2 and (_action == "idle" or _action == "idle_carry"):
		row = WorkerCharacterModel.ROW_DIRECTIONAL if _action == "idle" else WorkerCharacterModel.ROW_DIRECTIONAL_CARRY
		frame_count = 12
		frame_index = _facing * 3 + posmod(_frame, 3)

	frame_index = posmod(frame_index, frame_count)
	var source := character_model.frame_rect(row, frame_index)
	var dest := Rect2(-18, -50, 36, 54)
	if _facing == 2 and row in [WorkerCharacterModel.ROW_WALK, WorkerCharacterModel.ROW_CARRY_WALK]:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
		draw_texture_rect_region(character_model.sprite_sheet, dest, source)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_texture_rect_region(character_model.sprite_sheet, dest, source)

	if using_pallet_jack:
		draw_line(Vector2(12, 1), Vector2(26, 1), Color("#D1B878"), 2.0)
		draw_circle(Vector2(15, 5), 2.2, Color("#252A2D"))
		draw_circle(Vector2(24, 5), 2.2, Color("#252A2D"))


func _draw_legacy_character() -> void:
	var font := ThemeDB.fallback_font
	var label_w := font.get_string_size(role_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var pill := Rect2(-label_w * 0.5 - 4.0, -42.0, label_w + 8.0, 12.0)
	draw_rect(pill, Color(0, 0, 0, 0.5))
	draw_rect(pill, Color(1, 1, 1, 0.25), false, 1.0)
	draw_string(font, pill.position + Vector2(4, 9), role_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
	draw_set_transform(Vector2(2, 6), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 11.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var step := 2.0 if _walking else 0.0
	var swing := sin(Time.get_ticks_msec() * 0.012) * step
	draw_line(Vector2(-4, -3), Vector2(-4 - swing, 3), Color("#232A30"), 3.5)
	draw_line(Vector2(4, -3), Vector2(4 + swing, 3), Color("#2C353D"), 3.5)
	draw_rect(Rect2(-7, -18, 14, 15), uniform_color)
	draw_rect(Rect2(-7, -18, 14, 15), Color.WHITE, false, 1.0)
	draw_rect(Rect2(-7, -11, 14, 3), Color("#E8EEF2"))
	draw_line(Vector2(-7, -15), Vector2(-12, -7), uniform_color.darkened(0.15), 3.0)
	draw_line(Vector2(7, -15), Vector2(12, -7), uniform_color.darkened(0.15), 3.0)
	draw_circle(Vector2(0, -24), 6.0, Color("#E8B98A"))
	draw_arc(Vector2(0, -24), 6.0, PI, TAU, 12, uniform_color.darkened(0.25), 3.0)
