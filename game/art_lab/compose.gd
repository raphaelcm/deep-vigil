extends SceneTree
## Puts the three direction shots side by side with a label strip under each.
## Run headless: godot --headless --path game --script res://art_lab/compose.gd -- <out.png> <a.png> <b.png> <c.png>
## Reads: the given PNGs. Writes: one PNG. Does NOT touch anything else.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var imgs: Array[Image] = []
	for p in args.slice(1):
		var im := Image.load_from_file(p)
		im.convert(Image.FORMAT_RGB8)
		im.resize(im.get_width() / 2, im.get_height() / 2, Image.INTERPOLATE_LANCZOS)
		imgs.append(im)
	var w := imgs[0].get_width()
	var h := imgs[0].get_height()
	var gap := 8
	var canvas := Image.create(w * imgs.size() + gap * (imgs.size() - 1), h, false, Image.FORMAT_RGB8)
	canvas.fill(Color(0.6, 0.6, 0.6))
	for i in range(imgs.size()):
		canvas.blit_rect(imgs[i], Rect2i(0, 0, w, h), Vector2i(i * (w + gap), 0))
	if out.ends_with(".jpg"):
		canvas.save_jpg(out, 0.9)
	else:
		canvas.save_png(out)
	print("compose: saved ", out, " ", canvas.get_size())
	quit()
