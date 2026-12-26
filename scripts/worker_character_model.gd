class_name WorkerCharacterModel
extends Resource

@export var model_id := ""
@export var display_name := ""
@export var sprite_sheet: Texture2D
@export var cell_size := Vector2i(72, 104)

# Cada linha do atlas contém uma animação. As duas linhas direcionais têm
# quatro grupos de três poses, um grupo para cada orientação.
const ROW_WALK := 0
const ROW_CARRY_WALK := 1
const ROW_SCAN_PACKAGE := 2
const ROW_SCAN_CAGE := 3
const ROW_IDLE := 4
const ROW_IDLE_CARRY := 5
const ROW_DIRECTIONAL := 6
const ROW_DIRECTIONAL_CARRY := 7


func frame_rect(row: int, frame: int) -> Rect2:
	return Rect2(frame * cell_size.x, row * cell_size.y, cell_size.x, cell_size.y)
