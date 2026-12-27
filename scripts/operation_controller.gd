extends Node2D

const WORKER_SCENE := preload("res://scenes/worker.tscn")
const PACKAGE_SCENE := preload("res://scenes/package.tscn")
const PALLET_SCENE := preload("res://scenes/pallet.tscn")
const MALE_WORKER_MODEL := preload("res://resources/worker_male.tres") as WorkerCharacterModel
const FEMALE_WORKER_MODEL := preload("res://resources/worker_female.tres") as WorkerCharacterModel
const ROUTES := ["A1", "A2", "A3", "A4", "A5", "A6", "B1", "B2", "B3", "B4", "B5", "B6", "C1", "C2", "C3", "C4", "C5", "C6"]
const CAGE_ORIGINS := {"A": Vector2(190, 520), "B": Vector2(395, 520), "C": Vector2(600, 520)}
const GOALKEEPER_CAGE_ORIGINS := {"A": Vector2(1015, 295), "B": Vector2(1015, 400), "C": Vector2(1015, 505)}
const PLACEMENT_PROXIMITY := 42.0

const TOTAL_PALLETS := 10
const PACKAGES_PER_PALLET := 20
const PALLET_INTERVAL := 3.0
const STAGE_IN_SLOT_COUNT := 4
const FISHING_STAGE_CAPACITY_PER_ROUTE := 10
const CONVEYOR_SPEED := 72.0
const CONVEYOR_END_X := 835.0
const GOALKEEPER_SERVICE_TIME := 1.0 / 1.2
const FISHER_SERVICE_TIME := 0.8
const INDUCTION_PACKAGE_TIME := 1.5
const RECEIVING_TRANSFER_TIME := 0.5
const GRID_CELL_SIZE := 20.0
const GRID_OFFSET := Vector2(40, 40)
const GRID_REGION := Rect2i(0, 0, 61, 33)
const WORKER_CLEARANCE := 10.0
const PALLET_JACK_CLEARANCE := 18.0

@onready var _actors: Node2D = $Actors
@onready var _obstacles_root: Node2D = $Obstacles
@onready var _dock_point: Marker2D = $DockPoint
@onready var _pallet_stage_points: Array[Marker2D] = [$FlowStage1Point, $FlowStage2Point, $FlowStage3Point, $FlowStage4Point]
@onready var _pallet_stage_access_points: Array[Marker2D] = [$FlowStage1AccessPoint, $FlowStage2AccessPoint, $FlowStage3AccessPoint, $FlowStage4AccessPoint]
@onready var _flowhack_points: Array[Marker2D] = [$FlowHack5Point, $FlowHack6Point]
@onready var _receiving_points: Array[Marker2D] = [$ReceivingA01Point, $ReceivingA02Point]
@onready var _belt_start: Marker2D = $BeltStartPoint
@onready var _fisher_points: Dictionary = {"A": $FisherAPoint, "B": $FisherBPoint, "C": $FisherCPoint}
@onready var _fishing_stage_origins: Dictionary = {"A": $FishingStageAOrigin, "B": $FishingStageBOrigin, "C": $FishingStageCOrigin}
@onready var _fishing_access_points: Dictionary = {"A": $FishingAccessA, "B": $FishingAccessB, "C": $FishingAccessC}
@onready var _cage_access_points: Dictionary = {"A": $CageAccessA, "B": $CageAccessB, "C": $CageAccessC}
@onready var _goalkeeper_point: Marker2D = $GoalkeeperPoint
@onready var _goalkeeper_roller_point: Marker2D = $GoalkeeperRollerPoint
@onready var _goalkeeper_roller_access_point: Marker2D = $GoalkeeperRollerAccessPoint

