extends Node2D

const WORKER_SCENE := preload("res://scenes/worker.tscn")
const PACKAGE_SCENE := preload("res://scenes/package.tscn")
const PALLET_SCENE := preload("res://scenes/pallet.tscn")
const ROUTES := ["A1", "A2", "A3", "A4", "A5", "A6", "B1", "B2", "B3", "B4", "B5", "B6", "C1", "C2", "C3", "C4", "C5", "C6"]
const CAGE_ORIGINS := {"A": Vector2(190, 500), "B": Vector2(395, 500), "C": Vector2(600, 500)}

const TOTAL_PALLETS := 8
const PACKAGES_PER_PALLET := 20
const PALLET_INTERVAL := 3.0
const STAGE_IN_PALLETS_CAPACITY := 8
const INDUCTION_CAPACITY := 8
const FISHING_STAGE_CAPACITY_PER_ROUTE := 10
const CONVEYOR_SPEED := 72.0
const CONVEYOR_END_X := 835.0
const FISHER_SERVICE_TIME := 1.2
const INDUCTION_PACKAGE_TIME := 1.5
const GRID_CELL_SIZE := 20.0
const GRID_OFFSET := Vector2(40, 40)
const GRID_REGION := Rect2i(0, 0, 61, 33)

@onready var _actors: Node2D = $Actors
@onready var _obstacles_root: Node2D = $Obstacles
@onready var _dock_point: Marker2D = $DockPoint
@onready var _pallet_stage_origin: Marker2D = $PalletStageOrigin
@onready var _induction_point: Marker2D = $InductionPoint
@onready var _flowhack_points: Array[Marker2D] = [$FlowHackAPoint, $FlowHackBPoint]
@onready var _printer_points: Array[Marker2D] = [$PrinterAPoint, $PrinterBPoint]
@onready var _belt_start: Marker2D = $BeltStartPoint
@onready var _fisher_points: Dictionary = {"A": $FisherAPoint, "B": $FisherBPoint, "C": $FisherCPoint}
@onready var _fishing_stage_origins: Dictionary = {"A": $FishingStageAOrigin, "B": $FishingStageBOrigin, "C": $FishingStageCOrigin}
@onready var _fishing_access_points: Dictionary = {"A": $FishingAccessA, "B": $FishingAccessB, "C": $FishingAccessC}
@onready var _cage_access_points: Dictionary = {"A": $CageAccessA, "B": $CageAccessB, "C": $CageAccessC}
@onready var _goalkeeper_point: Marker2D = $GoalkeeperPoint

var _dock_queue: Array[VertaPallet] = []
var _pallet_stage_queue: Array[VertaPallet] = []
var _reserved_pallets: Array[VertaPallet] = []
var _induction_queue: Array[VertaPallet] = []
var _flowhack_queues: Array = [[], []]
var _belt_packages: Array[VertaPackage] = []
var _fishing_queues: Dictionary = {"A": [], "B": [], "C": []}
var _goalkeeper_packages: Array[VertaPackage] = []
var _cage_counts: Dictionary = {}
var _pallet_stage_slots: Dictionary = {}
var _fishing_stage_slots: Dictionary = {"A": {}, "B": {}, "C": {}}
var _blocked_rects: Array[Rect2] = []
var _fisher_busy: Dictionary = {"A": false, "B": false, "C": false}
var _pallets_created := 0
var _next_package_id := 1
var _pallet_elapsed := 0.0
var _dock_occupied := false

func _ready() -> void:
	_create_collision_boxes()
	for route in ROUTES:
		_cage_counts[route] = 0

	var receiver := _create_worker("RECEBIMENTO", Color("#D47C37"), _dock_point.global_position, true)
	var pallet_mover_one := _create_worker("PALETEIRA", Color("#CC9D2F"), _pallet_stage_origin.global_position, true)
	var pallet_mover_two := _create_worker("PALETEIRA", Color("#B98F2E"), _pallet_stage_origin.global_position + Vector2(45, 0), true)
	var induction_worker := _create_worker("INDUCAO", Color("#9B65C8"), _induction_point.global_position)
	var printer_a := _create_worker("IMPRESSORA A", Color("#4D92C5"), _printer_points[0].global_position)
	var printer_b := _create_worker("IMPRESSORA B", Color("#4D92C5"), _printer_points[1].global_position)

	for route_letter in ["A", "B", "C"]:
		_create_worker("PESCADOR " + route_letter, Color("#36A487"), _fisher_points[route_letter].global_position)
		var aggregator_start: Vector2 = _fishing_access_points[route_letter].global_position
		var aggregator: VertaWorker = _create_worker("AGREGADOR " + route_letter, Color("#738FC4"), aggregator_start)
		Callable(self, "_run_aggregator_loop").call_deferred(aggregator, route_letter)

	Callable(self, "_run_receiver_loop").call_deferred(receiver)
	Callable(self, "_run_pallet_mover_loop").call_deferred(pallet_mover_one, $InductionDropPointA.global_position)
	Callable(self, "_run_pallet_mover_loop").call_deferred(pallet_mover_two, $InductionDropPointB.global_position)
	Callable(self, "_run_induction_loop").call_deferred(induction_worker)
	Callable(self, "_run_printer_loop").call_deferred(printer_a, 0)
	Callable(self, "_run_printer_loop").call_deferred(printer_b, 1)
	_spawn_pallet()

