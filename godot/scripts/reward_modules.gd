extends RefCounted
## Stable grid of effects. Ownership stays in the run. This panel never moves
## fitted copies or rewrites their IDs when sorting, pinning or inspecting loot.
const Paint = preload("res://scripts/reward_paint.gd")
const Tray = preload("res://scripts/quick_tray.gd")
const Loot = preload("res://scripts/loot.gd")
const BOOSTS = ["overclock", "repair", "freeze", "overcharge"]
const TIPS = {
	"rapid":["Use on a tower that covers a long", "stretch of the path."],
	"frost":["Slow runners at the first bend so more", "towers get a shot."],
	"blast":["Hit a whole group with splash damage", "as it rounds the corner."],
	"range":["Reach a second stretch of the path", "with one tower."],
	"electric":["Let lightning jump between enemies", "in a crowded lane."],
	"power":["Hit harder with a tower set to target", "the strongest enemy."],
	"venom":["Poison near the entrance for the full", "three seconds of damage."],
	"gravity":["Pull runners back at a bend.", "Bosses resist the pull."],
	"nova":["Deal extra damage around the tower.", "Try one inside a tight bend."],
	"overclock":["Double every tower’s fire rate", "for 20 seconds."],
	"repair":["Restore up to 10 core health.", "Each bottle works once."],
	"freeze":["Slow all enemies by 60%", "for 12 seconds."],
	"overcharge":["Boost every tower’s damage by 60%", "for 20 seconds."],
}
const PANEL := Rect2(711,221,517,445)
const MODE_SWITCH := Rect2(858,131,60,53)
const MODE_MODULES := Rect2(928,131,131,53)
const MODE_BOOSTS := Rect2(1063,131,159,53)
const DETAILS := Rect2(1052,473,147,53)
const ACTION := Rect2(744,536,451,64)
const DONE := Rect2(1064,238,143,52)
const PREV := Rect2(733,602,72,48)
const NEXT := Rect2(1132,602,72,48)
const PAGE := 6

var hints := {}
var rematch := false
var in_round := false
var hover := ""
var details := false
var boosts := false
var _run
var _round := -1
var _module := "frost"
var _boost := "overclock"
var _page := 0
var _stacks := {}
var _fresh := {}
var _boost_count := 0
var _module_count := 0

func refresh(run, new_items: Array = []) -> void:
	var reset: bool = not is_same(run,_run) or _round != run.round_no
	_run = run
	_round = run.round_no
	_stacks.clear()
	_fresh.clear()
	_boost_count = 0
	_module_count = 0
	for kind: String in Tray.KINDS + BOOSTS:
		_stacks[kind] = {"copies":[], "free":0, "rarities":{}, "best_free":{}}
	var new_ids := {}
	for value in new_items:
		new_ids[int(value.get("id",0) if value is Dictionary else value)] = true
	for item: Dictionary in run.items:
		_add(item,-1,new_ids)
	for cell: int in run.towers:
		for item: Dictionary in run.towers[cell].attachments:
			_add(item,cell,new_ids)
	for stack: Dictionary in _stacks.values():
		stack.copies.sort_custom(func(a,b):
			if a.item.power == b.item.power: return int(a.item.id) < int(b.item.id)
			return a.item.power > b.item.power)
		for copy: Dictionary in stack.copies:
			if copy.cell < 0:
				stack.best_free = copy.item
				break
	if reset:
		boosts = false
		_module = _initial(Tray.KINDS,run.pinned_kind if run.pinned_kind in Tray.KINDS else "frost")
		_boost = _initial(BOOSTS,"overclock")
		_close_details()
	if _stacks[selected_kind()].copies.is_empty(): _close_details()
	_page = mini(_page,_pages()-1)

func _add(item: Dictionary, cell: int, new_ids: Dictionary) -> void:
	var kind := str(item.get("kind",""))
	if not _stacks.has(kind): return
	var stack: Dictionary = _stacks[kind]
	stack.copies.append({"item":item,"cell":cell})
	if cell < 0: stack.free += 1
	stack.rarities[item.rarity] = int(stack.rarities.get(item.rarity,0)) + 1
	if kind in BOOSTS: _boost_count += 1
	else: _module_count += 1
	if new_ids.has(int(item.id)): _fresh[kind] = true

func _initial(kinds: Array, preferred: String) -> String:
	if _stacks[preferred].free or (not rematch and not in_round and not _stacks[preferred].copies.is_empty()): return preferred
	for kind: String in kinds:
		if _stacks[kind].free: return kind
	for kind: String in kinds:
		if not _stacks[kind].copies.is_empty(): return kind
	return preferred

func selected_kind() -> String:
	return _boost if boosts else _module

func inspect(kind: String) -> void:
	if kind in BOOSTS:
		boosts = true
		_boost = kind
	elif kind in Tray.KINDS:
		boosts = false
		_module = kind
	else: return
	_close_details()

