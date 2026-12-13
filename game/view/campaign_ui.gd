extends RefCounted
## Widgets for the campaign screens (strategy, roster, reports, ending), in the playtest screens' look
## (view/ui_style.gd colours). Plain and readable: menus are not part of the Floodlight 3D look.
## Reads: nothing. Writes: Control nodes it returns or adds to the parent it is given.
## Does NOT touch: any game state.

const UiStyle = preload("res://view/ui_style.gd")

const C_BG := Color(0.035, 0.045, 0.05)
const C_CARD := Color(0.075, 0.09, 0.10)
const C_CARD_HOT := Color(0.13, 0.08, 0.07)
const C_EDGE := UiStyle.C_EDGE
const C_TEXT := UiStyle.C_TEXT
const C_DIM := UiStyle.C_DIM
const C_GOOD := UiStyle.C_GOOD
const C_BAD := UiStyle.C_BAD
const C_WARN := Color(0.95, 0.72, 0.30)


static func label(text: String, size: int = 16, color: Color = C_TEXT, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## A small amber heading over a block.
static func heading(text: String) -> Label:
	return label(text.to_upper(), 14, C_EDGE)


## A flat card with an optional coloured top edge; returns the VBox inside it.
static func card(parent: Control, edge: Color = Color(0, 0, 0, 0), bg: Color = C_CARD, pad: int = 14) -> VBoxContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.border_width_top = 3 if edge.a > 0.0 else 0
	sb.set_content_margin_all(pad)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	p.add_child(box)
	return box


## A thin horizontal bar: value out of max, in a colour. Optional text drawn on it.
static func bar(value: float, max_value: float, color: Color, width: float = 200.0, height: float = 12.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.min_value = 0
	b.max_value = max_value
	b.value = value
	b.show_percentage = false
	b.custom_minimum_size = Vector2(width, height)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.16, 0.18, 0.18)
	var fg := StyleBoxFlat.new()
	fg.bg_color = color
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


static func button(parent: Control, text: String, size: int = 16) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 38)
	b.add_theme_font_size_override("font_size", size)
	parent.add_child(b)
	return b


static func hbox(parent: Control, sep: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	parent.add_child(h)
	return h


static func vbox(parent: Control, sep: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	parent.add_child(v)
	return v


static func spacer(parent: Control) -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(c)
	return c


## Full-screen opaque background with page margins; returns the margin container's VBox.
static func page(parent: Control) -> VBoxContainer:
	var bg := ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 28)
	bg.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	return v


static func region_name(campaign, id: String) -> String:
	return campaign.regions[id]["name"] if campaign.regions.has(id) else id.capitalize()


static func signed(n: int) -> String:
	return "%+d" % n