var _dock_queue: Array[VertaPallet] = []
var _package_registry: Array[VertaPackage] = []
var _reserved_pallets: Array[VertaPallet] = []
var _flowhack_queues: Array = [[], []]
var _belt_packages: Array[VertaPackage] = []
var _fishing_queues: Dictionary = {"A": [], "B": [], "C": []}
var _goalkeeper_packages: Array[VertaPackage] = []
var _goalkeeper_cage_counts: Dictionary = {"A": 0, "B": 0, "C": 0}
var _cage_counts: Dictionary = {}
var _pallet_stage_slots: Dictionary = {}
var _stage_slot_reservations: Dictionary = {}
var _fishing_stage_slots: Dictionary = {"A": {}, "B": {}, "C": {}}
var _blocked_rects: Array[Rect2] = []
var _stage_collision_bodies: Dictionary = {}
var _fisher_busy: Dictionary = {"A": false, "B": false, "C": false}
var _pallets_created := 0
var _pallets_processed := 0
var _packages_to_cages := 0
var _elapsed := 0.0
var _next_package_id := 1
var _pallet_elapsed := 0.0
var _dock_occupied := false
var _worker_model_serial := 0

func _ready() -> void:
	_create_collision_boxes()
	for route in ROUTES:
		_cage_counts[route] = 0

	var pallet_mover_one := _create_worker("A05 PALETEIRA", Color("#CC9D2F"), _dock_point.global_position, true)
	var pallet_mover_two := _create_worker("A06 PALETEIRA", Color("#B98F2E"), _dock_point.global_position + Vector2(35, 0), true)
	var unloader_04 := _create_worker("A04 INDUCAO 1/2", Color("#9B65C8"), _pallet_stage_access_points[0].global_position)
	var unloader_03 := _create_worker("A03 INDUCAO 3/4", Color("#9B65C8"), _pallet_stage_access_points[2].global_position)
	var receiving_a01 := _create_worker("A01 RECEBIMENTO", Color("#4D92C5"), _receiving_points[0].global_position)
	var receiving_a02 := _create_worker("A02 RECEBIMENTO", Color("#4D92C5"), _receiving_points[1].global_position)
	var goalkeeper := _create_worker("GOLEIRO", Color("#D98935"), _goalkeeper_point.global_position)

	for route_letter in ["A", "B", "C"]:
		var fisher := _create_worker("PESCADOR " + route_letter, Color("#36A487"), _fisher_points[route_letter].global_position)
		fisher.set_facing(Vector2.UP)
		var aggregator_start: Vector2 = _fishing_access_points[route_letter].global_position
		var aggregator: VertaWorker = _create_worker("AGREGADOR " + route_letter, Color("#738FC4"), aggregator_start)
		Callable(self, "_run_aggregator_loop").call_deferred(aggregator, route_letter)

	Callable(self, "_run_pallet_mover_loop").call_deferred(pallet_mover_one)
	Callable(self, "_run_pallet_mover_loop").call_deferred(pallet_mover_two)
	Callable(self, "_run_unloader_loop").call_deferred(unloader_04, [0, 1], 0)
	Callable(self, "_run_unloader_loop").call_deferred(unloader_03, [2, 3], 1)
	Callable(self, "_run_receiving_loop").call_deferred(receiving_a01, 0)
	Callable(self, "_run_receiving_loop").call_deferred(receiving_a02, 1)
	Callable(self, "_run_goalkeeper_loop").call_deferred(goalkeeper)
	_spawn_pallet()

func _process(delta: float) -> void:
	_elapsed += delta
	if _pallets_created < TOTAL_PALLETS and not _dock_occupied:
		_pallet_elapsed += delta
		if _pallet_elapsed >= PALLET_INTERVAL:
			_pallet_elapsed = 0.0
			_spawn_pallet()

	_move_packages_on_belt(delta)

