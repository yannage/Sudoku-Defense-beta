extends RefCounted
## One authored boss every fifth wave. Abilities never sample the economy, gear
## or solve speed, or consume the seed stream shared with loot and the board.
const ROSTER := [
	{"id":"burrower","name":"Burrower","hint":"Digs to the amber square",
		"detail":"Digs past towers. Guard the amber square where it resurfaces."},
	{"id":"spore","name":"Spore Mother","hint":"Splits when hurt",
		"detail":"Releases spores when hurt. Splash damage hits the whole group."},
	{"id":"snail","name":"Iron Snail","hint":"Front armor · flank it",
		"detail":"Blue plates reduce frontal damage. Fire from behind or use Bloom."},
	{"id":"strangler","name":"Strangler","hint":"Binds nearby towers",
		"detail":"Vines pause marked towers. Spread upgrades along the route."},
	{"id":"king","name":"Garden King","hint":"Digs, vines and spores",
		"detail":"Digs, binds towers and releases spores. Save splash for the exit."}
]
const TELLS := {"dig":0.95, "spores":0.60, "armor":0.60, "vine":0.85}
const TINT := {"dig":Color("ffbe62"), "spores":Color("ff91a7"), "armor":Color("86ddff"), "vine":Color("e3a0ff")}

static func info(stage: int) -> Dictionary:
	if stage < 5 or stage > 50 or stage % 5 != 0: return {}
	return ROSTER[(stage/5-1)%5]

static func spore_limit(stage: int) -> int:
	match stage:
		10, 25: return 2
		35, 50: return 3
	return 0

static func start(enemy: Dictionary, stage: int) -> void:
	var profile := info(stage)
	if profile.is_empty(): return
	enemy.wild = {"id":profile.id, "step":0, "mode":"rest", "time":0.0, "ability":"",
		"cells":[], "landing":0.0, "takeoff":0.0}
	enemy.underground = false

static func _next_move(wild: Dictionary, stage: int) -> String:
	var step := int(wild.step)
	match wild.id:
		"burrower": return "dig" if step < (2 if stage >= 30 else 1) else ""
		"spore": return "spores" if step == 0 else ""
		"snail": return "armor"
		"strangler": return "vine"
		"king":
			if step == 0: return "dig"
			if step == 1: return "vine"
			if step == 2: return "spores"
			return "vine" if step % 2 == 1 else "armor"
	return ""

static func _nearest_plants(run, origin: Vector2) -> Array:
	# Lock the warning to the actual targets. A reserve seed planted later
	# cannot silently move a telegraph to another tile.
	var cells := []
	var max_plants := 4 if run.round_no >= 45 else 3
	for cell: int in run.towers:
		var distance := origin.distance_squared_to(run.cell_position(cell))
		if distance > 2.25 * 2.25: continue
		var index := 0
		while index < cells.size():
			var other := origin.distance_squared_to(run.cell_position(cells[index]))
			if other > distance or (other == distance and int(cells[index]) > cell): break
			index += 1
		cells.insert(index,cell)
		if cells.size() > max_plants: cells.pop_back()
	return cells

static func _event(run, enemy: Dictionary, key: String) -> void:
	var wild: Dictionary = enemy.wild
	run._emit(key,{"pos":enemy.pos,"boss":wild.id,"ability":wild.ability,"color":TINT[wild.ability]})

static func dig_landing(run, progress := 0.0) -> float:
	return minf(progress + (6.0 if run.round_no >= 30 else 4.8),run.route_length-3.0)

static func _warn(run, enemy: Dictionary, wild: Dictionary) -> void:
	var ability := _next_move(wild,run.round_no)
	if ability.is_empty():
		wild.mode = "done"
		return
	if ability == "spores" and wild.id == "spore" and float(enemy.hp) > float(enemy.max_hp)*0.80:
		return
	if ability == "dig":
		# Even a short route leaves a full defensive stretch after the exit.
		wild.landing = dig_landing(run,float(enemy.progress))
		if float(wild.landing) <= float(enemy.progress)+3.1:
			wild.mode = "done"
			return
	if ability == "vine":
		wild.cells = _nearest_plants(run,enemy.pos)
		if wild.cells.is_empty():
			# Keep the King moving through his patterns even on sparse boards.
			if wild.id == "king": wild.step += 1
			wild.time = 0.20
			return
	wild.ability = ability
	wild.mode = "warn"
	wild.time = TELLS[ability]
	_event(run,enemy,"boss_warn")

