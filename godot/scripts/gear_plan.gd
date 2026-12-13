extends RefCounted
## Loadouts remember exact owned item IDs within a run. A preview never moves
## modules or spends currency. Imports are treated as untrusted save data.
const Strategy = preload("res://scripts/strategy_feedback.gd")
const ROLES = ["Entry", "Middle", "Exit"]

static func coverage(run, cell: int, radius: float) -> Dictionary:
	var center: Vector2 = run.cell_position(cell)
	var length: float = maxf(0.001, run.route_length)
	var covered := Strategy.route_in_range(run.route, center, radius)
	var bands: Array[Vector2] = []
	var offset := 0.0
	var nearest := INF
	var along := 0.0
	# Report the closest stretch even on a tower currently out of range.
	for i in range(1, run.route.size()):
		var start: Vector2 = run.route[i - 1]
		var step: Vector2 = run.route[i] - start
		var span := step.length()
		if span < 0.00001: continue
		var direction := step / span
		var proj := (center - start).dot(direction)
		var pos := clampf(proj, 0, span)
		var distance := center.distance_to(start + pos * direction)
		if distance < nearest:
			nearest = distance
			along = offset + pos
		var half_sq := radius * radius - maxf(0.0, center.distance_squared_to(start) - proj * proj)
		if half_sq > 0:
			var half := sqrt(half_sq)
			var left := maxf(0, proj - half)
			var right := minf(span, proj + half)
			if left < right: bands.append(Vector2(offset + left, offset + right) / length)
		offset += span
	return {"tiles":covered,"role":clampi(floori(3 * along / length),0,2),"bands":bands}

static func snapshot(run) -> Array:
	var result: Array = []
	for cell: int in run.towers:
		var tower: Dictionary = run.towers[cell]
		if tower.attachments.is_empty() or tower.illegal: continue
		var ids: Array = []
		for item: Dictionary in tower.attachments: ids.append(int(item.id))
		var zone := coverage(run, cell, run.tower_stats(cell).range)
		result.append({"digit":int(tower.number),"role":zone.role,"ids":ids})
	return result

# JSON numbers may round-trip as integral floats.
static func _whole(value: Variant, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and value >= low and value <= high and value == int(value)

static func preview(run, key: String) -> Dictionary:
	var result := {"fits":[],"available":0,"total":0}
	var preset = run.gear_presets.get(key, [])
	if not preset is Array or preset.size() > 81: return result
	var bag := {}
	for item: Dictionary in run.items:
		if item.type == "attachment": bag[int(item.id)] = item
	var candidates := {}
	for cell: int in run.towers:
		var tower: Dictionary = run.towers[cell]
		if tower.illegal or tower.attachments.size() >= 5: continue
		var stats: Dictionary = run.tower_stats(cell)
		candidates[cell] = {"digit":int(tower.number),"free":5 - tower.attachments.size(),"radius":float(stats.range),
			"zone":coverage(run,cell,stats.range)}
	var reserved := {}
	var pending: Array[Dictionary] = []
	for group in preset:
		if not group is Dictionary or not group.get("ids") is Array or group.ids.size() > 5: continue
		if not _whole(group.get("digit"),1,9) or not _whole(group.get("role"),0,2): continue
		var ids: Array = []
		var extra := 0.0
		for raw in group.ids:
			if not _whole(raw,1,2147483647) or not bag.has(int(raw)) or reserved.has(int(raw)): continue
			var id := int(raw)
			reserved[id] = true
			ids.append(id)
			if bag[id].kind == "range": extra += 0.28 * float(bag[id].power)
		result.total += group.ids.size()
		if ids.is_empty(): continue
		pending.append({"digit":int(group.digit),"role":int(group.role),"ids":ids,"extra":extra})
	# Reserve same-digit matches first. Only then remap a group to a tower
	# on the same route third. Each tower receives at most one saved group.
	for exact in [true,false]:
		for group in pending.duplicate():
			var best := -1
			var best_score := -INF
			var best_zone: Dictionary = {}
			for cell: int in candidates:
				var tower: Dictionary = candidates[cell]
				if tower.free < group.ids.size(): continue
				if exact and tower.digit != group.digit: continue
				var zone: Dictionary = tower.zone
				if group.extra > 0: zone = coverage(run, cell, minf(4.75, tower.radius + group.extra))
				if zone.tiles <= 0.001: continue
				if not exact and zone.role != group.role: continue
				var score := float(zone.tiles) - 3.0 * absi(zone.role - group.role)
				if score > best_score or (score == best_score and cell < best):
					best = cell
					best_score = score
					best_zone = zone
			if best < 0: continue
			result.fits.append({"cell":best,"ids":group.ids,"digit":candidates[best].digit,"role":best_zone.role,
				"source":group.digit,"coverage":best_zone.tiles})
			result.available += group.ids.size()
			candidates.erase(best)
			pending.erase(group)
	return result

static func install(run, key: String, expected: Dictionary) -> Dictionary:
	# Revalidate all target slots and ownership before the first transfer.
	var plan := preview(run, key)
	if not run._gear_phase() or run.phase in ["loot","won"] or plan.available == 0 or plan != expected:
		return {"ok":false,"message":"Gear changed. Review the fit again."}
	for fit: Dictionary in plan.fits:
		var transfer: Dictionary = run.equip_items(fit.cell, fit.ids)
		if not transfer.ok: return transfer
	return {"ok":true,"message":"Fitted %d module%s to %d tower%s." % [plan.available, "" if plan.available == 1 else "s",plan.fits.size(),"" if plan.fits.size() == 1 else "s"]}
