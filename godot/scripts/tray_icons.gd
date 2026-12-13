extends RefCounted
## Shared textures for module choices, fitted sockets and prices.
const ICONS := {
	"rapid": preload("res://assets/tray/rapid.svg"),
	"frost": preload("res://assets/tray/frost.svg"),
	"blast": preload("res://assets/tray/blast.svg"),
	"range": preload("res://assets/tray/range.svg"),
	"electric": preload("res://assets/tray/electric.svg"),
	"credit": preload("res://assets/tray/credit.svg"),
	"venom": preload("res://assets/tray/venom.svg"),
	"power": preload("res://assets/tray/power.svg"),
	"gravity": preload("res://assets/tray/gravity.svg"),
	"nova": preload("res://assets/tray/nova.svg"),
}

static func icon(kind: String) -> Texture2D:
	return ICONS.get(kind)
