class_name UI
## Stile romano: pergamena, inchiostro bruno, rosso pompeiano e oro. Titoli in Cinzel, testi in Garamond.

static var font_titoli: Font
static var font_testo: Font
static var font_grasso: Font
static var font_corsivo: Font
static var font_deco: Font
static var cache := {}

const INCHIOSTRO := Color(0.20, 0.12, 0.07)
const PERG := Color(0.96, 0.91, 0.80)
const PERG2 := Color(0.89, 0.82, 0.68)
const ROSSO := Color(0.55, 0.13, 0.10)
const ROSSO2 := Color(0.70, 0.20, 0.14)
const ORO := Color(0.80, 0.62, 0.20)
const ORO2 := Color(0.95, 0.82, 0.45)
const GRIGIO := Color(0.42, 0.35, 0.28)
const VERDE := Color(0.22, 0.42, 0.24)
const BLU := Color(0.18, 0.30, 0.48)
const NOTTE := Color(0.13, 0.08, 0.05)
## i colori delle fazioni
const COLORI := [Color(0.72, 0.16, 0.13), Color(0.18, 0.38, 0.66), Color(0.20, 0.50, 0.28), Color(0.80, 0.60, 0.10), Color(0.48, 0.22, 0.58), Color(0.86, 0.84, 0.78)]

static func prepara() -> void:
	if font_titoli == null:
		font_titoli = load("res://assets/font/Cinzel_600.ttf")
		font_deco = load("res://assets/font/CinzelDecorative-Bold.ttf")
		font_testo = load("res://assets/font/Garamond_500.ttf")
		font_grasso = load("res://assets/font/Garamond_700.ttf")
		font_corsivo = load("res://assets/font/Garamond_500i.ttf")
static func tema() -> Theme:
	prepara()
	var t := Theme.new()
	t.default_font = font_testo
	t.default_font_size = 24
	return t
static func img(p: String) -> Texture2D:
	var q := "res://assets/img/" + p
	if not cache.has(q):
		cache[q] = load(q) if ResourceLoader.exists(q) else null
	return cache[q]
static func carta(cid: String) -> Texture2D:
	return img("carte/%s.webp" % cid)
static func colore(f: int) -> Color:
	return COLORI[f % COLORI.size()]
static func riquadro(col: Color, bordo := Color(0, 0, 0, 0), spess := 0, raggio := 8, margine := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.border_color = bordo
	s.set_border_width_all(spess)
	s.set_corner_radius_all(raggio)
	s.set_content_margin_all(margine)
	return s
static func foglio(raggio := 10, margine := 12, col := PERG, bordo := ORO, spess := 3) -> StyleBoxFlat:
	var s := riquadro(col, bordo, spess, raggio, margine)
	s.shadow_color = Color(0, 0, 0, .35)
	s.shadow_size = 8
	s.shadow_offset = Vector2(2, 4)
	return s
static func testo(t: String, px := 24, col := INCHIOSTRO, f: Font = null) -> Label:
	prepara()
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", f if f != null else font_testo)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l
static func titolo(t: String, px := 34, col := ROSSO) -> Label:
	prepara()
	return testo(t, px, col, font_titoli)
## testo che va a capo: ha sempre una larghezza minima, così non si schiaccia in colonna
static func paragrafo(t: String, larghezza: float, px := 24, col := INCHIOSTRO, f: Font = null) -> Label:
	var l := testo(t, px, col, f)
	l.clip_text = false
	l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.custom_minimum_size.x = larghezza
	l.size.x = larghezza
	return l
static func alto(t: String, larghezza: float, px: int, f: Font = null) -> float:
	prepara()
	return (f if f else font_testo).get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, larghezza, px).y
static func _colori(b: Button, c: Color, spento: Color) -> void:
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, c)
	b.add_theme_color_override("font_disabled_color", spento)
static func bottone(t: String, azione: Callable, px := 26, col := ROSSO) -> Button:
	prepara()
	var b := Button.new()
	b.text = t
	b.add_theme_font_override("font", font_titoli)
	b.add_theme_font_size_override("font_size", px)
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_colori(b, PERG, Color(PERG, .55))
	b.add_theme_stylebox_override("normal", foglio(8, 6, col, ORO, 3))
	b.add_theme_stylebox_override("hover", foglio(8, 6, col.lightened(.15), ORO2, 3))
	b.add_theme_stylebox_override("pressed", foglio(8, 6, col.darkened(.2), ORO2, 3))
	b.add_theme_stylebox_override("disabled", riquadro(Color(GRIGIO, .5), Color(ORO, .3), 2, 8, 6))
	var f := riquadro(Color(1, 1, 1, 0), ORO2, 4, 10, 6)
	f.set_expand_margin_all(4)
	b.add_theme_stylebox_override("focus", f)
	if azione.is_valid():
		b.pressed.connect(azione)
	return b
static func bottone_chiaro(t: String, azione: Callable, px := 24, acceso := false) -> Button:
	var b := bottone(t, azione, px)
	_colori(b, PERG if acceso else ROSSO, Color(GRIGIO, .5))
	b.add_theme_stylebox_override("normal", foglio(8, 6, ROSSO if acceso else PERG, ORO, 2))
	b.add_theme_stylebox_override("hover", foglio(8, 6, ROSSO2 if acceso else Color(1, .97, .9), ROSSO2, 3))
	b.add_theme_stylebox_override("pressed", foglio(8, 6, ROSSO.darkened(.2) if acceso else PERG2, ROSSO, 3))
	b.add_theme_stylebox_override("disabled", riquadro(Color(PERG, .4), Color(ORO, .3), 2, 8, 6))
	return b
static func quadro(t: Texture2D, d: Vector2, copri := false) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if copri else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = d
	r.size = d
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
static func svuota(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()
static func metti(p: Node, n: Control, r: Rect2) -> Control:
	n.position = r.position
	n.size = r.size
	p.add_child(n)
	return n
static func pannello(p: Node, r: Rect2, s: StyleBox) -> Panel:
	var q := Panel.new()
	q.add_theme_stylebox_override("panel", s)
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return metti(p, q, r)
static func ricco(t: String, larg: float, px := 24, col := INCHIOSTRO) -> RichTextLabel:
	prepara()
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.custom_minimum_size.x = larg
	r.size.x = larg
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", font_testo)
	r.add_theme_font_override("bold_font", font_grasso)
	r.add_theme_font_override("italics_font", font_corsivo)
	for k in ["normal_font_size", "bold_font_size", "italics_font_size"]:
		r.add_theme_font_size_override(k, px)
	r.add_theme_color_override("default_color", col)
	r.text = t
	return r
## una carta: si tocca per sceglierla o per vederla in grande
class Carta extends Control:
	signal tocca
	var cid := ""
	var acceso := false
	var sel := false
	var scura := false
	func _init(c := "") -> void:
		cid = c
		mouse_filter = Control.MOUSE_FILTER_STOP
	func _gui_input(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			tocca.emit()
			accept_event()
	func _draw() -> void:
		var t := UI.carta(cid)
		var r := Rect2(Vector2.ZERO, size)
		if t:
			var a := t.get_width() / float(t.get_height())
			var w := size.x
			var h := w / a
			if h > size.y:
				h = size.y
				w = h * a
			r = Rect2((size - Vector2(w, h)) / 2, Vector2(w, h))
			draw_texture_rect(t, r, false, Color(.6, .6, .6) if scura else Color.WHITE)
		if sel:
			draw_rect(r.grow(4), UI.ROSSO2, false, 7)
		elif acceso:
			draw_rect(r.grow(3), UI.ORO2, false, 5)