func _create_collision_boxes() -> void:
	var blocked_areas: Array[Rect2] = [
		Rect2(150, 224, 40, 91),
		Rect2(150, 371, 40, 54),
		Rect2(240, 335, 595, 46),
		Rect2(330, 405, 95, 50),
		Rect2(520, 405, 95, 50),
		Rect2(710, 405, 95, 50),
		Rect2(835, 335, 120, 46)
	]
	for origin_value in GOALKEEPER_CAGE_ORIGINS.values():
		blocked_areas.append(Rect2(origin_value, Vector2(85, 75)))
	for origin_value in CAGE_ORIGINS.values():
		var origin: Vector2 = origin_value
		for row in range(2):
			for column in range(3):
				blocked_areas.append(Rect2(origin + Vector2(column * 48.0, row * 65.0), Vector2(42, 55)))

	for area in blocked_areas:
		_blocked_rects.append(area)
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = area.position + area.size * 0.5
		var shape_node := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = area.size
		shape_node.shape = shape
		body.add_child(shape_node)
		_obstacles_root.add_child(body)


func _stage_slot_rect(slot: int) -> Rect2:
	var stage_rects := [
		Rect2(65, 180, 70, 44),
		Rect2(140, 180, 70, 44),
		Rect2(65, 425, 70, 48),
		Rect2(140, 425, 70, 48)
	]
	return stage_rects[slot]


func _set_stage_slot_blocked(slot: int, blocked: bool) -> void:
	var rect := _stage_slot_rect(slot)
	if blocked:
		if _stage_collision_bodies.has(slot):
			return
		_blocked_rects.append(rect)
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = rect.position + rect.size * 0.5
		var shape_node := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		shape_node.shape = shape
		body.add_child(shape_node)
		_obstacles_root.add_child(body)
		_stage_collision_bodies[slot] = body
	else:
		if not _stage_collision_bodies.has(slot):
			return
		var body: StaticBody2D = _stage_collision_bodies[slot]
		_stage_collision_bodies.erase(slot)
		_blocked_rects.erase(rect)
		body.queue_free()

func _walk_worker(worker: VertaWorker, target: Vector2) -> void:
	var grid := AStarGrid2D.new()
	grid.region = GRID_REGION
	grid.cell_size = Vector2(GRID_CELL_SIZE, GRID_CELL_SIZE)
	grid.offset = GRID_OFFSET
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()

	# O mapa da operacao continua em coordenadas locais mesmo com a projecao
	# isometrica aplicada ao Node2D pai. Converte apenas entrada e saida do path.
	var start_local := to_local(worker.global_position)
	var target_local := to_local(target)
	var clearance := PALLET_JACK_CLEARANCE if worker.using_pallet_jack else WORKER_CLEARANCE
	for x in range(GRID_REGION.size.x):
		for y in range(GRID_REGION.size.y):
			var cell := Vector2i(x, y)
			var point := grid.get_point_position(cell)
			for area in _blocked_rects:
				if area.grow(clearance).has_point(point):
					grid.set_point_solid(cell, true)
					break

	var start_id := _nearest_open_cell(grid, _world_to_grid(start_local))
	var target_id := _nearest_open_cell(grid, _world_to_grid(target_local))
	var path_ids := grid.get_id_path(start_id, target_id)
	if path_ids.is_empty():
		return
	var path := PackedVector2Array()
	for cell_id in path_ids:
		path.append(to_global(grid.get_point_position(cell_id)))
	if path[path.size() - 1].distance_to(target) > 2.0:
		path.append(target)
	await worker.walk_path(path)

func _worker_adjacent_to_rect(worker: VertaWorker, rect: Rect2) -> bool:
	var worker_local_position := to_local(worker.global_position)
	if rect.has_point(worker_local_position):
		return false
	var nearest_point := Vector2(
		clampf(worker_local_position.x, rect.position.x, rect.end.x),
		clampf(worker_local_position.y, rect.position.y, rect.end.y)
	)
	return worker_local_position.distance_to(nearest_point) <= PLACEMENT_PROXIMITY

