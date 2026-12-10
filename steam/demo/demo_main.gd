extends "res://scripts/main.gd"

const DemoGuide = preload("res://demo/demo_guide.gd")
const TrialLoot = preload("res://scripts/loot.gd")
const STORE_PAGE := "https://store.steampowered.com/app/3721150/"

func _ready() -> void:
	tutorial = DemoGuide.new()
	mode_choice = "freeplay"
	pace_choice = "untimed"
	super._ready()
	if "--smoke-test" in OS.get_cmdline_user_args(): print("SUDOKU_DEFENSE_DEMO_READY")

# Rounds are single-session. Device preferences still use the Demo's user:// root.
func _configure_profiles(_status: Dictionary) -> void:
	pass

func _save() -> bool:
	return true

func _new_achievement_run_id() -> String:
	return ""

func _observe_achievements() -> void:
	pass

func _can_replace_saved_run() -> bool:
	return true

func _show_menu(initial: bool = false) -> void:
	if has_active_run and not initial:
		_show_pause_menu()
		return
	var box := _modal(620,650)
	box.add_child(label("Sudoku Defense Demo",32,WHITE))
	box.add_child(label("HARD SIEGE PLAYTEST · CHAIN RELAY",14,AMBER))
	var intro := label("Start at any featured Hard Siege wave with a stocked Gear bag. Compare one stacked tower against covering two stretches. Wave Intel explains what’s coming, and three separate Livewire Crowns unlock Chain Relay.",18,MUTED)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(intro)
	var guide := button("Play the guided first wave",_start_demo_guide,true)
	box.add_child(guide)
	box.add_child(button("Play a fresh board without guidance",_start_fresh_board))
	box.add_child(button("Hard Siege 5 · Shield Escort",_start_hard_trial.bind(5)))
	box.add_child(button("Hard Siege 10 · Boss Ambush",_start_hard_trial.bind(10)))
	box.add_child(button("Hard Siege 15 · Breakthrough",_start_hard_trial.bind(15)))
	box.add_child(button("Hard Siege 20 · Double Breach",_start_hard_trial.bind(20)))
	box.add_child(button("Settings",_show_settings.bind(true)))
	box.add_child(button("View the full game on Steam",_view_full_game))
	box.add_child(button("Quit demo",_request_quit))
	guide.grab_focus()

func _start_demo_guide() -> void:
	if tutorial.active: tutorial.restore()
	has_active_run = false
	tutorial.start(self)

func _start_fresh_board() -> void:
	mode_choice = "freeplay"
	puzzle_choice = "easy"
	combat_choice = "easy"
	_start_run()

func _start_hard_trial(round_number: int) -> void:
	if round_number not in [5,10,15,20]: return
	_start_run()
	# Fixed seed and single-wave cap make stacking and spreading comparable.
	run.new_run(1023,{"mode":"freeplay","puzzle_difficulty":"hard","combat_difficulty":"hard","solve_pace":"untimed"})
	run.round_no = round_number
	run.max_rounds = round_number
	run.chain_relay_trial = true
	# Deterministic, trial-only supply. Use a separate RNG so module grants
	# don't change combat randomization or campaign loot.
	var gear_rng := RandomNumberGenerator.new()
	gear_rng.seed = 55567 + round_number
	for kind in ["electric","electric","electric","frost","frost","rapid","blast","range","power","venom","gravity","nova"]:
		run.items.append(TrialLoot.make_item(gear_rng,"uncommon",round_number,run._id(),kind,true))
	world.setup(run)
	world.set_selected(-1,0)
	last_phase = run.phase
	_refresh()
	_show_wave_intel()

func _show_pause_menu() -> void:
	var box := _modal(620,620)
	box.add_child(label("Demo paused",29,WHITE))
	var resume := button("Resume",_close_overlay,true)
	box.add_child(resume)
	if run.phase in ["solve","prep"]:
		box.add_child(button("Wave intel",_show_wave_intel))
	box.add_child(button("Manage gear",func(): _open_management("bag")))
	box.add_child(button("Open chests",func(): _open_management("loot")))
	box.add_child(button("Settings",_show_settings.bind(false)))
	box.add_child(button("Return to demo menu",_leave_round))
	box.add_child(button("Quit demo",_request_quit))
	resume.grab_focus()

func _leave_round() -> void:
	if tutorial.active: tutorial.restore()
	dock.reset_for_run()
	has_active_run = false
	_show_menu(true)

func _show_result() -> void:
	if tutorial.active:
		tutorial.show_step()
		return
	_show_demo_end(run.phase == "won",run.score)

func _show_demo_end(defended: bool, final_score: int) -> void:
	# A back press on the result returns to the demo menu.
	has_active_run = false
	var box := _modal(640,540)
	box.add_child(label("Wave cleared!" if defended else "The core fell",30,MINT if defended else AMBER))
	box.add_child(label("Demo complete   ·   Score %d" % final_score,18,WHITE))
	var description := label("Try another puzzle and see how a different set of towers changes the route. The full campaign carries your gear and upgrades across up to 50 rounds.",17,MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(description)
	var replay := button("Play a fresh board",_start_fresh_board,true)
	box.add_child(replay)
	box.add_child(button("Buy or wishlist on Steam",_view_full_game))
	box.add_child(button("Return to demo menu",func(): _show_menu(true)))
	box.add_child(button("Quit demo",_request_quit))
	replay.grab_focus()

func _view_full_game() -> void:
	if OS.shell_open(STORE_PAGE) != OK: _toast("Find Sudoku Defense by Yak Studios on Steam.",false)
