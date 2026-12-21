class_name UI
## Shared UI styling helpers.

static var _title_font: Font
static var _body_font: Font

## Browsers have no system fonts, so the web build carries DejaVu Sans Bold (free licence in
## fonts/LICENSE_DEJAVU.txt), narrowed to read like the condensed desktop faces. It also has the
## symbol glyphs (stars, pips, arrows) the menus use.
static func _web_font(title: bool) -> Font:
	var fv := FontVariation.new()
	fv.base_font = load("res://fonts/DejaVuSans-Bold.ttf")
	fv.variation_transform = Transform2D(Vector2(0.78 if title else 0.86, 0), Vector2(0, 1), Vector2.ZERO)
	if title:
		fv.variation_embolden = 0.6
	return fv

static func title_font() -> Font:
	if _title_font == null and OS.has_feature("web"):
		_title_font = _web_font(true)
	if _title_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Impact", "Haettenschweiler", "Arial Black", "Helvetica Neue", "DejaVu Sans"])
		f.font_weight = 800
		_title_font = f
	return _title_font

static func body_font() -> Font:
	if _body_font == null and OS.has_feature("web"):
		_body_font = _web_font(false)
		# anything that draws with the default font (HUD, touch buttons) gets it too
		ThemeDB.fallback_font = _body_font
	if _body_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Avenir Next Condensed", "Helvetica Neue", "Arial", "DejaVu Sans"])
		f.font_weight = 600
		_body_font = f
	return _body_font

static func label(text: String, size := 20, color := Color.WHITE, title := false, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font = title_font() if title else body_font()
	ls.font_size = size
	ls.font_color = color
	if outline > 0:
		ls.outline_size = outline
		ls.outline_color = Color(0, 0, 0, 0.85)
	ls.shadow_size = 4 if title else 2
	ls.shadow_color = Color(0, 0, 0, 0.6)
	ls.shadow_offset = Vector2(2, 2)
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func panel_style(bg := Color(0.05, 0.04, 0.04, 0.82), border := Color(1.0, 0.55, 0.1, 0.9), bw := 2, radius := 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.skew = Vector2(-0.12, 0)
	return s

static func panel(bg := Color(0.05, 0.04, 0.04, 0.82), border := Color(1.0, 0.55, 0.1, 0.9)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_style(bg, border))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

static func button(text: String, size := 28) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", title_font())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color(0.92, 0.88, 0.82))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_focus_color", Color(1, 0.85, 0.4))
	var n := panel_style(Color(0.08, 0.06, 0.05, 0.85), Color(0.5, 0.35, 0.2, 0.8))
	var h := panel_style(Color(0.55, 0.18, 0.04, 0.95), Color(1.0, 0.6, 0.15, 1.0))
	var f := panel_style(Color(0.45, 0.14, 0.03, 0.95), Color(1.0, 0.8, 0.3, 1.0), 3)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", f)
	b.custom_minimum_size = Vector2(320, 0)
	b.focus_entered.connect(func(): Sfx.play("click", null, -8.0))
	b.mouse_entered.connect(func(): b.grab_focus())
	return b

static func bar(fill: Color, w := 300.0, h := 18.0) -> ProgressBar:
	var p := ProgressBar.new()
	p.custom_minimum_size = Vector2(w, h)
	p.show_percentage = false
	p.max_value = 100
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.6)
	bg.border_color = Color(1, 1, 1, 0.25)
	bg.set_border_width_all(1)
	bg.skew = Vector2(-0.3, 0)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.skew = Vector2(-0.3, 0)
	fg.shadow_color = Color(fill.r, fill.g, fill.b, 0.5)
	fg.shadow_size = 6
	p.add_theme_stylebox_override("background", bg)
	p.add_theme_stylebox_override("fill", fg)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

static func full(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c
