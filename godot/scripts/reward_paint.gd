extends RefCounted
## Shared, virtual 1280 × 800 canvas for the between-wave screens.
## Chest and bottle textures are baked from ChestStage and BoostIcon so the
## same transparent voxel art works in the lightweight renderer and in 3D.
const TrayIcons = preload("res://scripts/tray_icons.gd")
const Loot = preload("res://scripts/loot.gd")

const MINT := Color("85f5ca")
const TEXT := Color("fff8eb")
const MUTED := Color("b8c8d9")
const INK := Color("091923")
const GOLD := Color("ffbc73")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const LEFT := HORIZONTAL_ALIGNMENT_LEFT
const PAGE := 4
const ART := {
	"common": preload("res://assets/rewards/common.png"),
	"uncommon": preload("res://assets/rewards/uncommon.png"),
	"rare": preload("res://assets/rewards/rare.png"),
	"epic": preload("res://assets/rewards/epic.png"),
	"legendary": preload("res://assets/rewards/legendary.png"),
	"island": preload("res://assets/rewards/island.png"),
	"harvest": preload("res://assets/rewards/harvest.png"),
	"overclock": preload("res://assets/rewards/overclock.png"),
	"overcharge": preload("res://assets/rewards/overcharge.png"),
	"freeze": preload("res://assets/rewards/freeze.png"),
	"repair": preload("res://assets/rewards/repair.png"),
	"fragment": preload("res://assets/rewards/fragment.svg"),
	"vitality": preload("res://assets/rewards/vitality.png"),
	"salvage": preload("res://assets/rewards/salvage.png"),
	"upgrade": preload("res://assets/rewards/upgrade.png")
}

var canvas: Control
var _bold := FontVariation.new()
var _halo := GradientTexture2D.new()

func _init(owner: Control) -> void:
	canvas = owner
	_bold.base_font = ThemeDB.fallback_font
	_bold.spacing_glyph = 1
	_halo.width = 128
	_halo.height = 128
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5,0.5)
	_halo.fill_to = Vector2(1.0,0.5)
	_halo.gradient = Gradient.new()
	_halo.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])

func name_for(kind: String) -> String:
	return str(Loot.EFFECT_NAMES.get(kind,kind.capitalize()))

func tint(kind: String) -> Color:
	return Color(str(Loot.KIND_COLORS.get(kind,"85f5ca")))

func effect(item: Dictionary) -> String:
	# The full descriptions live in Loot. These single lines fit the tray,
	# reveal and slot prizes even with end-of-campaign Legendary rolls.
	var power := float(item.get("power",1.0))
	match str(item.get("kind","")):
		"rapid": return "+%d%% fire rate" % roundi(20 * power)
		"electric": return "1 jump" if power < 1.0 else "%d jumps" % mini(7,1 + floori(power))
		"frost": return "%d%% slow · 2s" % roundi(minf(70,18 * power))
		"blast": return "%d%% splash" % roundi(minf(300,35 * power))
		"venom": return "%d%% per sec · 3s" % roundi(30 * power)
		"range": return "+%.2f tiles" % (0.28 * power)
		"power": return "+%d%% damage" % roundi(25 * power)
		"gravity": return "%.2f tile pull" % minf(0.8,0.14 * power)
		"nova": return "%d%% pulse" % roundi(minf(250,20 * power))
		"overclock": return "2× fire rate · 20s"
		"overcharge": return "+60% damage · 20s"
		"freeze": return "60% slow · 12s"
		"repair": return "Up to +10 core health"
	return ""

func panel(rect: Rect2, fill: Color, edge := Color.TRANSPARENT, radius := 14, width := 2) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width if edge.a > 0 else 0)
	box.set_corner_radius_all(radius)
	canvas.draw_style_box(box,rect)

func text(rect: Rect2, label: String, px: int, color := TEXT, align := LEFT, bold := true) -> void:
	if label.is_empty() or rect.size.x <= 0: return
	var font: Font = _bold if bold else ThemeDB.fallback_font
	while px > 11 and font.get_string_size(label,LEFT,-1,px).x > rect.size.x:
		px -= 1
	var baseline := rect.position + Vector2(0,(rect.size.y - font.get_height(px)) * 0.5 + font.get_ascent(px))
	canvas.draw_string(font,baseline.round(),label,align,rect.size.x,px,color)
	if bold:
		canvas.draw_string(font,baseline.round()+Vector2(maxf(1,px/40.0),0.0),label,align,rect.size.x,px,color)

