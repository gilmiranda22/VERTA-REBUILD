class_name VertaWorker
extends CharacterBody2D

@export var walk_speed := 92.0

var role_name := "FUNCIONARIO"
var uniform_color := Color("#236B78")
var using_pallet_jack := false
var _destination := Vector2.ZERO
var _walking := false

func configure(new_role: String, new_color: Color, pallet_jack: bool = false) -> void:
	role_name = new_role
	uniform_color = new_color
	using_pallet_jack = pallet_jack
	queue_redraw()

func walk_path(points: PackedVector2Array) -> void:
	for point in points:
		_destination = point
		if global_position.distance_to(point) <= 2.0:
			continue
		_walking = true
		while _walking:
			await get_tree().physics_frame

func carry(item: Node2D, local_offset: Vector2 = Vector2(24, -5)) -> void:
	item.reparent(self, true)
	item.position = local_offset

func drop(item: Node2D, new_parent: Node2D, target: Vector2) -> void:
	item.reparent(new_parent, true)
	item.global_position = target

func set_pallet_jack(active: bool) -> void:
	using_pallet_jack = active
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
		return

	velocity = offset.normalized() * walk_speed
	move_and_slide()

func _draw() -> void:
	if using_pallet_jack:
		draw_line(Vector2(18, -5), Vector2(27, -5), Color("#D7DDE0"), 2.0)
		draw_line(Vector2(27, -5), Vector2(27, 3), Color("#D7DDE0"), 2.0)
		draw_circle(Vector2(20, 5), 3.0, Color("#252A2D"))
		draw_circle(Vector2(29, 5), 3.0, Color("#252A2D"))

	draw_circle(Vector2(0, -24), 6.0, Color("#E8B98A"))
	draw_rect(Rect2(-7, -18, 14, 15), uniform_color)
	draw_rect(Rect2(-7, -18, 14, 15), Color.WHITE, false, 1.0)
	draw_line(Vector2(-4, -3), Vector2(-5, 0), Color("#20252A"), 3.0)
	draw_line(Vector2(4, -3), Vector2(5, 0), Color("#20252A"), 3.0)
	draw_line(Vector2(-7, -14), Vector2(-12, -8), Color("#E8B98A"), 3.0)
	draw_line(Vector2(7, -14), Vector2(12, -8), Color("#E8B98A"), 3.0)
	draw_string(ThemeDB.fallback_font, Vector2(-30, -34), role_name, HORIZONTAL_ALIGNMENT_LEFT, 80, 8, Color.WHITE)

