extends RefCounted
## Reversible edits for a single paused tray session. Keep the original item
## objects and their positions. Never reload a save or rewind the simulation.

var _edits: Array[Dictionary] = []

func clear() -> void:
	_edits.clear()

# Save only the facts the run action actually changed. Separate run and round
# counters both need to unwind when someone repeatedly tests a loadout.
func _fact_changes(stats: Dictionary, method: String) -> Array[Dictionary]:
	var facts: Array[Dictionary] = []
	if method == "unequip_item": return facts
	var level := method == "upgrade_tower"
	for group: Dictionary in [stats, stats.current_round]:
		_watch(facts, group.counters, "tower_upgrades" if level else "module_equips")
		for key in (["tower_level"] if level else ["modules_on_tower","distinct_module_kinds","same_module_kind"]):
			_watch(facts, group.maxima, key)
	if not level: _watch(facts, stats.seen, "module_kinds")
	var badges := ["SD_FIRST_UPGRADE","SD_TOWER_FIVE"] if level else ["SD_FIRST_MODULE","SD_FIVE_SOCKETS","SD_STACK_MODULES","SD_THREE_EFFECTS"]
	for key in badges: _watch(facts, stats.earned, key)
	return facts

func _watch(facts: Array[Dictionary], target: Dictionary, key: String) -> void:
	var value: Variant = target.get(key)
	facts.append({"target":target, "key":key, "before":value.duplicate() if value is Array else value})

func _stamp(run, tower: Dictionary) -> Array:
	return [run.phase, run.round_no, run.timer, run.battle_time, run.credits, tower.id, tower.level,
		run.items.map(func(item): return item.id), tower.attachments.map(func(item): return item.id)]

func edit(run, cell: int, method: String, args: Array) -> Dictionary:
	if not method in ["equip_item","unequip_item","upgrade_tower"] or args.size() != (1 if method == "upgrade_tower" else 2) or args[0] != cell or not run.towers.has(cell):
		return {"ok":false,"message":"Select a tower first."}
	if not _edits.is_empty() and not can_undo(run): clear()
	var tower: Dictionary = run.towers[cell]
	var entry := {"run":run, "cell":cell, "tower":tower, "method":method, "stats":run.achievement_stats,
		"round_stats":run.achievement_stats.current_round, "credits":run.credits, "level":tower.level, "facts":[]}
	if method == "equip_item": entry.index = run._item_index(args[1])
	elif method == "unequip_item": entry.index = args[1]
	var watched := _fact_changes(run.achievement_stats, method)
	var result: Dictionary = run.callv(method, args)
	if not result.ok: return result
	for fact in watched:
		var value: Variant = fact.target.get(fact.key)
		if value == fact.before: continue
		fact.after = value.duplicate() if value is Array else value
		entry.facts.append(fact)
	entry.stamp = _stamp(run, tower)
	entry.item = result.get("item")
	_edits.append(entry)
	return result

func can_undo(run) -> bool:
	if _edits.is_empty(): return false
	var entry: Dictionary = _edits.back()
	if entry.run != run or not is_same(run.towers.get(entry.cell), entry.tower): return false
	if not is_same(run.achievement_stats, entry.stats) or not is_same(run.achievement_stats.current_round, entry.round_stats): return false
	if entry.stamp != _stamp(run, entry.tower): return false
	if entry.method == "equip_item" and not is_same(entry.tower.attachments.back(), entry.item): return false
	if entry.method == "unequip_item" and not is_same(run.items.back(), entry.item): return false
	for fact in entry.facts:
		if fact.target.get(fact.key) != fact.after: return false
	return true

func undo(run) -> Dictionary:
	if not can_undo(run):
		clear()
		return {"ok":false,"message":"No recent change to undo."}
	var entry: Dictionary = _edits.pop_back()
	match entry.method:
		"equip_item":
			run.items.insert(entry.index, entry.tower.attachments.pop_back())
		"unequip_item":
			entry.tower.attachments.insert(entry.index, run.items.pop_back())
		"upgrade_tower":
			entry.tower.level = entry.level
			run.credits = entry.credits
	for fact in entry.facts:
		if fact.before == null: fact.target.erase(fact.key)
		else: fact.target[fact.key] = fact.before
	return {"ok":true,"cell":entry.cell,"message":"Undone · Tower %d" % entry.tower.number}