func _world_to_grid(point: Vector2) -> Vector2i:
	var cell := Vector2i(
		floori((point.x - GRID_OFFSET.x) / GRID_CELL_SIZE),
		floori((point.y - GRID_OFFSET.y) / GRID_CELL_SIZE)
	)
	return Vector2i(clampi(cell.x, 0, GRID_REGION.size.x - 1), clampi(cell.y, 0, GRID_REGION.size.y - 1))

func _nearest_open_cell(grid: AStarGrid2D, requested: Vector2i) -> Vector2i:
	if not grid.is_point_solid(requested):
		return requested
	for radius in range(1, 10):
		for x_offset in range(-radius, radius + 1):
			for y_offset in range(-radius, radius + 1):
				if maxi(absi(x_offset), absi(y_offset)) != radius:
					continue
				var candidate := requested + Vector2i(x_offset, y_offset)
				if GRID_REGION.has_point(candidate) and not grid.is_point_solid(candidate):
					return candidate
	return requested

func _create_worker(role: String, color: Color, start: Vector2, has_pallet_jack: bool = false) -> VertaWorker:
	var worker := WORKER_SCENE.instantiate() as VertaWorker
	var model := MALE_WORKER_MODEL if _worker_model_serial % 2 == 0 else FEMALE_WORKER_MODEL
	_worker_model_serial += 1
	worker.configure(role, color, has_pallet_jack, model)
	_actors.add_child(worker)
	worker.global_position = start
	return worker

func _spawn_pallet() -> void:
	if _pallets_created >= TOTAL_PALLETS or _dock_occupied:
		return

	_pallets_created += 1
	_dock_occupied = true
	var pallet := PALLET_SCENE.instantiate() as VertaPallet
	pallet.configure(_pallets_created)
	_actors.add_child(pallet)
	pallet.global_position = _dock_point.global_position + Vector2((_dock_queue.size() % 2) * 10.0, (_dock_queue.size() / 2) * 10.0)

	for _index in range(PACKAGES_PER_PALLET):
		var package := PACKAGE_SCENE.instantiate() as VertaPackage
		package.configure(_next_package_id, _route_for_package(_next_package_id))
		_next_package_id += 1
		_package_registry.append(package)
		pallet.add_package(package)

	_dock_queue.append(pallet)

func get_stats() -> Dictionary:
	var fishing_total := 0
	for queue in _fishing_queues.values():
		fishing_total += queue.size()
	return {
		"elapsed": _elapsed,
		"pallets_created": _pallets_created,
		"pallets_processed": _pallets_processed,
		"total_pallets": TOTAL_PALLETS,
		"total_packages": TOTAL_PALLETS * PACKAGES_PER_PALLET,
		"packages_to_cages": _packages_to_cages,
		"packages_on_belt": _belt_packages.size(),
		"packages_fishing": fishing_total,
		"packages_goalkeeper": _goalkeeper_packages.size(),
		"packages_sorted_by_goalkeeper": int(_goalkeeper_cage_counts["A"]) + int(_goalkeeper_cage_counts["B"]) + int(_goalkeeper_cage_counts["C"]),
		"goalkeeper_cage_counts": _goalkeeper_cage_counts.duplicate(),
		"cage_counts": _cage_counts.duplicate(),
		"complete": _pallets_processed >= TOTAL_PALLETS and _belt_packages.is_empty() and fishing_total == 0 and _flowhack_queues[0].is_empty() and _flowhack_queues[1].is_empty() and _packages_to_cages + _goalkeeper_packages.size() + int(_goalkeeper_cage_counts["A"]) + int(_goalkeeper_cage_counts["B"]) + int(_goalkeeper_cage_counts["C"]) >= TOTAL_PALLETS * PACKAGES_PER_PALLET,
	}

func _route_for_package(package_id: int) -> String:
	# A permutação distribui os 18 destinos e preserva os exemplos 032 -> B2 e 345 -> A3.
	return ROUTES[(package_id * 7 + 17) % ROUTES.size()]

