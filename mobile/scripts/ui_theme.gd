extends RefCounted
## Shared typography and optical colors for the flight deck and its menus.
const BODY = preload("res://assets/fonts/Barlow-Regular.ttf")
const DISPLAY = preload("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
const INK := Color("e4f2f7")
const MUTED := Color("8297a8")
const ACCENT := Color("8ad9e5")
const AMBER := Color("e8b879")

static func make() -> Theme:
	var theme := Theme.new()
	theme.default_font = BODY
	theme.default_font_size = 18
	return theme
