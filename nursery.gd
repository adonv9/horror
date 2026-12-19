extends Node

# Puts the baby somewhere near you, out of sight, in a different place each time.
# Some of the time it only stares and then runs. The rest of the time it comes.
const Stalker := preload("res://stalker.gd")
const NEAREST := 3
const FARTHEST := 8

var game: Node
var baby: Stalker
var rest := 18.0
var home: Node3D


func level(station: Node3D) -> void:
	home = station
	baby = null
	rest = randf_range(16, 26)


# Places it may turn up: never the first room, the locker or the open street.
func rooms(station: Node3D) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for z in station.lanes.size():
		for x in station.lanes[z].length():
			var cell := Vector2i(x, z)
			if not station.walkable(cell) or not station.indoors(cell) or station.in_first_room(cell):
				continue
			if station.stage == 1 and cell == Vector2i(3, 7) or station.stage == 3 and station.taken.has(cell):
				continue
			found.append(cell)
	return found


func steps(station: Node3D, from: Vector2i, to: Vector2i, limit: int) -> int:
	var here := from
	for i in limit + 1:
		if here == to:
			return i
		var next: Vector2i = station.next_cell(here, to)
		if next == here:
			return limit + 1
		here = next
	return limit + 1


func tick(delta: float) -> void:
	var station: Node3D = game.station
	if station != home:
		level(station)
	if station.stage == 3 and station.step >= station.DARK:
		# The end of the police station belongs to the others.
		if baby and not baby.slain and not baby.seen_by(game.player):
			remove()
		return
	if baby:
		if baby.gone or (baby.slain and baby.position.distance_to(game.player.position) > 14):
			var killed := baby.slain
			remove()
			rest = randf_range(50, 75) if killed else randf_range(22, 38)
		elif not baby.slain and not baby.chasing and baby.position.distance_to(game.player.position) > 34 and not baby.seen_by(game.player):
			remove()
			rest = 4.0
		return
	rest -= delta
	if rest > 0 or game.sheltered:
		return
	rest = 2.0
	place(station)


func place(station: Node3D) -> void:
	var here: Vector2i = station.cell_at(game.player.position)
	var choices := rooms(station)
	choices.shuffle()
	for cell in choices:
		var gap: Vector2i = cell - here
		if absi(gap.x) + absi(gap.y) > FARTHEST or absi(gap.x) + absi(gap.y) < NEAREST:
			continue
		var away := steps(station, here, cell, FARTHEST)
		if away < NEAREST or away > FARTHEST:
			continue
		var route: Array[Vector2i] = [cell]
		for move: Vector2i in station.MOVES:
			if choices.has(cell + move) and not station.has_wall(cell, move):
				route.append(cell + move)
		game.spawn_creature(cell, route, Stalker.BABY, randf() * TAU)
		baby = game.creatures[-1]
		baby.active = true
		baby.show()
		if baby.seen_by(game.player):
			remove()
			continue
		baby.shy = randf() < .5
		return


func remove() -> void:
	game.creatures.erase(baby)
	baby.queue_free()
	baby = null