func _close_details() -> void:
	details = false
	_page = 0

func _pages() -> int:
	return maxi(1,ceili(float(_stacks[selected_kind()].copies.size())/PAGE))

func navigate(direction: Vector2i) -> void:
	if details:
		_page = posmod(_page + direction.x + direction.y,_pages())
		return
	var kinds: Array = BOOSTS if boosts else Tray.KINDS
	var n := 2 if boosts else 3
	var index := kinds.find(selected_kind())
	var col := posmod(index % n + direction.x, n)
	var row := posmod(index / n + direction.y, n)
	inspect(kinds[row*n+col])

func _tile(index: int) -> Rect2:
	if boosts:
		return Rect2(52 + (index%2)*323,221 + (index/2)*228,312,217)
	return Rect2(52 + (index%3)*215,221 + (index/3)*152,205,141)

func hit(point: Vector2) -> String:
	if MODE_SWITCH.has_point(point): return "x"
	if MODE_MODULES.has_point(point): return "modules"
	if MODE_BOOSTS.has_point(point): return "boosts"
	var kinds: Array = BOOSTS if boosts else Tray.KINDS
	for index in kinds.size():
		if _tile(index).has_point(point): return "select:"+kinds[index]
	if details:
		if DONE.has_point(point): return "lt"
		if _pages() > 1:
			if PREV.has_point(point): return "older"
			if NEXT.has_point(point): return "newer"
	elif not boosts and DETAILS.has_point(point) and not _stacks[_module].copies.is_empty():
		return "lt"
	elif ACTION.has_point(point):
		return _primary()
	return ""

# The host revalidates and commits every inventory mutation. A button's key
# identifies the item or effect at press time, even if the view later changes.
func _primary() -> String:
	var kind := selected_kind()
	var stack: Dictionary = _stacks[kind]
	if not boosts:
		if _run.pinned_kind == kind: return "pin:"
		if stack.copies.is_empty() or ((rematch or in_round) and stack.free == 0): return ""
		return "pin:"+kind
	if stack.free == 0: return ""
	if kind == "repair":
		if rematch or _run.health >= _run.max_health: return ""
	elif _run.phase != "battle": return ""
	return "use:"+str(int(stack.best_free.id))

func activate(action: String) -> String:
	match action:
		"b":
			if not details: return "rewards"
			_close_details()
		"x","boosts","modules":
			boosts = not boosts if action == "x" else action == "boosts"
			_close_details()
		"lt":
			if details: _close_details()
			elif not boosts and not _stacks[_module].copies.is_empty(): details = true
		"older","newer":
			if details: navigate(Vector2i.LEFT if action == "older" else Vector2i.RIGHT)
		"a":
			if not details: return _primary()
			_close_details()
		_:
			if action.begins_with("select:"): inspect(action.trim_prefix("select:"))
			elif action.is_valid_int():
				var kinds: Array = BOOSTS if boosts else Tray.KINDS
				var index := int(action)-1
				if index >= 0 and index < kinds.size(): inspect(kinds[index])
			elif not details and action == _primary(): return action
	return ""

func footer() -> Dictionary:
	var primary := "Pin " + str(Loot.EFFECT_NAMES[_module])
	if _run.pinned_kind == _module: primary = "Unpin " + str(Loot.EFFECT_NAMES[_module])
	if boosts: primary = "Use " + str(Loot.EFFECT_NAMES[_boost])
	if details: primary = "Done"
	var owned := 0
	for kind: String in Tray.KINDS:
		if not _stacks[kind].copies.is_empty(): owned += 1
	var caption := "%d module%s  ·  %d/9 effects" % [_module_count,"" if _module_count == 1 else "s",owned]
	var note := "Quick Tray fits the strongest available copy first."
	if boosts:
		caption = "%d boost%s" % [_boost_count,"" if _boost_count == 1 else "s"]
		note = "Use a bottle once to help your whole defense."
	return {"caption":caption,"note":note,"primary":primary,"disabled":not details and _primary().is_empty()}

func _key(key: String) -> String:
	return str(hints.get(key,key))