static func _cast(run, enemy: Dictionary, wild: Dictionary) -> void:
	wild.mode = "cast"
	match wild.ability:
		"dig":
			wild.takeoff = float(enemy.progress)
			wild.time = 0.7
			enemy.underground = true
		"spores":
			wild.time = 0.38
			# Summons trail their parent, never appear inside the core, and
			# don't consume spawn slots, coins, chests or RNG draws.
			var hp := float(enemy.max_hp)*0.085
			for i in range(spore_limit(run.round_no) - run.boss_adds):
				var distance := maxf(0.0,minf(run.route_length-2.0,float(enemy.progress)-0.38-i*0.55))
				var pos: Vector2 = run.position_on_route(distance)
				var child := {"id":run._id(),"pos":pos,"hp":hp,"max_hp":hp,"progress":distance,
					"speed":float(enemy.speed)*1.60,"kind":"swarm","spore":true,
					"slow":1.0,"slow_time":0.0,"poison_time":0.0,"poison_dps":0.0}
				run.enemies.append(child)
				run.boss_adds += 1
				run._emit("spawn",{"pos":pos,"kind":"swarm","color":TINT.spores,"spore":true})
		"armor": wild.time = 1.75 if run.round_no >= 40 else 1.4
		"vine": wild.time = 1.25 if run.round_no >= 45 else 1.0
	_event(run,enemy,"boss_cast")

static func advance(run, enemy: Dictionary, dt: float) -> Array:
	var wild: Dictionary = enemy.wild
	if wild.mode == "done": return []
	wild.time = maxf(0.0,float(wild.time)-dt)
	if bool(enemy.underground):
		enemy.progress = lerpf(float(wild.takeoff),float(wild.landing),1.0-float(wild.time)/0.7)
	if float(wild.time) < 0.000001:
		match wild.mode:
			"rest": _warn(run,enemy,wild)
			"warn": _cast(run,enemy,wild)
			"cast":
				enemy.underground = false
				wild.mode = "rest"
				wild.step += 1
				wild.time = {"dig":1.00, "spores":0.45, "armor":0.85, "vine":1.15}[wild.ability]
				wild.cells = []
				wild.ability = ""
	if wild.ability == "vine" and wild.mode == "cast": return wild.cells
	return []

static func heading(run, enemy: Dictionary) -> Vector2:
	var pos: Vector2 = enemy.pos
	return pos.direction_to(run.position_on_route(float(enemy.progress)+0.03))

static func direct_hit(run, enemy: Dictionary, origin: Vector2, damage: float) -> float:
	if not enemy.has("wild") or enemy.wild.ability != "armor" or enemy.wild.mode != "cast": return damage
	# Only a frontal direct hit meets the shell. Area damage, damage over
	# time, flanking shots and Bloom remain effective while the plates close.
	var pos: Vector2 = enemy.pos
	if heading(run,enemy).dot(pos.direction_to(origin)) <= 0.15: return damage
	return damage*(0.35 if run.round_no >= 40 else 0.5)

static func valid(enemy: Dictionary, stage: int, enabled: bool, length: float) -> bool:
	if enemy.has("spore") and (not enabled or enemy.get("kind") != "swarm" or not enemy.spore is bool or spore_limit(stage) == 0): return false
	if not enemy.has("wild"): return not enemy.has("underground")
	if not enabled or enemy.get("kind") != "boss" or not enemy.wild is Dictionary or not enemy.get("underground") is bool: return false
	var wild: Dictionary = enemy.wild
	if info(stage).is_empty() or wild.get("id") != info(stage).id or wild.get("mode") not in ["rest","warn","cast","done"]: return false
	if wild.get("mode") in ["warn","cast"]:
		if not TELLS.has(wild.get("ability")): return false
	elif wild.get("ability") != "": return false
	if enemy.underground != (wild.ability == "dig" and wild.mode == "cast"): return false
	for key in ["step","time","takeoff","landing"]:
		if typeof(wild.get(key)) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(wild[key])) or wild[key] < 0: return false
	if int(wild.step) != wild.step or wild.time > 2.0 or wild.takeoff > length or wild.landing > length: return false
	if not wild.get("cells") is Array or wild.cells.size() > 4: return false
	for cell in wild.cells:
		if typeof(cell) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(cell)) or cell < 0 or cell > 80 or int(cell) != cell: return false
	return true
