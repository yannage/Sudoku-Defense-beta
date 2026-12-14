extends "res://demo/demo_main.gd"
## Staged exclusively by build.py --private-test. The public project has no
## trial script, test profile, stocked inventory or route into these controls.

const TrialLoot = preload("res://scripts/loot.gd")
const TRIAL_SEED := 2046
const TRIAL_ROUNDS := [1, 5, 10, 15, 20, 25, 35, 45, 50]
const TRIAL_COUNTS := [0, 7, 18, 45]
const BossRoster = preload("res://scripts/wild_boss.gd")
const GARDENS := ["Meadow", "Mushroom Forest", "Autumn Woodland", "Moonlit Crystal Garden", "Ancient Sanctuary"]
# Only these isolated snapshots get example progression. Every starting
# board for a given wave receives the same core, family levels and supplies.
const LATE_START := {
	25: {"level":12, "family":2, "power":1, "cells":[32,39,55]},
	35: {"level":14, "family":3, "power":2, "cells":[32,39,55,62]},
	45: {"level":19, "family":5, "power":4, "cells":[23,32,58,61,30]},
	50: {"level":20, "family":5, "power":4, "cells":[46,30,51,23,67]},
}
const KIT := [
	"blast","range","frost","rapid","electric","power","gravity","nova",
	"blast","power","rapid","range","blast","power","electric","frost",
	"rapid","power","blast","range",
]
const TIPS := {
	1: "Watch for runners. Place Bloom at a bend to catch the whole pack.",
	5: "When the Burrower dives, defend the amber marker where it will surface.",
	10: "The Spore Mother splits when hit. Try splash damage to clear the swarm.",
	15: "Hit the Iron Snail from behind while its front armor is closed.",
	20: "The Strangler binds clusters of towers. Spread your strongest upgrades out.",
	25: "The Garden King digs, binds and scatters spores. Keep splash damage near the exit.",
	35: "The Spore Mother sheds three spores. Save a line of thorns for the swarm.",
	45: "Four towers can get caught in the vines. Give your best attackers room to breathe.",
	50: "The Garden King chains its attacks. Guard the dig marker and leave a tower watching the exit.",
}

var trial_round := 15
var trial_count := 18
var _in_trial := false
var _before_launch: Dictionary = {}
var _row_controls: Array = []
var _trial_play: Button
var _trial_warning: Label
var _trial_detail: Label
var _trial_region: Label

func _ready() -> void:
	super._ready()
	dock.closed.connect(_return_from_rewards,CONNECT_DEFERRED)
	if "--smoke-test" in OS.get_cmdline_user_args():
		print("SUDOKU_DEFENSE_BLOOM_PREVIEW_READY ", ProjectSettings.get_setting("application/config/version"))

func _show_menu(initial: bool = false) -> void:
	if has_active_run and not initial:
		_show_pause_menu()
		return
	_in_trial = false
	_before_launch.clear()
	var box := _modal(970,664)
	overlay.set_meta("trial_setup",true)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation",28)
	box.add_child(columns)
	_menu_art(columns,"ONE WAVE    /    ONE BLOOM")
	var setup := VBoxContainer.new()
	setup.add_theme_constant_override("separation",10)
	setup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(setup)
	setup.add_child(label("LUCKY SLOTS    /    PRIVATE DEMO    /    %s" % ProjectSettings.get_setting("application/config/version"),14,MINT))
	setup.add_child(label("Sudoku Defense",35,WHITE))
	_trial_warning = label("",18,WHITE)
	_trial_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_trial_warning.custom_minimum_size.y = 55
	setup.add_child(_trial_warning)
	_trial_play = button("",_start_trial,true)
	_trial_play.set_meta("menu_height",55)
	setup.add_child(_trial_play)
	_row_controls = [[_trial_play]]
	_trial_region = _add_picker(setup,"",TRIAL_ROUNDS,TRIAL_ROUNDS.map(func(n): return "%02d" % n),true)
	_add_picker(setup,"STARTING BOARD",TRIAL_COUNTS,["Solve","7 towers","18 towers","Full"],false)
	_trial_detail = label("",16,Color("bad0d5"))
	_trial_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_trial_detail.custom_minimum_size.y = 51
	setup.add_child(_trial_detail)
	_add_actions(setup,[button("Fresh board",_start_fresh_board),button("Guided wave",_start_demo_guide)])
	_add_actions(setup,[button("Settings",_show_settings.bind(true)),button("Quit demo",_request_quit)])
	var trial_controls := label(_controller_hint("D-pad choose    ·    A select    ·    Y play"),15,MUTED)
	setup.add_child(trial_controls)
	_update_trial()
	_trial_play.grab_focus()