func draw(p: Paint) -> void:
	p.text(Rect2(52,113,800,31),"ROUND %d    /    YOUR GEAR" % _round,18,Paint.MINT)
	p.text(Rect2(52,140,800,59),"One-use boosts" if boosts else "Tower modules",47)
	p.panel(Rect2(922,125,306,65),Color("081623"),Color("325064"),13,1)
	for choice: String in ["modules","boosts"]:
		var active := boosts == (choice == "boosts")
		var box := MODE_BOOSTS if choice == "boosts" else MODE_MODULES
		if active or hover == choice: p.panel(box,Color("214939") if active else Color("1c3442"),Color.TRANSPARENT,10,0)
		var title := "Boosts  ×%d" % _boost_count if choice == "boosts" else "Modules"
		p.text(box.grow(-5),title,20,Paint.MINT if active else Paint.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	p.key(MODE_SWITCH.get_center(),_key("X"),34 if _key("X").length() <= 2 else 24)
	var kinds: Array = BOOSTS if boosts else Tray.KINDS
	for index in kinds.size():
		_draw_tile(p,kinds[index],index)
	var tint: Color = p.tint(selected_kind())
	p.panel(PANEL,Color("102433").lerp(tint,.045),Color("415e71"),18,2)
	if details: _draw_details(p)
	else: _draw_summary(p,tint)

func _draw_tile(p: Paint, kind: String, index: int) -> void:
	var box := _tile(index)
	var total: int = _stacks[kind].copies.size()
	var selected := kind == selected_kind()
	p.card(box,p.tint(kind),selected,hover == "select:"+kind,total == 0 and not selected)
	var side := 125 if boosts else 86
	var center := box.get_center()
	p.art(Rect2(center.x-side*.5,box.position.y+(22 if boosts else 13),side,side),kind,1.0 if total else .28)
	var title := Rect2(box.position.x+5,box.end.y-(65 if boosts else 43),box.size.x-10,33)
	p.text(title,p.name_for(kind),25 if boosts else 22,Paint.TEXT if total else Paint.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	var mark := "PIN" if _run.pinned_kind == kind else "NEW" if _fresh.has(kind) else str(index+1)
	p.text(Rect2(box.position.x+12,box.position.y+10,40,26),mark,15,Paint.MINT if mark in ["PIN","NEW"] else Paint.MUTED)
	var count_box := Rect2(box.end.x-56,box.position.y+10,45,26)
	p.panel(count_box,Paint.INK,Color.TRANSPARENT,6,0)
	p.text(count_box.grow(-2),"×%d" % total,16,Paint.TEXT if total else Paint.MUTED,HORIZONTAL_ALIGNMENT_CENTER)

func _draw_summary(p: Paint, tint: Color) -> void:
	var kind := selected_kind()
	var stack: Dictionary = _stacks[kind]
	var total: int = stack.copies.size()
	var item: Dictionary = stack.copies[0].item if total else {}
	# Campaign boards return fitted copies. A trial rematch keeps them fitted.
	if (rematch or in_round) and not stack.best_free.is_empty(): item = stack.best_free
	var tag := "SINGLE USE" if boosts else "NOT OWNED"
	if not boosts and total:
		tag = str(item.rarity).to_upper()+"  ·  "+("BEST FREE" if (rematch or in_round) and stack.free else "BEST COPY")
	p.text(Rect2(744,244,312,32),tag,17,tint)
	p.text(Rect2(744,277,312,58),p.name_for(kind),45)
	p.art(Rect2(1062,229,147,147),kind,1.0 if total else .38)
	var effect: String = p.effect(item) if total else "Open chests to find one."
	p.text(Rect2(744,336,309,41),effect,23,tint if total else Paint.MUTED)
	p.panel(Rect2(744,395,451,1),Color("385668"),Color.TRANSPARENT,0,0)
	for line in 2:
		p.text(Rect2(744,408+line*28,451,28),TIPS[kind][line],20,Paint.MUTED,HORIZONTAL_ALIGNMENT_LEFT,false)
	if boosts:
		p.text(Rect2(744,475,451,46),"%d available" % total,20,Paint.MINT)
	elif total:
		_draw_counts(p,stack)
		p.key(Vector2(1082,499),_key("LT"),30 if _key("LT").length() <= 2 else 22)
		p.text(Rect2(1111,473,85,53),"Details ›",18,Paint.TEXT if hover=="lt" else Paint.MINT,HORIZONTAL_ALIGNMENT_CENTER)
	_draw_action(p,stack,total)

func _draw_counts(p: Paint, stack: Dictionary) -> void:
	var counts: Dictionary = stack.rarities
	var labels := {}
	for t in range(Loot.RARITIES.size()-1,-1,-1):
		var rarity: String = Loot.RARITIES[t]
		if counts.has(rarity): labels[rarity] = "%s %s" % [counts[rarity],rarity.capitalize()]
	var compact := labels.size() > 3
	for row in (2 if compact else 1):
		var tiers := labels.keys().slice(row*3,row*3+3)
		var left := 744.0
		var units := 0
		for tier in tiers: units += labels[tier].length()+1
		# "Uncommon" needs more room than "Rare", especially on later waves.
		var scale := minf(12.0,(306.0-6*tiers.size())/units)
		for tier in tiers:
			var width: float = scale*(labels[tier].length()+1)
			var chip := Rect2(left,474+row*27 if compact else 484,width,25 if compact else 31)
			p.panel(chip,Paint.INK,Color.TRANSPARENT,6,0)
			p.text(chip.grow(-2),labels[tier],16,Loot.rarity_color(tier),HORIZONTAL_ALIGNMENT_CENTER,false)
			left += width+6

func _draw_action(p: Paint, stack: Dictionary, total: int) -> void:
	var data := footer()
	var note := "Opens Quick Tray on this effect next round."
	var primary: String = data.primary
	if not total:
		primary = "None available"
		note = "Earn more chests by defending the core."
	elif boosts:
		note = "Each bottle works once."
		if _boost == "repair":
			if data.disabled: primary = "Full core on rematch" if rematch else "Core at full health"
		elif data.disabled: primary = "Battle only"
	elif (rematch or in_round) and not stack.free:
		if data.disabled: primary = "All copies fitted"
		note = "Return a fitted copy to use it on another tower." if in_round else "Fitted copies stay on their towers for the rematch."
	elif total > stack.free:
		note = "%d free · %d fitted  /  %s" % [stack.free,total-stack.free,"Fitted copies stay in place." if rematch or in_round else "All return next round."]
	elif _run.pinned_kind == _module:
		note = "First in Quick Tray on your next tower."
	elif in_round: note = "Opens Quick Tray on this effect."
	elif rematch: note = "Opens Quick Tray on this effect in the rematch."
	var color := Color("214052") if data.disabled else Paint.MINT.lightened(.17) if hover==_primary() else Paint.MINT
	if not data.disabled: p.panel(Rect2(ACTION.position+Vector2(0,5),ACTION.size),Color("33896e"),Color.TRANSPARENT,13,0)
	p.panel(ACTION,color,Color("415e71") if data.disabled else Color("aaffdc"),13)
	var label_box := ACTION
	if not data.disabled:
		var label_width := ThemeDB.fallback_font.get_string_size(primary,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x+primary.length()+8
		var key_width := 34 if _key("A").length() == 1 else 80
		var left := ACTION.get_center().x-(key_width+14+label_width)*0.5
		p.key(Vector2(left+key_width*0.5,ACTION.get_center().y),_key("A"),34)
		label_box = Rect2(left+key_width+14,ACTION.position.y,label_width,ACTION.size.y)
	p.text(label_box,primary,24,Paint.MUTED if data.disabled else Paint.INK,HORIZONTAL_ALIGNMENT_CENTER)
	p.text(Rect2(740,610,459,32),note,18,Paint.MUTED,HORIZONTAL_ALIGNMENT_CENTER,false)

func _draw_details(p: Paint) -> void:
	var stack: Dictionary = _stacks[_module]
	var copies: Array = stack.copies
	p.text(Rect2(737,235,316,42),p.name_for(_module)+" copies",30)
	p.text(Rect2(737,277,315,32),"%d free   ·   %d fitted" % [stack.free,copies.size()-stack.free],18,Paint.MUTED)
	p.panel(DONE,Color("234655") if hover == "lt" else Color("18313e"),Color("456578"),11)
	p.key(Vector2(1097,264),_key("LT"),30 if _key("LT").length() <= 2 else 22)
	p.text(Rect2(1123,238,76,52),"Done",18,Paint.MINT,HORIZONTAL_ALIGNMENT_CENTER)
	for i in PAGE:
		var index := _page*PAGE+i
		if index >= copies.size(): break
		var copy: Dictionary = copies[index]
		var item: Dictionary = copy.item
		var cell: int = copy.cell
		var y := 319+45*i
		var label := "Free" if cell < 0 else "Fitted R%d C%d" % [cell/9+1,cell%9+1]
		p.panel(Rect2(732,y,475,40),Color("0a1c2c"),Color.TRANSPARENT,7,0)
		p.text(Rect2(742,y,102,40),str(item.rarity).capitalize(),17,Loot.rarity_color(item.rarity))
		p.text(Rect2(848,y,69,40),"%.2f×" % item.power,16,Paint.TEXT)
		p.text(Rect2(916,y,165,40),p.effect(item),17,Paint.TEXT)
		p.text(Rect2(1088,y,110,40),label,17,Paint.MINT if cell < 0 else Paint.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
	if _pages() > 1:
		p.panel(PREV,Color("234655") if hover=="older" else Color("18313e"),Color("456578"),10)
		p.panel(NEXT,Color("234655") if hover=="newer" else Color("18313e"),Color("456578"),10)
		p.text(PREV,"‹",32,Paint.MINT,HORIZONTAL_ALIGNMENT_CENTER)
		p.text(NEXT,"›",32,Paint.MINT,HORIZONTAL_ALIGNMENT_CENTER)
		p.text(Rect2(807,602,319,48),"Page %d / %d" % [_page+1,_pages()],20,Paint.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		p.text(Rect2(730,602,480,48),"Strongest first",18,Paint.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
