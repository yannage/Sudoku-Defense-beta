extends RefCounted
## Device-local accessibility and presentation choices, independent of run saves.

const Bindings = preload("res://scripts/controller_bindings.gd")
const DISPLAY_MODES := {
	"borderless": DisplayServer.WINDOW_MODE_FULLSCREEN,
	"fullscreen": DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN,
	"windowed": DisplayServer.WINDOW_MODE_WINDOWED,
}
# Window client sizes, not monitor modes. Preserve the desktop mode in fullscreen.
const WINDOW_RESOLUTIONS := {
	"auto": Vector2i.ZERO,
	"960x600": Vector2i(960,600),
	"1152x720": Vector2i(1152,720),
	"1280x720": Vector2i(1280,720),
	"1280x800": Vector2i(1280,800),
	"1600x900": Vector2i(1600,900),
	"1920x1080": Vector2i(1920,1080),
	"2560x1440": Vector2i(2560,1440),
}
const DEFAULTS := {"muted": false, "reduced_motion": false, "board_notes": true, "auto_open_chests": false,
	"master_volume": 0.85, "music_volume": 1.0, "effects_volume": 1.0, "controller_bindings": Bindings.DEFAULTS, "display_mode": "borderless", "window_resolution": "auto"}
var file_path := "user://sudoku-defense-settings.json"

func read_settings() -> Dictionary:
	var settings := validate({})
	if not FileAccess.file_exists(file_path): return settings
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null: return settings
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK or not parser.data is Dictionary:
		return settings
	return validate(parser.data)

func validate(settings: Dictionary) -> Dictionary:
	var validated := DEFAULTS.duplicate(true)
	for key: String in DEFAULTS:
		var value: Variant = settings.get(key)
		# Legacy boolean settings keep their meaning; strings never become true.
		if typeof(DEFAULTS[key]) == TYPE_BOOL:
			if typeof(value) == TYPE_BOOL: validated[key] = value
		elif typeof(DEFAULTS[key]) == TYPE_FLOAT and typeof(value) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(value)):
			validated[key] = clampf(float(value), 0.0, 1.0)
	if typeof(settings.get("display_mode")) == TYPE_STRING and DISPLAY_MODES.has(settings.display_mode):
		validated.display_mode = settings.display_mode
	if typeof(settings.get("window_resolution")) == TYPE_STRING and WINDOW_RESOLUTIONS.has(settings.window_resolution):
		validated.window_resolution = settings.window_resolution
	validated["controller_bindings"] = Bindings.validate(settings.get("controller_bindings"))
	return validated

static func window_size_for(resolution: String, usable_size: Vector2i, startup_size: Vector2i) -> Vector2i:
	var requested: Vector2i = WINDOW_RESOLUTIONS.get(resolution,Vector2i.ZERO)
	if requested == Vector2i.ZERO: requested = startup_size
	# Leave space for the native title bar, frame, and window controls.
	var limit := (usable_size - Vector2i(24,64)).max(Vector2i.ONE)
	var scale := minf(1.0,minf(float(limit.x)/requested.x,float(limit.y)/requested.y))
	return Vector2i(Vector2(requested)*scale).max(Vector2i.ONE)

func write_settings(settings: Dictionary) -> bool:
	var validated := validate(settings)
	var temporary := file_path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(validated))
	file.flush()
	var status := file.get_error()
	file.close()
	if status != OK:
		DirAccess.remove_absolute(temporary)
		return false
	# Replace only after a complete write; never truncate the prior settings.
	var renamed := DirAccess.rename_absolute(temporary, file_path)
	if renamed != OK: DirAccess.remove_absolute(temporary)
	return renamed == OK