func _add_actions(parent: VBoxContainer, actions: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	parent.add_child(row)
	for b: Button in actions:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	_row_controls.append(actions)

func _add_picker(parent: VBoxContainer, heading: String, values: Array, captions: Array, is_round: bool) -> Label:
	var title := label(heading,14,MINT)
	parent.add_child(title)
	var choices: Array = []
	for i in values.size():
		var b := button(captions[i],_select_option.bind(is_round,values[i]))
		b.set_meta("option",values[i])
		if is_round:
			b.tooltip_text = "%s  ·  %s" % [GARDENS[(values[i]-1)/10], BossRoster.info(values[i]).get("name","First rush")]
		b.set_meta("menu_height",48)
		choices.append(b)
	_add_actions(parent,choices)
	return title

func _select_option(is_round: bool, value: int) -> void:
	if is_round: trial_round = value
	else: trial_count = value
	_update_trial()

func _trial_name() -> String:
	return BossRoster.info(trial_round).get("name","First rush")

func _update_trial() -> void:
	_trial_play.text = "Play %02d    ·    %s" % [trial_round,_trial_name()]
	_trial_warning.text = TIPS[trial_round]
	_trial_region.text = "HARD SIEGE    /    ROUND    ·    " + str(GARDENS[(trial_round-1)/10]).to_upper()
	if trial_count == 0:
		_trial_detail.text = "Solve at your pace. Each correct answer grows a tower. Select Prepare defense when ready."
	else:
		_trial_detail.text = _controller_hint("B moves Bloom. LT + B changes shape. LT + Y toggles Overgrowth. One faster rush, +1 damage per leak.")
	for row in [1,2]:
		for b: Button in _row_controls[row]:
			var selected: bool = b.get_meta("option") == (trial_round if row == 1 else trial_count)
			b.set_meta("picked",selected)
			for state in ["normal","hover"]:
				if selected:
					var surface := UISkin.panel(Color("19483e"),MINT,6,6)
					surface.border_width_bottom = 5
					b.add_theme_stylebox_override(state,surface)
				else:
					UISkin.button(b)
					break

func _in_setup() -> bool:
	return menu_open and is_instance_valid(overlay) and overlay.get_meta("trial_setup",false)

func _controller_navigate(direction: Vector2i) -> void:
	if not _in_setup():
		super._controller_navigate(direction)
		return
	var focused := get_viewport().gui_get_focus_owner()
	for i in _row_controls.size():
		var options: Array = _row_controls[i]
		var index := options.find(focused)
		if index < 0: continue
		var next_row: int = clampi(i + direction.y,0,_row_controls.size()-1)
		var targets: Array = _row_controls[next_row]
		var column := clampi(index + direction.x,0,targets.size()-1)
		if direction.y != 0 and next_row in [1,2]:
			for j in targets.size():
				if targets[j].get_meta("picked",false): column = j
		targets[column].grab_focus()
		return
	_trial_play.grab_focus()

func _controller_action(action: String) -> void:
	if _in_setup() and action == "advance":
		# A quick launch uses the option under the player's thumb.
		var focus := get_viewport().gui_get_focus_owner()
		if _row_controls[1].has(focus): trial_round = focus.get_meta("option")
		elif _row_controls[2].has(focus): trial_count = focus.get_meta("option")
		_start_trial()
		return
	var targeting: bool = _in_trial and run.phase == "loot" and not armed_item.is_empty() and not menu_open
	super._controller_action(action)
	if targeting and action == "cancel": _return_from_rewards()

func _start_trial() -> void:
	if tutorial.active: tutorial.restore()
	_in_trial = true
	_before_launch.clear()
	run.new_run(TRIAL_SEED,{"mode":"freeplay","puzzle_difficulty":"medium","combat_difficulty":"hard","solve_pace":"untimed"})
	run.round_no = trial_round
	run.max_rounds = trial_round
	# Regenerate the actual round's puzzle, not the Round 1 puzzle with a new label.
	if trial_round != 1: run._new_board()
	var loot_rng := RandomNumberGenerator.new()
	loot_rng.seed = 55567 + trial_round
	if LATE_START.has(trial_round):
		var kit: Dictionary = LATE_START[trial_round]
		run.passives.power = kit.power
		for digit in range(1,10): run.family_levels[digit] = kit.family
	for i in trial_round / 5 * 2:
		var rarity := "uncommon"
		if i >= 8: rarity = "epic" if trial_round >= 45 else "rare"
		run.items.append(TrialLoot.make_item(loot_rng,rarity,trial_round,run._id(),KIT[i],true))
	# Match the campaign comparison's order so the 18-tower Round 15 trial
	# reproduces the route pictured in the design proposal.
	for i in 81:
		if run.towers.size() >= trial_count: break
		var cell := (i * 37) % 81
		if run.board[cell] == 0:
			run.place(cell,run.solution[cell])
	if trial_count > 0:
		_fit_trial_kit()
		# Let the opening volley start with grown towers. Skip synthetic solve VFX.
		run.update(0.8)
		run.advance_phase()
	run.drain_events()
	_enter_trial()

# Prebuilt examples use the same authored centers and gear at every solve
# budget. Missing plants fall back to the closest unassigned tower. Manual
# puzzles leave the same modules free so the player can choose their fit.
func _fit_trial_kit() -> void:
	if trial_round == 1: return
	var targets := [34,30,67] if trial_round == 20 else [32,39,55]
	var level: int = {5:2,10:5,15:10,20:12}.get(trial_round,1)
	if LATE_START.has(trial_round):
		targets = LATE_START[trial_round].cells
		level = LATE_START[trial_round].level
	var unassigned: Array[int] = _tower_cells()
	for index in targets.size():
		var center: Vector2 = run.cell_position(targets[index])
		var cell := -1
		var nearest := INF
		for candidate in unassigned:
			var distance: float = center.distance_squared_to(run.cell_position(candidate))
			if distance < nearest:
				cell = candidate
				nearest = distance
		if cell < 0: break
		unassigned.erase(cell)
		run.towers[cell].level = level if index == 0 else maxi(1,int(level * 0.8))
		if index > 0 and not LATE_START.has(trial_round): continue
		var sockets := ["blast","rapid","power"]
		if LATE_START.has(trial_round):
			sockets.append("range")
			sockets.append("frost" if index % 2 else "electric")
		for kind in sockets:
			for gear: Dictionary in run.items:
				if gear.kind == kind:
					run.equip_item(cell,gear.id)
					break

func _enter_trial() -> void:
	_cancel_camera_controls()
	_clear_wrong_guess_feedback()
	_close_controller_numbers()
	cleanup_fast = false
	reserve_mode = false
	armed_item = ""
	manual_pause = false
	selected_number = 0
	selected_cell = -1
	has_active_run = true
	dock.reset_for_run()
	world.setup(run)
	world.set_selected(-1,0)
	last_phase = run.phase
	_close_overlay()
	if run.phase == "solve":
		_select(_trial_first_blank(),false,false)
	else:
		_toast(_controller_hint("A Quick Tray    ·    B move Bloom    ·    LT + B shape    ·    Y launch") if controller_used else "Click a tower to fit modules or upgrade it. Choose a Bloom shape, then launch.")

func _trial_first_blank() -> int:
	for i in 81:
		if run.board[i] == 0 and run.candidates(i).size() == 1: return i
	return run.board.find(0)

func _advance() -> void:
	if _in_trial and run.phase == "loot":
		if dock.is_open(): dock.close_panel()
		_return_from_rewards()
		return
	if _in_trial and run.phase == "prep":
		_before_launch = run.save_data()
	super._advance()

func _retry_defense() -> void:
	if _before_launch.is_empty() or not run.load_data(_before_launch):
		_start_trial()
		return
	run.drain_events()
	_enter_trial()

# A private victory stops on the real final-wave payout. Temporarily make
# that payout spendable through the same screens used between campaign waves.
# The cap never moves and the original launch snapshot stays independent.
func _replay_rewards() -> bool:
	return _in_trial

func _close_overlay() -> void:
	# Back from a winning trial's options must not discard the reward session.
	if _in_trial and run.phase == "loot" and not has_active_run and is_instance_valid(overlay) and overlay.has_meta("trial_options"):
		_open_trial_rewards("loot")
		return
	super._close_overlay()

func _reward_play() -> void:
	_rematch()

func _reward_options() -> void:
	_show_demo_end(true,run.score)

func _open_trial_rewards(panel: String) -> void:
	if not _in_trial or run.phase not in ["won","loot"] or _before_launch.is_empty(): return
	var first_clear: bool = run.phase == "won"
	run.phase = "loot"
	last_phase = "loot"
	has_active_run = true
	if first_clear: _maybe_auto_open_chests(true)
	if panel == "loot": _show_rewards()
	else: _open_management(panel)

func _return_from_rewards() -> void:
	# Selecting a module can close the panel to let the player aim at a tower.
	if not _in_trial or run.phase != "loot" or not has_active_run or menu_open: return
	if dock.is_open() or not armed_item.is_empty(): return
	_show_demo_end(true,run.score)

func _refresh() -> void:
	super._refresh()
	if _in_trial and run.phase == "loot":
		next_button.text = "Back to results"
		phase_detail.text = "REMATCH" if portrait_layout else "REMATCH\n\nUse your rewards on this same board."

func _rematch() -> void:
	if not _in_trial or run.phase != "loot" or _before_launch.is_empty(): return
	# Reset the route, core, Bloom and all combat timers from Prepare. Carry the
	# earned inventory and the actual spent balances, including unique item IDs.
	var replay := _before_launch.duplicate(true)
	var earned: Dictionary = run.save_data()
	for key in ["credits","fragments","chests","items","next_id","passives","max_health","family_levels","inventory","gear_presets","pinned_kind"]:
		replay.state[key] = earned.state[key]
	replay.state.wild.medals = earned.state.wild.medals
	replay.state.wild.best = earned.state.wild.best
	replay.rng_state = earned.rng_state
	replay.state.health = run.max_health
	for tower: Dictionary in replay.state.towers:
		var fitted: Dictionary = run.towers[tower.cell]
		for key in ["level","attachments","target_priority"]:
			tower[key] = fitted[key]
	# Temporary reserve placements disappear on replay. Recover their modules.
	for tower: Dictionary in earned.state.towers:
		if replay.state.board[tower.cell] == 0:
			replay.state.items.append_array(tower.attachments)
	if not run.load_data(replay):
		_toast("Could not prepare the rematch. Retry with the original kit.",false)
		return
	_enter_trial()

func _start_fresh_board() -> void:
	_in_trial = false
	super._start_fresh_board()

func _start_demo_guide() -> void:
	_in_trial = false
	super._start_demo_guide()

func _reward_choice(panel: String, title: String, balance: String) -> Button:
	var action := button(title, _open_trial_rewards.bind(panel))
	action.set_meta("menu_height",72)
	action.alignment = HORIZONTAL_ALIGNMENT_LEFT
	action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for key in ["normal","hover","pressed","focus"]:
		var surface := action.get_theme_stylebox(key)
		surface.content_margin_left = 54
		surface.content_margin_bottom = 32
	var icon := QuickIconScript.new()
	icon.icon_kind = "chest" if panel == "loot" else "camp"
	icon.position = Vector2(10,16)
	icon.size = Vector2(38,38)
	action.add_child(icon)
	var funds := label(balance,14,Color("c6a0ff") if panel == "loot" else AMBER)
	funds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	funds.set_meta("modal_fit_text",true)
	funds.position = Vector2(54,37)
	action.add_child(funds)
	return action

func _show_demo_end(defended: bool, final_score: int) -> void:
	if not _in_trial:
		super._show_demo_end(defended,final_score)
		return
	if defended and run.phase == "won" and not _before_launch.is_empty():
		_open_trial_rewards("loot")
		return
	has_active_run = false
	var managing: bool = run.phase == "loot"
	var claim: bool = defended and not _before_launch.is_empty()
	var box := _modal(692,560 if claim else 430)
	if claim: overlay.set_meta("trial_options",true)
	box.add_child(label("ROUND %02d    /    %s" % [trial_round,_trial_name().to_upper()],15,MINT))
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation",20)
	box.add_child(heading)
	var outcome := "Perfect defense" if run.wave_damage == 0 else ("Core held" if defended else "Core fell")
	var headline := label(outcome,32,WHITE)
	headline.set_meta("modal_fit_text",true)
	heading.add_child(headline)
	if run.wild_tier() > 0:
		var medal := WildMedal.new().setup(run.wild_tier(),run.wild_rating()+"  ·  Overgrowth")
		medal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		medal.name = "WildMedal"
		heading.add_child(medal)
	var details := "%d defeated    ·    %d core damage    ·    %.1f s at 1×" % [run.kills,run.wave_damage,run.battle_time]
	box.add_child(label(details,18,WHITE))
	var effect := "No enemies triggered Bloom."
	if run.bloom_used:
		effect = "%s Bloom caught %d %s." % [run.bloom_label(),run.bloom_hits,"enemy" if run.bloom_hits == 1 else "enemies"]
	box.add_child(label(effect,19,AMBER))
	var tip := "Try the same defense with fewer towers, or solve this board yourself."
	if not defended and run.overgrowth:
		tip = "The rush broke through. Try a row of thorns, or turn off Overgrowth to fight in packs."
	elif run.wave_leaks.get("boss",0) > 0:
		tip = "%s got through. Try Strongest at the gate and First near the exit." % _trial_name()
	elif run.wave_leaks.get("runner",0) > 0:
		tip = "Runners slipped by. Try Frost on a tower beyond the first bend."
	elif run.wave_damage > 0:
		tip = "Try splash damage where enemies bunch up."
	elif not run.overgrowth:
		tip = "Ready for a medal? Turn on Overgrowth in Prepare and face every enemy at once."
	var advice := label(tip,17,Color("bad0d5"))
	advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	advice.custom_minimum_size.y = 52
	box.add_child(advice)
	var replay := button("Retry defense",_retry_defense,not managing)
	if claim:
		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation",10)
		box.add_child(actions)
		var ready: int = run.chest_open_plan().count
		var chests := "Rewards  ·  %d ready" % ready if ready else "Rewards"
		actions.add_child(_reward_choice("loot",chests,"%d fragments available" % run.fragments))
		actions.add_child(_reward_choice("camp","Camp  ·  Upgrades","%d credits available" % run.credits))
		box.add_child(label("Rematch keeps your upgrades and refills the core.",16,MUTED))
		if managing:
			var rematch := button("Rematch with rewards",_rematch,true)
			box.add_child(rematch)
			replay.text = "Retry with original kit"
			rematch.grab_focus()
		else:
			box.add_child(label("Try rewards in a rematch, or retry with the same kit.",16,MINT))
	box.add_child(replay)
	box.add_child(button("Choose a round or board",_leave_round))
	if not managing: replay.grab_focus()