func _process(delta: float) -> void:
	if _pallets_created < TOTAL_PALLETS:
		_pallet_elapsed += delta
		if _pallet_elapsed >= PALLET_INTERVAL and not _dock_occupied:
			_pallet_elapsed = 0.0
			_spawn_pallet()

	_move_packages_on_belt(delta)

func _create_collision_boxes() -> void:
	var blocked_areas: Array[Rect2] = [
		Rect2(65, 265, 85, 42),
		Rect2(65, 315, 85, 42),
		Rect2(240, 335, 595, 46),
		Rect2(330, 405, 95, 50),
		Rect2(520, 405, 95, 50),
		Rect2(710, 405, 95, 50)
	]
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

func _walk_worker(worker: VertaWorker, target: Vector2) -> void:
	var grid := AStarGrid2D.new()
	grid.region = GRID_REGION
	grid.cell_size = Vector2(GRID_CELL_SIZE, GRID_CELL_SIZE)
	grid.offset = GRID_OFFSET
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()

	for x in range(GRID_REGION.size.x):
		for y in range(GRID_REGION.size.y):
			var cell := Vector2i(x, y)
			var point := grid.get_point_position(cell)
			var clearance := 30.0 if worker.using_pallet_jack else 12.0
			for area in _blocked_rects:
				if area.grow(clearance).has_point(point):
					grid.set_point_solid(cell, true)
					break

	var start_id := _nearest_open_cell(grid, _world_to_grid(worker.global_position))
	var target_id := _nearest_open_cell(grid, _world_to_grid(target))
	var path_ids := grid.get_id_path(start_id, target_id)
	if path_ids.is_empty():
		return
	var path := PackedVector2Array()
	for cell_id in path_ids:
		path.append(grid.get_point_position(cell_id))
	if path[path.size() - 1].distance_to(target) > 2.0:
		path.append(target)
	await worker.walk_path(path)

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
	worker.configure(role, color, has_pallet_jack)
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
		pallet.add_package(package)

	_dock_queue.append(pallet)

func _route_for_package(package_id: int) -> String:
	# A permutação distribui os 18 destinos e preserva os exemplos 032 -> B2 e 345 -> A3.
	return ROUTES[(package_id * 7 + 17) % ROUTES.size()]

func _run_receiver_loop(worker: VertaWorker) -> void:
	while true:
		if _dock_queue.is_empty() or _pallet_stage_slots.size() >= STAGE_IN_PALLETS_CAPACITY:
			await get_tree().create_timer(0.15).timeout
			continue

		var pallet: VertaPallet = _dock_queue.pop_front()
		await _walk_worker(worker, pallet.global_position)
		worker.set_pallet_jack(true)
		worker.carry(pallet, Vector2(30, -5))
		_dock_occupied = false
		var stage_slot := _reserve_pallet_stage_slot()
		if stage_slot < 0:
			_dock_queue.push_front(pallet)
			_dock_occupied = true
			worker.drop(pallet, _actors, _dock_point.global_position)
			worker.set_pallet_jack(false)
			await get_tree().create_timer(0.15).timeout
			continue

		var destination := _pallet_stage_position(stage_slot)
		await _walk_worker(worker, destination)
		worker.drop(pallet, _actors, destination)
		pallet.set_meta("stage_slot", stage_slot)
		_pallet_stage_queue.append(pallet)
		worker.set_pallet_jack(false)

