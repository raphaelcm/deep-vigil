extends RefCounted
## Shared look for the playtest screens (end screen, feedback panel): dark panel, amber headings.
## Reads: nothing. Writes: Control nodes under the parent it is given. Does NOT touch: anything else.

const C_BG := Color(0.03, 0.04, 0.05, 0.82)
const C_PANEL := Color(0.07, 0.09, 0.10, 0.97)
const C_EDGE := Color(0.85, 0.62, 0.25)
const C_TEXT := Color(0.86, 0.88, 0.84)
const C_DIM := Color(0.58, 0.62, 0.60)
const C_GOOD := Color(0.55, 0.85, 0.55)
const C_BAD := Color(0.92, 0.38, 0.32)


## A full-screen dimmed backdrop that swallows clicks to the game underneath.
static func backdrop(layer: CanvasLayer) -> Control:
	var root := ColorRect.new()
	root.color = C_BG
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(root)
	return root


## A centred panel with a vertical layout inside; returns the layout box.
static func panel(root: Control, width: float) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_PANEL
	sb.border_color = C_EDGE
	sb.set_border_width_all(0)
	sb.border_width_top = 3
	sb.set_content_margin_all(28)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(width, 0)
	center.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	p.add_child(box)
	return box


static func title(text: String, color := C_EDGE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 30)
	l.add_theme_color_override("font_color", color)
	return l


static func body(text: String, strong := false) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 17 if strong else 15)
	l.add_theme_color_override("font_color", C_TEXT if strong else C_DIM)
	return l


static func button(parent: Control, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 40)
	b.add_theme_font_size_override("font_size", 16)
	parent.add_child(b)
	return b
