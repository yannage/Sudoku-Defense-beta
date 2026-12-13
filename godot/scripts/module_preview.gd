extends RefCounted
## Compare against the actual build. Previewing a swap never detaches the old
## module or changes the run, even while hovering between two cards.
const Strategy = preload("res://scripts/strategy_feedback.gd")

static func _value(run, cell: int, stats: Dictionary, kind: String) -> String:
	var power := float(stats.effects.get(kind,0))
	match kind:
		"power": return "%.1f" % stats.damage
		"rapid": return "%.2f" % stats.attack_speed
		"range":
			if run.phase == "solve": return "%.2f" % stats.range
			return "%.1f" % Strategy.route_in_range(run.route,run.cell_position(cell),stats.range)
		"electric":
			if power <= 0.0: return "0"
			return "%d × %.1f" % [mini(7,1+floori(power)), stats.damage*minf(1.0,0.30+0.12*power)]
		"frost": return "%d%%" % roundi(minf(70,18*power))
		"venom": return "%.1f" % (stats.damage*0.30*power)
		"blast": return "%.1f" % (stats.damage*minf(3.0,0.35*power))
		"nova": return "%.1f" % (stats.damage*minf(2.5,0.20*power))
		"gravity": return "%.2f" % minf(0.8,0.14*power)
	return "–"

static func _delta(run, cell: int, before: Dictionary, after: Dictionary, kind: String) -> String:
	var label := str({"power":"Bolt damage","rapid":"Shots / sec","range":"Range (tiles)" if run.phase == "solve" else "Path in range",
		"electric":"Jumps × first hit","frost":"Slow","venom":"Poison / sec","blast":"Splash damage","nova":"Pulse damage","gravity":"Pull (tiles)"}.get(kind,"Effect"))
	var start := _value(run,cell,before,kind)
	var end := _value(run,cell,after,kind)
	if kind == "range" and run.phase != "solve":
		if start == end: return "Range %.2f → %.2f · same path" % [before.range,after.range]
		end += " tiles"
	if start == end: return "%s stays at %s" % [label,start]
	return "%s  %s → %s" % [label,start,end]

static func compare(run, cell: int, slot: int, incoming: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	if not run.towers.has(cell): return lines
	var tower: Dictionary = run.towers[cell].duplicate(true)
	var previous := ""
	if slot >= 0 and slot < tower.attachments.size():
		previous = str(tower.attachments[slot].kind)
		tower.attachments.remove_at(slot)
	if not incoming.is_empty(): tower.attachments.append(incoming)
	var before: Dictionary = run.tower_stats(cell)
	var after: Dictionary = run._stats_for_tower(tower)
	var next := str(incoming.get("kind",""))
	if not next.is_empty(): lines.append(_delta(run,cell,before,after,next))
	if not previous.is_empty() and previous != next: lines.append(_delta(run,cell,before,after,previous))
	return lines