func art(rect: Rect2, kind: String, alpha := 1.0) -> void:
	var tex: Texture2D = ART.get(kind) if ART.has(kind) else TrayIcons.icon(kind)
	if not tex: return
	var dim := tex.get_size()
	dim *= minf(rect.size.x/dim.x, rect.size.y/dim.y)
	var fitted := Rect2(rect.get_center() - dim * 0.5, dim)
	if dim.x > 56:
		canvas.draw_texture_rect(tex,Rect2(fitted.position + Vector2(0,5),dim),false,Color(0.02,0.06,0.11,0.28*alpha))
	canvas.draw_texture_rect(tex,fitted,false,Color(1,1,1,alpha))

func card(rect: Rect2, accent: Color, active := false, hover := false, dim := false) -> void:
	var edge := Color("182e42").lerp(accent,0.38)
	var fill := Color("252632") if accent == GOLD else Color("122537")
	if dim:
		fill = Color("111c30")
		edge = Color("46596e")
	if hover:
		fill = Color("1e3949")
		edge = MINT
	if active:
		fill = Color("113534")
		edge = Color("cdffef")
		panel(rect.grow(2),Color(MINT,0.30))
	else:
		panel(Rect2(rect.position + Vector2(0,5),rect.size),Color("040e1fbc"))
	panel(rect,fill,edge,14,3 if active else 2)
	if not dim:
		canvas.draw_texture_rect(_halo,rect.grow(-3),false,Color(MINT if active else accent,0.20 if active else 0.14))

func key(center: Vector2, label: String, diameter := 34) -> void:
	var w := diameter * (1.0 if label.length() <= 1 else (1.25 if label.length() == 2 else (label.length()+1) * 0.4))
	var r := Rect2(center - Vector2(w,diameter)*0.5, Vector2(w,diameter))
	panel(r,INK,Color.TRANSPARENT,diameter / 2)
	var tone: Color = {"A":MINT,"B":Color("ff9d90"),"X":Color("95d0ff"),"Y":GOLD}.get(label,TEXT)
	text(r.grow(-2),label,roundi(diameter * 0.60),tone,CENTER)

func tick(center: Vector2, diameter := 30) -> void:
	canvas.draw_circle(center,diameter*0.5,MINT,true,-1,true)
	var pts := PackedVector2Array([center+Vector2(-0.22,0.0)*diameter,center+Vector2(-0.07,0.16)*diameter,center+Vector2(0.23,-0.18)*diameter])
	canvas.draw_polyline(pts,INK,diameter * 0.085,true)