func get_package_status_groups() -> Dictionary:
	var groups := {
		VertaPackage.STATUS_TO_STATION: [],
		VertaPackage.STATUS_TO_DISPATCH: [],
		VertaPackage.STATUS_IN_CART: []
	}
	for package in _package_registry:
		if is_instance_valid(package) and groups.has(package.status):
			groups[package.status].append("%03d · %s" % [package.package_id, package.route])
	return groups

func _run_pallet_mover_loop(worker: VertaWorker) -> void:
	while true:
		if _dock_queue.is_empty():
			await get_tree().create_timer(0.15).timeout
			continue

		var stage_slot := _reserve_empty_stage_slot()
		if stage_slot < 0:
			await get_tree().create_timer(0.15).timeout
			continue

		var pallet: VertaPallet = _dock_queue.pop_front()
		await _walk_worker(worker, pallet.global_position)
		_dock_occupied = false
		worker.set_pallet_jack(true)
		worker.carry(pallet, Vector2(30, -5))

		var destination := _pallet_stage_points[stage_slot].global_position
		var stage_rect := _stage_slot_rect(stage_slot)
		var stage_access := _pallet_stage_access_points[stage_slot].global_position
		await _walk_worker(worker, stage_access)
		while not _worker_adjacent_to_rect(worker, stage_rect):
			await get_tree().create_timer(0.15).timeout
			await _walk_worker(worker, stage_access)
		worker.drop(pallet, _actors, destination)
		pallet.set_meta("stage_slot", stage_slot)
		_pallet_stage_slots[stage_slot] = pallet
		_set_stage_slot_blocked(stage_slot, true)
		_stage_slot_reservations.erase(stage_slot)
		worker.set_pallet_jack(false)

func _reserve_empty_stage_slot() -> int:
	for slot in range(STAGE_IN_SLOT_COUNT):
		if not _pallet_stage_slots.has(slot) and not _stage_slot_reservations.has(slot):
			_stage_slot_reservations[slot] = true
			return slot
	return -1

func _take_stage_pallet(stage_indices: Array) -> int:
	for slot_value in stage_indices:
		var slot := int(slot_value)
		if _pallet_stage_slots.has(slot) and not _reserved_pallets.has(_pallet_stage_slots[slot]):
			_reserved_pallets.append(_pallet_stage_slots[slot])
			return slot
	return -1

func _run_unloader_loop(worker: VertaWorker, stage_indices: Array, flowhack_index: int) -> void:
	while true:
		var stage_slot := _take_stage_pallet(stage_indices)
		if stage_slot < 0:
			await get_tree().create_timer(0.15).timeout
			continue

		var pallet: VertaPallet = _pallet_stage_slots[stage_slot]
		await _walk_worker(worker, _pallet_stage_access_points[stage_slot].global_position)
		for package_item in pallet.contents.duplicate():
			var package: VertaPackage = package_item
			pallet.contents.erase(package)
			package.reparent(_actors, true)
			package.scale = Vector2.ONE
			package.on_pallet = false
			var queue_position: int = _flowhack_queues[flowhack_index].size()
			package.global_position = _flowhack_points[flowhack_index].global_position + Vector2((queue_position % 2) * 16.0, floori(float(queue_position) / 2.0) * 10.0)
			_flowhack_queues[flowhack_index].append(package)
			pallet.queue_redraw()
			await get_tree().create_timer(INDUCTION_PACKAGE_TIME).timeout

		pallet.queue_free()
		_pallet_stage_slots.erase(stage_slot)
		_set_stage_slot_blocked(stage_slot, false)
		_reserved_pallets.erase(pallet)
		_pallets_processed += 1