func _run_pallet_mover_loop(worker: VertaWorker, induction_drop: Vector2) -> void:
	while true:
		if _induction_queue.size() >= INDUCTION_CAPACITY:
			await get_tree().create_timer(0.15).timeout
			continue

		var pallet := _take_unreserved_stage_pallet()
		if pallet == null:
			await get_tree().create_timer(0.15).timeout
			continue

		await _walk_worker(worker, pallet.global_position)
		_reserved_pallets.erase(pallet)
		_pallet_stage_queue.erase(pallet)
		var slot := int(pallet.get_meta("stage_slot", -1))
		_pallet_stage_slots.erase(slot)
		worker.set_pallet_jack(true)
		worker.carry(pallet, Vector2(30, -5))
		await _walk_worker(worker, induction_drop)
		worker.drop(pallet, _actors, induction_drop)
		_induction_queue.append(pallet)
		worker.set_pallet_jack(false)

func _take_unreserved_stage_pallet() -> VertaPallet:
	for pallet in _pallet_stage_queue:
		if not _reserved_pallets.has(pallet):
			_reserved_pallets.append(pallet)
			return pallet
	return null

func _run_induction_loop(worker: VertaWorker) -> void:
	while true:
		if _induction_queue.is_empty():
			await get_tree().create_timer(0.15).timeout
			continue

		var pallet: VertaPallet = _induction_queue.pop_front()
		await _walk_worker(worker, pallet.global_position)
		var packages := pallet.take_contents()
		for package_item in packages:
			var package: VertaPackage = package_item
			var flowhack_index := 0 if _flowhack_queues[0].size() <= _flowhack_queues[1].size() else 1
			package.reparent(_actors, true)
			package.scale = Vector2.ONE
			package.on_pallet = false
			package.global_position = _flowhack_points[flowhack_index].global_position + Vector2(_flowhack_queues[flowhack_index].size() % 4 * 10.0, 0)
			_flowhack_queues[flowhack_index].append(package)
			await get_tree().create_timer(INDUCTION_PACKAGE_TIME).timeout
		pallet.queue_free()

func _run_printer_loop(worker: VertaWorker, flowhack_index: int) -> void:
	await _walk_worker(worker, _printer_points[flowhack_index].global_position)
	while true:
		var queue: Array = _flowhack_queues[flowhack_index]
		if queue.is_empty():
			await get_tree().create_timer(0.15).timeout
			continue

		var package: VertaPackage = queue.pop_front()
		await get_tree().create_timer(0.35).timeout
		package.labelled = true
		package.queue_redraw()
		package.global_position = _belt_start.global_position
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
			var goalkeeper_slot := _goalkeeper_packages.size() % 20
			package.scale = Vector2(0.65, 0.65)
			package.global_position = _goalkeeper_point.global_position + Vector2((goalkeeper_slot % 5) * 16.0, floori(float(goalkeeper_slot) / 5.0) * 14.0)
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

func _run_aggregator_loop(worker: VertaWorker, route_letter: String) -> void:
	while true:
		var package := _take_fishing_package(route_letter)
		if package == null:
			await get_tree().create_timer(0.15).timeout
			continue

		await _walk_worker(worker, _fishing_access_points[route_letter].global_position)
		worker.carry(package, Vector2(22, -10))
		var fishing_slot := int(package.get_meta("fishing_slot", -1))
		_fishing_stage_slots[route_letter].erase(fishing_slot)
		var cage_position := _cage_position(package.route, int(_cage_counts[package.route]))
		await _walk_worker(worker, _cage_access_points[route_letter].global_position)
		worker.drop(package, _actors, cage_position)
		package.scale = Vector2(0.65, 0.65)
		_cage_counts[package.route] += 1

func _take_fishing_package(route_letter: String) -> VertaPackage:
	var queue: Array = _fishing_queues[route_letter]
	if not queue.is_empty():
		return queue.pop_front() as VertaPackage
	return null

func _reserve_pallet_stage_slot() -> int:
	for slot in range(STAGE_IN_PALLETS_CAPACITY):
		if not _pallet_stage_slots.has(slot):
			_pallet_stage_slots[slot] = true
			return slot
	return -1

func _pallet_stage_position(slot: int) -> Vector2:
	var column := slot % 3
	var row := floori(float(slot) / 3.0)
	return _pallet_stage_origin.global_position + Vector2(column * 66.0, row * 44.0)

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

func _cage_position(route: String, package_index: int) -> Vector2:
	var route_letter := route.substr(0, 1)
	var route_number := int(route.substr(1, 1)) - 1
	var route_origin: Vector2 = CAGE_ORIGINS[route_letter]
	var column := route_number % 3
	var row := floori(float(route_number) / 3.0)
	var package_column := package_index % 3
	var package_row := floori(float(package_index) / 3.0) % 3
	return route_origin + Vector2(column * 48.0 + 21.0 + (package_column - 1) * 9.0, row * 65.0 + 27.0 + (package_row - 1) * 12.0)