func _spark(center: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(center+Vector2.from_angle(i * PI/4.0) * radius * (1.0 if i%2 == 0 else 0.37))
	canvas.draw_colored_polygon(points,color)

func bg() -> void:
	canvas.draw_rect(Rect2(0,0,1280,800),Color("0d1829"))
	canvas.draw_texture_rect(_halo,Rect2(265,-420,1350,1310),false,Color("304663a1"))
	for i in 76:
		var pos := Vector2((i*337+158)%1280,(i*271+73)%800)
		_spark(pos,float(1+i%4),Color(MUTED,0.13+0.06*(i%5)))

static func reward_rect(slot: int, visible_count := PAGE) -> Rect2:
	var count := clampi(visible_count,1,PAGE)
	var width := 282.0 if count == PAGE else 330.0
	var x0 := (1280.0-count*(width+16)+16)*0.5
	return Rect2(x0+slot*(width+16),413,width,239)

static func prev_rect() -> Rect2:
	return Rect2(1038,357,55,49)

static func next_rect() -> Rect2:
	return Rect2(1173,357,55,49)

func rewards(data: Dictionary) -> void:
	var chests: Array = data.get("chests",[])
	var selected: Array = data.get("selected",[])
	var found: Array = data.get("rewards",[])
	var opened := not found.is_empty()
	var entries := found if opened else chests
	var offset := int(data.get("start",0))
	var visible := clampi(entries.size()-offset,0,PAGE)
	var elapsed := float(data.get("time",10.0))
	_hero(data, found, elapsed)
	if entries.is_empty():
		panel(Rect2(52,404,1176,230),Color("122537"),Color("38556c"))
		art(Rect2(150,437,148,148),"fragment")
		text(Rect2(328,461,825,48),"All chests opened",34)
		text(Rect2(328,521,825,34),"Your gear and remaining fragments carry over.",22,MUTED,LEFT,false)
		return
	var funds := int(data.get("fragments",0))
	var cost := 0
	var min_cost := 1000000
	for chest: Dictionary in chests:
		if selected.has(chest.id): cost += int(chest.cost)
		min_cost = mini(min_cost,int(chest.cost))
	var heading := "Added to your run" if opened else "Choose chests to open"
	var summary := "%d of %d fragments   ·   %d left after opening" % [cost,funds,funds-cost]
	if opened or min_cost > funds:
		summary = "%d sealed" % chests.size() if not chests.is_empty() else "All chests opened"
		if not chests.is_empty():
			if min_cost > funds:
				var shortfall := min_cost-funds
				summary += "   ·   %d more fragment%s needed" % [shortfall,"" if shortfall == 1 else "s"]
			else:
				summary += "   ·   Ready to open"
		if not opened: heading = "Saved chests"
	var pages := ceili(entries.size()/float(PAGE))
	var right := 1228
	if pages > 1:
		right = 1016
		for prev in [true,false]:
			var target := prev_rect() if prev else next_rect()
			var enabled := offset > 0 if prev else offset+PAGE < entries.size()
			panel(target,Color("18313e") if enabled else INK,Color("456578") if enabled else Color("32475a"),10)
			text(target,"‹" if prev else "›",34,TEXT if enabled else Color("66798f"),CENTER)
		text(Rect2(1095,357,76,49),"%d / %d" % [offset/PAGE+1,pages],18,MUTED,CENTER)
	text(Rect2(52,354,387,50),heading,24)
	text(Rect2(447,354,right-447,50),summary,20,MUTED,RIGHT,false)
	for i in visible:
		var entry: Dictionary = entries[offset+i]
		var r := reward_rect(i,visible)
		var focused := i == int(data.get("focus",-1))
		var hovered := i == int(data.get("hover",-1))
		if opened:
			_item_card(r,entry,focused,hovered,elapsed-i*0.065)
		else:
			_chest_card(r,entry,selected.has(entry.id),focused,hovered)

func _hero(data: Dictionary, found: Array, elapsed: float) -> void:
	var damage := int(data.get("damage",0))
	var heading := str(data.get("title",""))
	if heading.is_empty(): heading = "Perfect defense" if damage == 0 else "Wave cleared"
	var subtitle := str(data.get("subtitle",""))
	if subtitle.is_empty(): subtitle = "%d damage taken" % damage
	var badge := Vector2(81,159)
	var corners := PackedVector2Array()
	for i in 4: corners.append(badge + Vector2.from_angle(i*PI/2.0)*11)
	canvas.draw_colored_polygon(corners,MINT)
	tick(badge,16)
	text(Rect2(101,141,575,36),"ROUND %d CLEAR" % int(data.get("round",1)),19,MINT)
	text(Rect2(69,171,659,88),heading,66)
	art(Rect2(68,267,36,36),"credit")
	text(Rect2(111,263,143,44),"+%d credits" % int(data.get("credits",0)),23,GOLD)
	canvas.draw_rect(Rect2(266,273,2,24),Color("43647a"))
	text(Rect2(284,263,461,44),subtitle,23,MUTED,LEFT,false)
	var opening := not found.is_empty()
	var best: Dictionary = {}
	for item: Dictionary in found:
		if best.is_empty() or Loot.rarity_index(item.rarity) > Loot.rarity_index(best.rarity):
			best = item
	var glow := MINT if not opening else Loot.rarity_color(best.rarity)
	canvas.draw_texture_rect(_halo,Rect2(677,89,505,272),false,Color(glow,0.17))
	for i in 19:
		_spark(Vector2(728+(i*173)%402,101+(i*103)%248),2.0+i%5,Color(GOLD if i%2 else MINT,0.42))
	if not opening or elapsed < 0.10:
		var bounce := 12.0*sin(elapsed*PI/0.10) if opening else 0.0
		art(Rect2(709,40-bounce,440,314),"island")
		return
	var t := clampf((elapsed-0.10)/0.35,0.0,1.0)
	var rise := 1.0 - (1.0-t)*(1.0-t)
	art(Rect2(738,91-9*sin(t*PI),382,270),"harvest")
	var side := 98.0*(rise+0.14*sin(t*PI))
	var center := Vector2(940,234-47*rise-14*sin(t*PI))
	canvas.draw_texture_rect(_halo,Rect2(center-Vector2(94,94),Vector2(188,188)),false,Color(glow,0.75))
	if side > 1.0: art(Rect2(center-Vector2.ONE*side*0.5,Vector2.ONE*side),best.kind)
	var legendary: bool = best.rarity == "legendary"
	var duration := 1.14 if legendary else 0.82
	var f := clampf((elapsed-0.10)/duration,0.0,1.0)
	if f >= 1.0: return
	# Seed-free burst. Repainting the animation must never alter future loot.
	for i in (46 if legendary else 25):
		var direction := Vector2.from_angle(i*2.4)
		var pos := Vector2(935,208)+direction*Vector2(1.6,0.8)*(41+i%8*12)*sqrt(f)
		pos.y += 110.0*f*(f-0.88)
		var color := Color([glow,MINT,GOLD,TEXT][i%4],1.0-f)
		if i%4 == 0: _spark(pos,9.0*(1.0-f),color)
		else: canvas.draw_rect(Rect2(pos,Vector2.ONE*(4+i%5)),color)

func _chest_card(r: Rect2, chest: Dictionary, selected: bool, focused: bool, hovered: bool) -> void:
	var tone: Color = Loot.rarity_color(chest.rarity)
	var cost := "%d fragments" % int(chest.cost)
	card(r,tone,focused,hovered,not selected)
	text(Rect2(r.position+Vector2(19,13),Vector2(r.size.x-75,30)),"SELECTED" if selected else "SAVED",15,tone)
	var center := Vector2(r.end.x-30,r.position.y+28)
	if selected:
		tick(center,24)
	else:
		var box := Rect2(center-Vector2(13,13),Vector2(26,26))
		panel(box,INK,Color.TRANSPARENT,6)
		text(box,"–",17,MUTED,CENTER)
	var x := r.get_center().x
	art(Rect2(x-81,r.position.y+20,162,140),chest.rarity,1.0 if selected else 0.65)
	text(Rect2(r.position.x+8,r.position.y+158,r.size.x-16,38),chest.rarity.capitalize()+" chest",26,TEXT,CENTER)
	var w := ThemeDB.fallback_font.get_string_size(cost,LEFT,-1,19).x
	art(Rect2(x-w*0.5-12,r.position.y+198,22,22),"fragment")
	text(Rect2(x-w*0.5+14,r.position.y+193,w+4,33),cost,19,tone,LEFT,false)

func _item_card(r: Rect2, item: Dictionary, focused: bool, hovered: bool, elapsed: float) -> void:
	var kind: String = item.kind
	var boost: bool = item.type == "consumable"
	var tone := tint(kind)
	var tier := Loot.rarity_color(item.rarity)
	var title: String = "ONE USE" if boost else item.rarity.to_upper()+" MODULE"
	card(r,GOLD if boost else tone,focused,hovered)
	text(Rect2(r.position+Vector2(18,14),Vector2(r.size.x-67,30)),title,15,GOLD if boost else tier)
	text(Rect2(r.end.x-45,r.position.y+12,32,33),"›",22,MUTED,CENTER)
	var t := clampf(elapsed/0.35,0.0,1.0)
	var size := 125.0*(0.56+0.44*t+0.17*sin(t*PI))
	var center := Vector2(r.get_center().x,r.position.y+98+7*(1.0-t))
	art(Rect2(center-Vector2.ONE*size*0.5,Vector2.ONE*size),kind,0.45+0.55*t)
	text(Rect2(r.position.x+9,r.position.y+158,r.size.x-18,38),name_for(kind),26,TEXT,CENTER)
	text(Rect2(r.position.x+9,r.position.y+194,r.size.x-18,32),effect(item),20,tone,CENTER,false)