func _run_receiving_loop(worker: VertaWorker, flowhack_index: int) -> void:
	await _walk_worker(worker, _receiving_points[flowhack_index].global_position)
	while true:
		var queue: Array = _flowhack_queues[flowhack_index]
		if queue.is_empty():
			await get_tree().create_timer(0.15).timeout
			continue

		var package: VertaPackage = queue.pop_front()
		worker.carry(package, Vector2(0, -14))
		await worker.play_action("scan_package", RECEIVING_TRANSFER_TIME)
		package.labelled = true
		package.status = VertaPackage.STATUS_TO_DISPATCH
		package.queue_redraw()
		worker.drop(package, _actors, _belt_start.global_position)
		_belt_packages.append(package)
func _move_packages_on_belt(delta: float) -> void:
	for belt_item in _belt_packages.duplicate():
		var package: VertaPackage = belt_item
		var route_letter: String = package.route.substr(0, 1)
		var fisher_point: Marker2D = _fisher_points[route_letter]
		var pickup_x := fisher_point.global_position.x
		if package.global_position.x < pickup_x:
			package.global_position.x = minf(package.global_position.x + CONVEYOR_SPEED * delta, pickup_x)

		var route_stage_slots: Dictionary = _fishing_stage_slots[route_letter]
		if package.global_position.x >= pickup_x and not _fisher_busy[route_letter] and route_stage_slots.size() < FISHING_STAGE_CAPACITY_PER_ROUTE:
			_fisher_busy[route_letter] = true
			_belt_packages.erase(package)
			Callable(self, "_run_fisher_delivery").call_deferred(package, route_letter)
			continue

		if package.global_position.x < CONVEYOR_END_X:
			package.global_position.x = minf(package.global_position.x + CONVEYOR_SPEED * delta, CONVEYOR_END_X)
		if package.global_position.x >= CONVEYOR_END_X:
			_belt_packages.erase(package)
			var goalkeeper_slot := _goalkeeper_packages.size() % 8
			package.scale = Vector2(0.65, 0.65)
			package.global_position = _goalkeeper_roller_point.global_position + Vector2((goalkeeper_slot % 4) * 18.0, floori(float(goalkeeper_slot) / 4.0) * 15.0)
			_goalkeeper_packages.append(package)

func _run_fisher_delivery(package: VertaPackage, route_letter: String) -> void:
	var slot := _reserve_fishing_slot(route_letter)
	if slot < 0:
		_fisher_busy[route_letter] = false
		_belt_packages.append(package)
		return

	await get_tree().create_timer(FISHER_SERVICE_TIME).timeout
	var destination := _fishing_stage_position(route_letter, slot)
	package.global_position = destination
	package.set_meta("fishing_slot", slot)
	_fishing_queues[route_letter].append(package)
	_fisher_busy[route_letter] = false

func _run_goalkeeper_loop(worker: VertaWorker) -> void:
	while true:
		if _goalkeeper_packages.is_empty():
			await get_tree().create_timer(0.15).timeout
			continue

		await _walk_worker(worker, _goalkeeper_roller_access_point.global_position)
		var package: VertaPackage = _goalkeeper_packages.pop_front()
		worker.carry(package, Vector2(22, -10))
		var route_letter := package.route.substr(0, 1)
		var cage_rect := _goalkeeper_cage_rect(route_letter)
		var cage_access := _goalkeeper_cage_access_position(route_letter)
		await _walk_worker(worker, cage_access)
		while not _worker_adjacent_to_rect(worker, cage_rect):
			await get_tree().create_timer(0.15).timeout
			await _walk_worker(worker, cage_access)
		await worker.play_action("scan_cage", GOALKEEPER_SERVICE_TIME)
		var stored_count := int(_goalkeeper_cage_counts[route_letter])
		worker.drop(package, _actors, _goalkeeper_cage_package_position(route_letter, stored_count))
		package.scale = Vector2(0.55, 0.55)
		_goalkeeper_cage_counts[route_letter] = stored_count + 1

func _run_aggregator_loop(worker: VertaWorker, route_letter: String) -> void:
	while true:
		var package := _take_fishing_package(route_letter)
		if package == null:
			await get_tree().create_timer(0.15).timeout
			continue

		await _walk_worker(worker, _fishing_access_points[route_letter].global_position)
		worker.carry(package, Vector2(22, -10))
		var fishing_slot := int(package.get_meta("fishing_slot", -1))
		var cage_position := _cage_position(package.route, int(_cage_counts[package.route]))
		var cage_rect := _cage_rect(package.route)
		var cage_access := _cage_front_access_position(package.route)
		await _walk_worker(worker, cage_access)
		while not _worker_adjacent_to_rect(worker, cage_rect):
			await get_tree().create_timer(0.15).timeout
			await _walk_worker(worker, cage_access)
		await worker.play_action("scan_cage", 0.55)
		if package.route.substr(0, 1) == route_letter:
			package.status = VertaPackage.STATUS_IN_CART
		worker.drop(package, _actors, cage_position)
		_fishing_stage_slots[route_letter].erase(fishing_slot)
		package.scale = Vector2(0.65, 0.65)
		_cage_counts[package.route] += 1
		_packages_to_cages += 1

func _take_fishing_package(route_letter: String) -> VertaPackage:
	var queue: Array = _fishing_queues[route_letter]
	if not queue.is_empty():
		return queue.pop_front() as VertaPackage
	return null

func _reserve_fishing_slot(route_letter: String) -> int:
	var route_slots: Dictionary = _fishing_stage_slots[route_letter]
	for slot in range(FISHING_STAGE_CAPACITY_PER_ROUTE):
		if not route_slots.has(slot):
			route_slots[slot] = true
			return slot
	return -1

func _fishing_stage_position(route_letter: String, slot: int) -> Vector2:
	var column := slot % 5
	var row := floori(float(slot) / 5.0)
	var origin: Marker2D = _fishing_stage_origins[route_letter]
	return origin.global_position + Vector2(column * 17.0, row * 19.0)

func _cage_rect(route: String) -> Rect2:
	var route_letter := route.substr(0, 1)
	var route_number := int(route.substr(1, 1)) - 1
	var route_origin: Vector2 = CAGE_ORIGINS[route_letter]
	var column := route_number % 3
	var row := floori(float(route_number) / 3.0)
	return Rect2(route_origin + Vector2(column * 48.0, row * 65.0), Vector2(42, 55))

func _cage_front_access_position(route: String) -> Vector2:
	var rect := _cage_rect(route)
	if int(route.substr(1, 1)) <= 3:
		return to_global(Vector2(rect.get_center().x, rect.position.y - 24.0))
	return to_global(Vector2(rect.get_center().x, rect.end.y + 24.0))

func _cage_position(route: String, package_index: int) -> Vector2:
	var rect := _cage_rect(route)
	var package_column := package_index % 3
	var package_row := floori(float(package_index) / 3.0) % 3
	return to_global(rect.get_center() + Vector2((package_column - 1) * 9.0, (package_row - 1) * 12.0))

func _goalkeeper_cage_rect(route_letter: String) -> Rect2:
	return Rect2(GOALKEEPER_CAGE_ORIGINS[route_letter], Vector2(85, 75))

func _goalkeeper_cage_access_position(route_letter: String) -> Vector2:
	var rect := _goalkeeper_cage_rect(route_letter)
	return to_global(Vector2(rect.position.x - 25.0, rect.get_center().y))

func _goalkeeper_cage_package_position(route_letter: String, package_index: int) -> Vector2:
	var rect := _goalkeeper_cage_rect(route_letter)
	var slot := package_index % 20
	var column := slot % 5
	var row := floori(float(slot) / 5.0)
	return to_global(rect.position + Vector2(11.0 + column * 14.0, 32.0 + row * 10.0))

