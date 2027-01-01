class_name Tavolo
extends Control
## Il tavolo: in alto il tabellone (mappa del Mediterraneo con guerre e province, erario, disordini,
## Foro, Curia, leggi), in basso le schede delle fazioni con le carte dei senatori, a destra la
## decisione da prendere e la cronaca. Tutto si ridisegna da "v" (vista pubblica) e "mia".

signal risposta(v: Variant)
signal vai(q: String)
signal lente(cid: String, info: String)

var v := {}
var mia := {}
var io := -1
var tv := false                 # sullo schermo grande: niente decisioni, solo il tavolo
var guida := ""                 # testo del tutorial per la decisione attuale
var consiglio := -1             # opzione consigliata
var sel := []
var numero := 0
var tesoro := {}
var fsel := -1                  # scheda di fazione scelta (-1: segue chi gioca)
var modo_sen := "carte"         # "carte", "tabella" o "tutte"
var quadro := ""               # quadro scelto a mano ("" = quello della fase)
var scene3d := true             # il Senato si guarda nella Curia in 3D
var aula: Aula3D = null         # creata la prima volta che serve, poi resta (gruppo "persiste")
var _fase_vista := ""
var _nd := -1
var _pag := 0
var _batt_vista := -1
var _batt_fino := 0.0
var _dadi_anim := 0.0

const NOMI_FASI := ["Mortalità", "Rendite", "Foro", "Popolazione", "Senato", "Combattimento", "Rivoluzione"]
const NUM_FASI := ["I", "II", "III", "IV", "V", "VI", "VII"]
const CHIAVI_FASI := ["mortalita", "rendite", "foro", "popolazione", "senato", "combattimento", "rivoluzione"]
const UFF := {"dittatore": "Dittatore", "console_roma": "Console di Roma", "console_campo": "Console sul campo", "censore": "Censore", "magister": "Magister equitum"}
const UFF_BREVE := {"dittatore": "Dittatore", "console_roma": "Cons. Roma", "console_campo": "Cons. campo", "censore": "Censore", "magister": "Magister"}
const ERE := {"er": "Repubblica Antica", "mr": "Repubblica di Mezzo", "lr": "Repubblica Tarda"}
## posizioni sulla mappa (frazioni della mappa del tabellone)
const PROV := {"p00": Vector2(.71, .92), "p01": Vector2(.40, .75), "p02": Vector2(.695, .645), "p03": Vector2(.742, .53), "p04": Vector2(.775, .745),
	"p05": Vector2(.62, .84), "p06": Vector2(.418, .40), "p07": Vector2(.311, .42), "p08": Vector2(.33, .235), "p09": Vector2(.225, .51),
	"p10": Vector2(.15, .51), "p11": Vector2(.526, .465), "p12": Vector2(.582, .585), "p13": Vector2(.36, .535), "p14": Vector2(.463, .70), "p15": Vector2(.838, .715)}
const GUERRE := {"gallica": Vector2(.34, .27), "punica": Vector2(.39, .78), "macedonica": Vector2(.58, .58), "illirica": Vector2(.53, .46), "siriana": Vector2(.86, .70),
	"spagnola": Vector2(.19, .50), "cilicia": Vector2(.74, .80), "giugurtina": Vector2(.27, .82), "germanica": Vector2(.47, .22), "germania": Vector2(.47, .22),
	"britannia": Vector2(.29, .09), "mitridatica": Vector2(.81, .53), "partica": Vector2(.94, .60), "alessandrina": Vector2(.71, .90), "schiavi": Vector2(.47, .66), "sociale": Vector2(.45, .45)}
const ROMA := Vector2(.447, .507)

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(ridisegna)

func mostra(vv: Dictionary, m: Dictionary) -> void:
	v = vv
	mia = m
	io = int(mia.get("i", -1))
	if str(v.get("fase", "")) != _fase_vista:
		_fase_vista = str(v.get("fase", ""))
		quadro = ""
	var p: Variant = mia.get("pend")
	var n: int = int(p.nd) if p is Dictionary else -1
	if n != _nd:
		_nd = n
		sel = []
		_pag = 0
		consiglio = -1
		if p is Dictionary:
			var qq := str(p.get("q", ""))
			if qq in Q_GUERRE or qq in Q_PROV:
				quadro = ""
			numero = int(p.get("min", 0))
			if p.k == "numero" and p.has("proposto"):
				numero = int(p.proposto)
			tesoro = {}
	var b: Dictionary = v.get("battaglia", {})
	if not b.is_empty() and int(b.get("n", -1)) != _batt_vista and scene3d and not tv:
		_batt_vista = int(b.n)
	elif not b.is_empty() and int(b.get("n", -1)) != _batt_vista:
		_batt_vista = int(b.n)
		_batt_fino = Time.get_ticks_msec() + 4200
		_dadi_anim = Time.get_ticks_msec() + 900
	if aula:
		aula.aggiorna(v)
	ridisegna()

var _quadro_prima := "-"
func evento_3d(e: Dictionary) -> void:
	# le battaglie si guardano sul campo in 3D: si passa alla Curia per la durata della scena
	if str(e.get("k", "")) == "battaglia" and scene3d and not tv and is_visible_in_tree():
		if quadro_attivo() != "aula":
			_quadro_prima = quadro
			quadro = "aula"
			ridisegna()
	if aula:
		aula.evento(e)

func _fine_scena(k: String) -> void:
	if k == "battaglia" and _quadro_prima != "-" and not aula.coda.any(func(x): return x.k == "battaglia"):
		quadro = _quadro_prima
		_quadro_prima = "-"
		ridisegna()

func _q_aula(r: Rect2) -> void:
	if aula == null:
		aula = Aula3D.new()
		aula.scena_finita.connect(_fine_scena)
		add_child(aula)
		move_child(aula, 1)
		aula.aggiorna(v)
	aula.visible = true
	aula.position = r.position
	aula.size = r.size
	var cornice := Panel.new()
	cornice.add_theme_stylebox_override("panel", UI.riquadro(Color(0, 0, 0, 0), UI.ORO, 3, 4, 0))
	cornice.mouse_filter = MOUSE_FILTER_IGNORE
	UI.metti(self, cornice, r)

func _process(_d: float) -> void:
	if _dadi_anim > 0 and Time.get_ticks_msec() < _batt_fino + 50:
		queue_redraw()
		if get_node_or_null("Battaglia"):
			get_node("Battaglia").queue_redraw()
	elif _batt_fino > 0 and Time.get_ticks_msec() >= _batt_fino and get_node_or_null("Battaglia"):
		get_node("Battaglia").queue_free()
		_batt_fino = 0

func _dim() -> Vector2:
	return get_viewport_rect().size

func ridisegna() -> void:
	UI.svuota(self)
	if v.is_empty():
		return
	var W := _dim().x
	var H := _dim().y
	var sfondo := UI.quadro(UI.img("pergamena.webp"), Vector2(W, H), true)
	sfondo.modulate = Color(.55, .42, .30)
	add_child(sfondo)
	if aula:
		move_child(aula, get_child_count() - 1)
		aula.visible = false
	var bh := 60.0
	_barra(Rect2(0, 0, W, bh))
	var p: Variant = mia.get("pend")
	var rw := clampf(W * .27, 340, 560)
	if tv:
		rw = clampf(W * .22, 300, 460)
	elif p is Dictionary and p.k == "tesoro":
		rw = clampf(W * .42, 480, 860)
	var lw := W - rw - 24
	var th := 48.0
	_linguette(Rect2(8, bh + 6, lw, th))
	var c := Rect2(8, bh + 6 + th, lw, H - bh - 14 - th)
	match quadro_attivo():
		"guerre": _q_guerre(c)
		"province": _q_province(c)
		"foro": _q_foro(c)
		"aula": _q_aula(c)
		_: _q_senato(c)
	_destra(Rect2(W - rw - 8, bh + 8, rw, H - bh - 16), p)
	if Time.get_ticks_msec() < _batt_fino:
		_battaglia()
	if v.fine:
		_finale()

# ---------------------------------------------------------------- i quadri: uno per fase
const QUADRI := [["senato", "Senato e fazioni"], ["aula", "Curia in 3D"], ["guerre", "Guerre"], ["province", "Mappa e province"], ["foro", "Foro e Curia"]]
const QUADRO_FASE := {"mortalita": "senato", "rendite": "senato", "foro": "foro", "popolazione": "guerre", "senato": "senato", "combattimento": "guerre", "rivoluzione": "senato"}
const Q_GUERRE := ["invia_leg", "invia_flo", "comandante", "gabinia", "rinforzi", "dittatore", "magister", "guerra", "attacca"]
const Q_PROV := ["governatore", "guarnigione", "guarn_leg", "prov_eserciti", "rich_guarn"]
func quadro_attivo() -> String:
	if quadro != "":
		return quadro
	var p: Variant = mia.get("pend")
	if p is Dictionary:
		var qq := str(p.get("q", ""))
		if qq in Q_GUERRE:
			return "guerre"
		if qq in Q_PROV:
			return "province"
	var q: String = QUADRO_FASE.get(str(v.fase), "senato")
	if q == "senato" and scene3d and str(v.fase) == "senato" and not tv:
		return "aula"
	return q
func _linguette(r: Rect2) -> void:
	var att := quadro_attivo()
	var tw := minf(300.0, r.size.x / QUADRI.size())
	for i in QUADRI.size():
		var k: String = QUADRI[i][0]
		var on := k == att
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		var st := UI.riquadro(UI.ROSSO if on else Color(.25, .15, .08, .9), UI.ORO2 if on else Color(UI.ORO, .5), 2, 0, 0)
		st.corner_radius_top_left = 12
		st.corner_radius_top_right = 12
		var sh := UI.riquadro(Color(.4, .22, .1), UI.ORO2, 2, 0, 0)
		sh.corner_radius_top_left = 12
		sh.corner_radius_top_right = 12
		for s in ["normal", "pressed", "focus"]:
			b.add_theme_stylebox_override(s, st)
		b.add_theme_stylebox_override("hover", sh if not on else st)
		b.pressed.connect(func():
			quadro = k
			ridisegna())
		UI.metti(self, b, Rect2(r.position.x + i * tw, r.position.y + (0 if on else 5), tw - 6, r.size.y - (0 if on else 5)))
		var l := UI.testo(QUADRI[i][1].to_upper(), 18 if on else 16, UI.ORO2 if on else Color(UI.PERG, .8), UI.font_titoli)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.metti(b, l, Rect2(6, 0, tw - 18, r.size.y - (0 if on else 5)))
	# a destra delle linguette: mazzo ed era
	var info := UI.testo("Mazzo %d carte · %s" % [v.mazzo, ERE.get(str(v.get("era", "er")), "")], 16, Color(UI.PERG, .8), UI.font_corsivo)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.metti(self, info, Rect2(r.position.x + tw * QUADRI.size(), r.position.y, r.size.x - tw * QUADRI.size() - 6, r.size.y))

## un nastro con un titolo, sopra le scritte del tabellone originale
func _nastro(q: Control, centro: Vector2, testo: String, px: int) -> void:
	var w := UI.font_titoli.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + px * 2
	var h := px * 1.7
	var p := UI.pannello(q, Rect2(centro - Vector2(w, h) / 2, Vector2(w, h)), UI.riquadro(Color(.35, .08, .05, .93), UI.ORO2, 2, 4, 0))
	var l := UI.testo(testo, px, UI.ORO2, UI.font_titoli)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.metti(p, l, Rect2(0, 0, w, h))

func _carta_guerra(q: Control, rr: Rect2, g: Dictionary) -> void:
	var colori := {"attiva": UI.ROSSO2, "nonpers": Color(.85, .35, .1), "imminente": Color(.7, .55, .15), "inattiva": Color(.4, .35, .3)}
	var nomi := {"attiva": "ATTIVA", "nonpers": "NON COMBATTUTA", "imminente": "IMMINENTE", "inattiva": "INATTIVA"}
	var c := UI.Carta.new(g.c)
	c.acceso = g.stato in ["attiva", "nonpers"]
	c.tocca.connect(func(): lente.emit(g.c, _descr_guerra(g)))
	UI.metti(q, c, rr)
	var fs := int(clampf(rr.size.y / 10.0, 11, 18))
	var bh2 := fs + 8.0
	var forza := "%s · terra %d" % [nomi[g.stato], g.terra] + (" · mare %d" % g.mare if int(g.mare) > 0 else "")
	var fb := UI.pannello(q, Rect2(rr.position.x, rr.end.y - bh2, rr.size.x, bh2), UI.riquadro(Color(colori[g.stato].darkened(.35), .92), Color(0, 0, 0, 0), 0, 0, 0))
	var fl := UI.testo(forza, fs, Color(1, .92, .65), UI.font_titoli)
	fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.metti(fb, fl, Rect2(2, 0, rr.size.x - 4, bh2))
	if not g.cmd.is_empty():
		var cb := UI.pannello(q, Rect2(rr.position.x, rr.end.y - 2 * bh2, rr.size.x, bh2), UI.riquadro(Color(.1, .12, .2, .88), Color(0, 0, 0, 0), 0, 0, 0))
		var cl := UI.testo("%s · %d leg. %d fl." % [", ".join(g.cmd), g.leg, g.flo], fs - 1, Color(1, .92, .65), UI.font_grasso)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.metti(cb, cl, Rect2(2, 0, rr.size.x - 4, bh2))

## le carte di un gruppo dentro una casella: una per casella, oppure a ventaglio se sono di più
func _in_caselle(q: Control, celle: Array, L: Array) -> void:
	if L.is_empty() or celle.is_empty():
		return
	var n := L.size()
	var k := celle.size()
	var per := ceili(float(n) / k)
	var i := 0
	for ci in k:
		var quante := mini(per, n - i)
		if quante <= 0:
			break
		var cella: Rect2 = celle[ci]
		var cw := minf(cella.size.x, cella.size.y * 700.0 / 501.0)
		if quante > 1:
			cw *= .82
		var ch := cw * 501.0 / 700.0
		var passo := Vector2((cella.size.x - cw) / maxf(1, quante - 1), (cella.size.y - ch) / maxf(1, quante - 1))
		for j in quante:
			var pos := cella.position + (passo * j if quante > 1 else (cella.size - Vector2(cw, ch)) / 2)
			L[i].call(Rect2(pos, Vector2(cw, ch)))
			i += 1

func _q_guerre(r: Rect2) -> void:
	var q := UI.pannello(self, r, UI.foglio(6, 0, Color(.93, .86, .70), Color(.55, .38, .16), 4))
	var fondo := UI.quadro(UI.img("pergamena.webp"), r.size - Vector2(8, 8), true)
	fondo.position = Vector2(4, 4)
	fondo.modulate = Color(1, 1, 1, .55)
	q.add_child(fondo)
	var w := r.size.x - 16
	var h := r.size.y - 16
	var cw := clampf(w * .25, 260, 420)
	var lw := w - cw - 12
	var per_stato := {"attiva": [], "nonpers": [], "imminente": [], "inattiva": []}
	for g in v.guerre:
		per_stato[g.stato].append(g)
	# guerre attive: il grande riquadro della battaglia
	var bh := h * .33
	var ba := Rect2(8, 8, lw, bh)
	var cornice := UI.pannello(q, ba.grow(3), UI.riquadro(Color(.2, .12, .06), Color(.75, .55, .22), 3, 4, 0))
	var bimg := UI.quadro(UI.img("tav_attive.webp"), ba.size, true)
	bimg.position = ba.position
	q.add_child(bimg)
	var att: Array = per_stato.attiva
	if not att.is_empty():
		var ch := bh - 44
		var cwid := minf(ch * 700.0 / 501.0, (lw - 20) / att.size() - 10)
		ch = cwid * 501.0 / 700.0
		var x0 := ba.position.x + (lw - att.size() * (cwid + 10) + 10) / 2
		for i in att.size():
			_carta_guerra(q, Rect2(x0 + i * (cwid + 10), ba.position.y + 38 + (bh - 44 - ch) / 2, cwid, ch), att[i])
	else:
		var l := UI.titolo("Nessuna guerra attiva", 26, Color(1, .92, .7))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color(.1, .05, .02))
		l.add_theme_constant_override("outline_size", 8)
		UI.metti(q, l, Rect2(ba.position.x, ba.position.y + bh * .45, lw, 40))
	_nastro(q, ba.position + Vector2(lw / 2, 20), "GUERRE ATTIVE", 20)
	# le nove caselle: non combattute, mazzo / imminenti / scarti, inattive
	var top := 8 + bh + 14
	var ah := h - top + 8
	var sw := minf(lw, ah * 958.0 / 718.0)
	var shh := sw * 718.0 / 958.0
	var sr := Rect2(8 + (lw - sw) / 2, top, sw, shh)
	UI.pannello(q, sr.grow(3), UI.riquadro(Color(.2, .12, .06), Color(.75, .55, .22), 3, 4, 0))
	var simg := UI.quadro(UI.img("tav_slot.webp"), sr.size)
	simg.stretch_mode = TextureRect.STRETCH_SCALE
	simg.position = sr.position
	q.add_child(simg)
	var cols := [[0.0, .324], [.338, .662], [.678, 1.0]]
	var rows := [[0.0, .326], [.345, .663], [.682, 1.0]]
	var nastro_h := clampf(sw / 60, 12, 17) * 1.7 + 6
	var cella := func(cc: int, rr: int) -> Rect2:
		var c0 := Rect2(sr.position + Vector2(cols[cc][0] * sw, rows[rr][0] * shh), Vector2((cols[cc][1] - cols[cc][0]) * sw, (rows[rr][1] - rows[rr][0]) * shh)).grow(-4)
		if cc == 1:
			# sotto il nastro col titolo
			c0.position.y += nastro_h
			c0.size.y -= nastro_h
		return c0
	var fz := func(L: Array) -> Array:
		var out := []
		for g in L:
			var gg: Dictionary = g
			out.append(func(rr: Rect2): _carta_guerra(q, rr, gg))
		return out
	_in_caselle(q, [cella.call(0, 0), cella.call(1, 0), cella.call(2, 0)], fz.call(per_stato.nonpers))
	_in_caselle(q, [cella.call(1, 1)], fz.call(per_stato.imminente))
	_in_caselle(q, [cella.call(0, 2), cella.call(1, 2), cella.call(2, 2)], fz.call(per_stato.inattiva))
	# mazzo e scarti
	for e in [[0, "MAZZO", int(v.mazzo)], [2, "SCARTI", int(v.get("scarti", 0))]]:
		var cr: Rect2 = cella.call(e[0], 1)
		var dw := minf(cr.size.x * .62, cr.size.y * .8 * 700.0 / 501.0)
		var dh := dw * 501.0 / 700.0
		if e[2] > 0:
			for j in mini(3, e[2]):
				var d := UI.quadro(UI.img("dorso.webp"), Vector2(dw, dh))
				d.stretch_mode = TextureRect.STRETCH_SCALE
				d.position = cr.position + Vector2((cr.size.x - dw) / 2 + j * 3, (cr.size.y - dh) / 2 + 8 - j * 3)
				q.add_child(d)
		var nl := UI.titolo(str(e[2]), int(clampf(dh * .35, 18, 40)), Color(1, .92, .7))
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.add_theme_color_override("font_outline_color", Color(.1, .05, .02))
		nl.add_theme_constant_override("outline_size", 8)
		UI.metti(q, nl, Rect2(cr.position.x, cr.position.y + cr.size.y / 2 - 10, cr.size.x, 40))
		_nastro(q, Vector2(cr.position.x + cr.size.x / 2, cr.position.y + 16), e[1], int(clampf(sw / 60, 12, 17)))
	var px := int(clampf(sw / 60, 12, 17))
	_nastro(q, Vector2(sr.position.x + sw / 2, sr.position.y + 16), "GUERRE NON COMBATTUTE", px)
	_nastro(q, Vector2(sr.position.x + sw / 2, sr.position.y + rows[1][0] * shh + 16), "GUERRE IMMINENTI", px)
	_nastro(q, Vector2(sr.position.x + sw / 2, sr.position.y + rows[2][0] * shh + 16), "GUERRE INATTIVE", px)
	# a destra: le forze di Roma e la Curia
	var cx := 8 + lw + 12
	var fr := Rect2(cx, 8, cw, h * .26)
	var fc := _sezione(q, fr, "Forze di Roma")
	var ih := minf((fc.size.y - 22) / 3.0 - 4, fc.size.x * .2)
	var righe := [["legione.webp", "%d legioni" % v.leg_roma], ["veterana.webp", "%d legioni veterane" % v.vet_roma], ["flotta.webp", "%d flotte" % v.flo_roma]]
	for i in righe.size():
		var e: Array = righe[i]
		var yy := fc.position.y + i * (ih + 4)
		var xx := fc.position.x
		var im := UI.quadro(UI.img(e[0]), Vector2(ih, ih))
		im.position = Vector2(xx, yy)
		q.add_child(im)
		UI.metti(q, UI.testo(e[1], int(clampf(ih * .5, 14, 24)), UI.INCHIOSTRO, UI.font_grasso), Rect2(xx + ih + 8, yy, fc.size.x - ih - 10, ih))
	var info := "Esistono %d legioni e %d flotte · arruolare costa %d" % [v.leg, v.flo, v.costo]
	UI.metti(q, UI.testo(info, 14, UI.GRIGIO, UI.font_corsivo), Rect2(fc.position.x, fc.end.y - 18, fc.size.x, 18))
	var cy := fr.end.y + 10
	var restante := h - cy + 8
	var sez := [["tav_elefante.webp", "Capi nemici", v.capi_curia, "Senza la loro guerra: a fine Foro muoiono con 5 o 6."],
		["tav_italia.webp", "Senatori in Curia", v.get("curia_sen", []), "Tornano nel Foro con 5 o 6 a fine Foro."],
		["tav_nave.webp", "Concessioni distrutte", v.get("curia_conc", []), "Tornano nel Foro con 5 o 6 a fine Foro."]]
	var hs := restante / 3.0
	for i in 3:
		var e: Array = sez[i]
		var rc := Rect2(cx, cy + i * hs, cw, hs - 8)
		var c := _sezione(q, rc, e[1])
		var iw := minf(c.size.y * .6, c.size.x * .22)
		var ic := UI.quadro(UI.img(e[0]), Vector2(iw, c.size.y))
		ic.position = c.position
		q.add_child(ic)
		var voci := []
		for cid in e[2]:
			voci.append({"cid": cid, "info": e[3]})
		_fila(q, Rect2(c.position.x + iw + 6, c.position.y, c.size.x - iw - 6, c.size.y), voci, e[3])

func _q_province(r: Rect2) -> void:
	var q := UI.pannello(self, r, UI.foglio(6, 0, Color(.93, .86, .70), Color(.55, .38, .16), 4))
	var w := r.size.x - 16
	var h := r.size.y - 16
	var mh := minf(h * .62, w * 670.0 / 1254.0)
	var mw := mh * 1254.0 / 670.0
	_mappa(q, Rect2(8 + (w - mw) / 2, 8, mw, mh))
	var c := _sezione(q, Rect2(8, mh + 20, w, h - mh - 12), "Province di Roma", "%d province" % v.prov.size())
	var voci := []
	for p in v.prov:
		voci.append({"cid": p.c, "info": "[b]%s[/b]%s\n%s" % [p.n, " (sviluppata)" if p.svil else "", ("Governatore: %s, ancora %d anni di mandato." % [p.gov, p.term]) if p.gov != "" else "Senza governatore: il Senato deve eleggerlo."], "sotto": (p.gov + " · %d ann%s" % [p.term, "o" if int(p.term) == 1 else "i"]) if p.gov != "" else "senza governatore", "col": int(p.gov_f)})
	_fila(q, c, voci, "Roma non ha ancora province")

func _q_foro(r: Rect2) -> void:
	var q := UI.pannello(self, r, UI.foglio(6, 0, Color(.93, .86, .70), Color(.55, .38, .16), 4))
	var fondo := UI.quadro(UI.img("pergamena.webp"), r.size - Vector2(8, 8), true)
	fondo.position = Vector2(4, 4)
	fondo.modulate = Color(1, 1, 1, .5)
	q.add_child(fondo)
	var w := r.size.x - 16
	var h := r.size.y - 16
	var sen := []
	for s in v.foro_sen:
		sen.append({"cid": s.carta, "sen": s, "info": "[b]%s[/b] è nel Foro, senza fazione.\nInfluenza %d · Oratoria %d · Lealtà %d · Talenti %d\nSi può convincere con una persuasione." % [s.n, s.inf, s.ora, s.lea, s.tes]})
	var conc := []
	for cc in v.foro_conc:
		conc.append({"cid": cc, "info": "Concessione nel Foro: il Senato può assegnarla a un senatore."})
	var info := ""
	if int(v.siccita) > 0: info = "Siccità %d" % v.siccita
	_fila(q, _sezione(q, Rect2(8, 8, w * .62 - 6, h * .5 - 6), "Senatori nel Foro", info), sen, "Nessun senatore senza fazione nel Foro")
	_fila(q, _sezione(q, Rect2(8 + w * .62 + 6, 8, w * .38 - 6, h * .5 - 6), "Concessioni nel Foro"), conc, "Nessuna concessione da assegnare")
	var chips := []
	if int(v.carenza) > 0: chips.append("Arruolare costa %d" % v.costo)
	if v.noreclute: chips.append("Niente reclutamento")
	if not v.agrarie.is_empty(): chips.append("Leggi agrarie " + ", ".join(v.agrarie.map(func(a): return ["I", "II", "III"][int(a) - 1])))
	if v.era_finita: chips.append("FINE DELL'ERA")
	var leggi := []
	for cc in v.get("leggi_c", []):
		leggi.append({"cid": cc, "info": ""})
	_fila(q, _sezione(q, Rect2(8, 8 + h * .5 + 6, w * .5 - 6, h * .5 - 6), "Leggi in vigore", " · ".join(chips)), leggi, "Nessuna legge speciale in vigore")
	var ev := []
	for cc in v.get("eventi_c", []):
		ev.append({"cid": cc, "info": ""})
	_fila(q, _sezione(q, Rect2(8 + w * .5 + 6, 8 + h * .5 + 6, w * .5 - 6, h * .5 - 6), "Eventi in corso"), ev, "Nessun evento in corso")

# ---------------------------------------------------------------- barra in alto
func _barra(r: Rect2) -> void:
	UI.pannello(self, r, UI.riquadro(UI.NOTTE, UI.ORO, 0, 0, 0))
	UI.pannello(self, Rect2(0, r.size.y - 3, r.size.x, 3), UI.riquadro(UI.ORO, Color(0, 0, 0, 0), 0, 0, 0))
	var lg := UI.quadro(UI.img("logo.webp"), Vector2(160, 50))
	lg.position = Vector2(10, 4)
	add_child(lg)
	var anno := UI.titolo("Anno %d" % v.turno, 26, UI.ORO2)
	UI.metti(self, anno, Rect2(184, 0, 140, r.size.y))
	var bw := 112.0
	var bx := r.size.x - 3 * (bw + 8) - 4
	var x := 330.0
	# erario, disordini, legioni e flotte sempre in vista
	var stw := 400.0
	var sx := bx - stw - 6
	var ic := UI.quadro(UI.img("talento.png"), Vector2(40, 40))
	ic.position = Vector2(sx, 10)
	add_child(ic)
	UI.metti(self, UI.titolo(str(v.tesoro), 26, UI.ORO2 if v.tesoro >= 60 else Color(1, .45, .35)), Rect2(sx + 44, 0, 76, r.size.y))
	UI.metti(self, UI.testo("DISORDINI", 12, Color(UI.PERG, .7), UI.font_titoli), Rect2(sx + 122, 6, 90, 18))
	UI.metti(self, UI.titolo(str(v.disordini), 24, UI.PERG if int(v.disordini) < 5 else Color(1, .45, .35)), Rect2(sx + 122, 22, 90, 34))
	var lx := sx + 214
	for e in [["legione.webp", v.leg_roma], ["flotta.webp", v.flo_roma]]:
		var im := UI.quadro(UI.img(e[0]), Vector2(36, 36))
		im.position = Vector2(lx, 12)
		add_child(im)
		UI.metti(self, UI.titolo(str(e[1]), 22, UI.PERG), Rect2(lx + 40, 0, 50, r.size.y))
		lx += 94
	var fw := (sx - x - 12) / 7.0
	for i in 7:
		var att: bool = v.fase == CHIAVI_FASI[i]
		var passata: bool = CHIAVI_FASI.find(str(v.fase)) > i
		var q := UI.pannello(self, Rect2(x + 2, 9, fw - 4, 40), UI.riquadro(UI.ROSSO if att else Color(1, 1, 1, .05), UI.ORO2 if att else Color(UI.ORO, .35), 2, 20, 0))
		var col: Color = UI.ORO2 if att else (Color(UI.PERG, .45) if passata else Color(UI.PERG, .8))
		var px := 18
		while px > 11 and UI.font_titoli.get_string_size(NOMI_FASI[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > fw - 16:
			px -= 1
		var nome: String = NOMI_FASI[i]
		if UI.font_titoli.get_string_size(NUM_FASI[i] + "  " + nome, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x < fw - 16:
			nome = NUM_FASI[i] + "  " + nome
		var l := UI.testo(nome, px, col, UI.font_titoli)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.metti(q, l, Rect2(4, 0, fw - 12, 40))
		x += fw
	for qq in [["Regole", "regole"], ["Annali", "diario"], ["Menu", "menu"]]:
		var bt := UI.bottone(qq[0], func(): vai.emit(qq[1]), 19)
		bt.focus_mode = FOCUS_NONE
		UI.metti(self, bt, Rect2(bx, 8, bw, 44))
		bx += bw + 8

# ---------------------------------------------------------------- pezzi comuni
func _sezione(q: Control, r: Rect2, titolo: String, info := "") -> Rect2:
	var p := UI.pannello(q, r, UI.riquadro(Color(.98, .94, .84, .88), Color(.62, .45, .2), 2, 6, 0))
	var th := clampf(r.size.y * .2, 20, 28)
	var tl := UI.testo(titolo.to_upper(), int(th * .7), UI.ROSSO, UI.font_titoli)
	UI.metti(p, tl, Rect2(8, 1, r.size.x * (.6 if info != "" else .95), th))
	if info != "":
		var il := UI.testo(info, int(th * .56), UI.GRIGIO, UI.font_corsivo)
		il.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		UI.metti(p, il, Rect2(r.size.x * .35, 1, r.size.x * .65 - 8, th))
	UI.pannello(p, Rect2(6, th, r.size.x - 12, 1), UI.riquadro(Color(.62, .45, .2, .7), Color(0, 0, 0, 0), 0, 0, 0))
	return Rect2(r.position + Vector2(6, th + 4), r.size - Vector2(12, th + 8))

## una fila di carte che riempie il riquadro (una o due righe)
func _fila(q: Control, r: Rect2, voci: Array, vuoto: String) -> void:
	if voci.is_empty():
		UI.metti(q, UI.testo(vuoto, int(clampf(r.size.y * .12, 13, 17)), UI.GRIGIO, UI.font_corsivo), Rect2(r.position.x + 4, r.position.y, r.size.x - 8, minf(r.size.y, 30)))
		return
	var cap := 22.0 if voci.any(func(e): return e.has("sotto")) else 0.0
	var n := voci.size()
	var best := 0.0
	var righe := 1
	for rr in [1, 2, 3, 4]:
		var per: int = ceili(float(n) / rr)
		var c_h: float = (r.size.y - (rr - 1) * 8 - rr * cap) / rr
		var c_w: float = (r.size.x - (per - 1) * 8) / per
		var hh: float = minf(c_h, c_w * 501.0 / 700.0)
		if hh > best:
			best = hh
			righe = rr
	var ch := best
	var cw := ch * 700.0 / 501.0
	var per_r: int = ceili(float(n) / righe)
	var x0 := r.position.x + maxf(0, (r.size.x - per_r * (cw + 8) + 8) / 2)
	for i in n:
		var x := x0 + (i % per_r) * (cw + 8)
		var y := r.position.y + (i / per_r) * (ch + cap + 8)
		var e: Dictionary = voci[i]
		var c: Control
		if e.has("sen"):
			c = UI.Senatore.new(e.sen)
		else:
			c = UI.Carta.new(str(e.cid))
		var cid: String = str(e.cid)
		var info: String = str(e.get("info", ""))
		c.tocca.connect(func(): lente.emit(cid, info))
		UI.metti(q, c, Rect2(x, y, cw, ch))
		if cap > 0:
			var col: Color = UI.colore(int(v.f[int(e.col)].col)) if int(e.get("col", -1)) >= 0 else Color(.45, .4, .35)
			var b := UI.pannello(q, Rect2(x, y + ch + 1, cw, cap - 2), UI.riquadro(col.darkened(.2), Color(0, 0, 0, 0), 0, 3, 0))
			var l := UI.testo(str(e.get("sotto", "")), 14, Color(1, .95, .85), UI.font_grasso)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			UI.metti(b, l, Rect2(2, 0, cw - 4, cap - 2))

func _mappa(q: Control, r: Rect2) -> void:
	var cornice := UI.pannello(q, r.grow(3), UI.riquadro(Color(.25, .15, .07), Color(.75, .55, .22), 3, 4, 0))
	var mp := UI.quadro(UI.img("tavola_mappa.webp"), r.size)
	mp.position = r.position
	mp.stretch_mode = TextureRect.STRETCH_SCALE
	q.add_child(mp)
	var w := r.size.x
	var h := r.size.y
	var pt := func(n: Vector2) -> Vector2: return r.position + Vector2(n.x * w, n.y * h)
	# province: sigillo col colore del governatore
	var sz := clampf(w * .024, 14, 28)
	for p in v.prov:
		var c: Vector2 = pt.call(PROV.get(str(p.k), Vector2(.5, .5)))
		var col: Color = UI.colore(int(v.f[int(p.gov_f)].col)) if int(p.gov_f) >= 0 else Color(.55, .5, .45)
		var b := Button.new()
		b.flat = true
		b.focus_mode = FOCUS_NONE
		var st := UI.riquadro(col, Color(1, .85, .4) if p.svil else Color(.2, .1, .05), 3 if p.svil else 2, int(sz), 0)
		st.shadow_color = Color(0, 0, 0, .5)
		st.shadow_size = 3
		for k in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(k, st)
		var pp: Dictionary = p
		b.pressed.connect(func(): lente.emit(pp.c, "[b]%s[/b]%s\n%s" % [pp.n, " (sviluppata)" if pp.svil else "", ("Governatore: %s, ancora %d anni di mandato." % [pp.gov, pp.term]) if pp.gov != "" else "Senza governatore: il Senato deve eleggerlo."]))
		UI.metti(q, b, Rect2(c - Vector2(sz, sz) / 2, Vector2(sz, sz)))
		if p.gov == "":
			continue
		var et: String = str(p.gov)
		var lb := UI.testo(et, int(clampf(sz * .62, 11, 16)), Color(1, .93, .75), UI.font_grasso)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.add_theme_color_override("font_outline_color", Color(.12, .06, .02))
		lb.add_theme_constant_override("outline_size", 5)
		UI.metti(q, lb, Rect2(c.x - 70, c.y + sz * .45, 140, sz))
	# Roma: le forze in patria
	var rc: Vector2 = pt.call(ROMA)
	var ih := clampf(w * .032, 18, 36)
	var fr := UI.pannello(q, Rect2(rc.x - ih * 1.6, rc.y + ih * .35, ih * 3.2, ih * 1.05), UI.riquadro(Color(.12, .06, .03, .82), Color(.85, .65, .25), 1, 6, 0))
	for e in [["legione.webp", v.leg_roma, 0.0], ["flotta.webp", v.flo_roma, ih * 1.6]]:
		var im := UI.quadro(UI.img(e[0]), Vector2(ih * .9, ih * .9))
		im.position = Vector2(e[2] + 2, ih * .07)
		fr.add_child(im)
		UI.metti(fr, UI.testo(str(e[1]), int(ih * .6), UI.ORO2, UI.font_titoli), Rect2(e[2] + ih * .95, 0, ih * .7, ih * 1.05))
func _descr_guerra(g: Dictionary) -> String:
	var L := ["[b]%s[/b] · %s" % [g.n, {"attiva": "attiva", "nonpers": "attiva, non combattuta (+1 disordini a turno)", "imminente": "imminente: si attiva il prossimo turno", "inattiva": "inattiva"}[g.stato]]]
	L.append("Forza di terra [b]%d[/b]%s" % [g.terra, (" (×%d per le guerre abbinate)" % g.molt) if int(g.molt) > 1 else ""])
	if int(g.mare) > 0: L.append("Flotta nemica [b]%d[/b]: va battuta prima in mare" % g.mare)
	if int(g.app) > 0: L.append("Servono almeno %d flotte di appoggio per combatterla" % g.app)
	for c in g.capi:
		L.append("Guidata da %s (+%d)" % [Motore.C[c].n, Motore.C[c].f])
	if not g.cmd.is_empty():
		L.append("Comandanti: %s con %d legioni e %d flotte" % [", ".join(g.cmd), g.leg, g.flo])
	var c: Dictionary = Motore.C[g.c]
	L.append("Disastro su %s · Stallo su %s · Bottino %d" % [", ".join(c.D.map(func(x): return str(x))), ", ".join(c.S.map(func(x): return str(x))), c.bottino])
	return "\n".join(L)

# ---------------------------------------------------------------- le schede delle fazioni
func _senatori(f: int) -> Array:
	var L = v.sen.filter(func(s): return int(s.f) == f)
	L.sort_custom(func(a, b): return int(a.inf) > int(b.inf))
	return L
func _scelta_f() -> int:
	if fsel >= 0 and fsel < v.f.size():
		return fsel
	if io >= 0:
		return io
	for i in v.f.size():
		if v.f[i].pensa:
			return i
	return 0
func _q_senato(r: Rect2) -> void:
	var nf: int = v.f.size()
	var f := _scelta_f()
	var th := 54.0
	var tgw := 330.0
	var tw := (r.size.x - tgw - 8) / nf
	for i in nf:
		var g: Dictionary = v.f[i]
		var col := UI.colore(int(g.col))
		var att := i == f
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		var st := UI.riquadro(col if att else col.darkened(.35), Color(.85, .65, .25) if att else Color(0, 0, 0, .3), 2, 0, 0)
		st.corner_radius_top_left = 10
		st.corner_radius_top_right = 10
		for k in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(k, st if k != "hover" else UI.riquadro(col.lightened(.1), Color(.85, .65, .25), 2, 10, 0))
		var ii: int = i
		b.pressed.connect(func():
			fsel = ii
			ridisegna())
		UI.metti(self, b, Rect2(r.position.x + i * tw, r.position.y + (0 if att else 6), tw - 4, th - (0 if att else 6)))
		var tc: Color = UI.INCHIOSTRO if int(g.col) in [3, 5] else Color(1, .95, .85)
		var hh2: float = th - (0 if att else 6)
		UI.metti(b, UI.testo(g.nome, 18 if att else 16, tc, UI.font_titoli), Rect2(10, 0, tw - 20, hh2 * .58))
		var inf := UI.testo("%s%d voti · %d INF" % ["tu · " if i == io else ("IA · " if g.ia else ""), g.voti, g.inf], 13, Color(tc, .9))
		UI.metti(b, inf, Rect2(10, hh2 * .52, tw - 20, hh2 * .45))
		if g.pensa:
			UI.pannello(b, Rect2(tw - 16, 6, 8, 8), UI.riquadro(UI.ORO2, UI.INCHIOSTRO, 1, 4, 0))
	# carte / tabella
	var bx := r.end.x - tgw
	for m in [["carte", "Carte"], ["tabella", "Tabella"], ["tutte", "Tutte"]]:
		var mm: String = m[0]
		var bt := UI.bottone_chiaro(m[1], func():
			modo_sen = mm
			ridisegna(), 17, modo_sen == mm)
		bt.focus_mode = FOCUS_NONE
		UI.metti(self, bt, Rect2(bx, r.position.y + 2, tgw / 3 - 4, th - 6))
		bx += tgw / 3
	var g: Dictionary = v.f[f]
	var col := UI.colore(int(g.col))
	if modo_sen == "tutte":
		_tutte(Rect2(r.position.x, r.position.y + th, r.size.x, r.size.y - th))
		return
	var q := UI.pannello(self, Rect2(r.position.x, r.position.y + th, r.size.x, r.size.y - th), UI.foglio(6, 0, Color(.97, .93, .83), col, 4))
	var w := r.size.x
	var h := r.size.y - th
	# intestazione della fazione
	var capo := ""
	for s in v.sen:
		if s.k == g.capo:
			capo = s.n
	var info := ["Capo: %s" % (capo if capo != "" else "nessuno"), "%d carte in mano" % g.carte]
	if f == io:
		info.insert(1, "Cassa della fazione: %d talenti" % int(mia.get("cassa", 0)))
	if str(g.get("car", "")) != "":
		info.append("IA %s" % g.car)
	UI.metti(q, UI.testo(" · ".join(info), 17, UI.GRIGIO, UI.font_corsivo), Rect2(12, 4, w - 24, 24))
	var area := Rect2(10, 30, w - 20, h - 38)
	var mano: Array = mia.get("mano", []) if f == io else []
	if not mano.is_empty() and modo_sen == "carte":
		var mw := clampf(w * .14, 130, 230)
		_mano(q, Rect2(area.end.x - mw, area.position.y, mw, area.size.y), mano)
		area.size.x -= mw + 10
	if modo_sen == "carte":
		_carte_senatori(q, area, f)
	else:
		_tabella_senatori(q, area, f)

## tutte le fazioni insieme, una riga per fazione
func _tutte(r: Rect2) -> void:
	var q := UI.pannello(self, r, UI.foglio(6, 0, Color(.97, .93, .83), Color(.55, .38, .16), 4))
	var nf: int = v.f.size()
	var rh := (r.size.y - 12) / nf
	var maxn := 1
	for f in nf:
		maxn = maxi(maxn, _senatori(f).size())
	var hmax := minf(rh - 6, ((r.size.x - 176) - (maxn - 1) * 10) / maxn * 501.0 / 700.0)
	for f in nf:
		var g: Dictionary = v.f[f]
		var col := UI.colore(int(g.col))
		var y := 6 + f * rh
		var lab := UI.pannello(q, Rect2(6, y + 2, 150, rh - 6), UI.riquadro(col, Color(.85, .65, .25), 1, 6, 0))
		var tc: Color = UI.INCHIOSTRO if int(g.col) in [3, 5] else Color(1, .95, .85)
		UI.metti(lab, UI.paragrafo(g.nome, 138, 18, tc, UI.font_titoli), Rect2(6, 6, 138, 48))
		UI.metti(lab, UI.paragrafo("%d voti\n%d INF%s" % [g.voti, g.inf, "\nIA" if g.ia else ("\ntu" if f == io else "")], 138, 15, tc), Rect2(6, 54, 138, rh - 60))
		_carte_senatori(q, Rect2(164, y + 2, r.size.x - 176, rh - 6), f, true, hmax)

func _carte_senatori(q: Control, r: Rect2, f: int, una_riga := false, hmax := 0.0) -> void:
	var L := _senatori(f)
	if L.is_empty():
		UI.metti(q, UI.testo("Nessun senatore", 18, UI.GRIGIO, UI.font_corsivo), Rect2(r.position, Vector2(r.size.x, 30)))
		return
	var n := L.size()
	var cap := 20.0 if not una_riga else 0.0
	var best := 0.0
	var righe := 1
	for rr in ([1] if una_riga else [1, 2, 3]):
		var per: int = ceili(float(n) / rr)
		var c_h: float = (r.size.y - rr * cap - (rr - 1) * 6) / rr
		var c_w: float = (r.size.x - (per - 1) * 10) / per
		var hh: float = minf(c_h, c_w * 501.0 / 700.0)
		if hh > best:
			best = hh
			righe = rr
	var ch := best if hmax <= 0 else minf(best, hmax)
	var cw := ch * 700.0 / 501.0
	var per_r: int = ceili(float(n) / righe)
	var x0 := r.position.x + (maxf(0, (r.size.x - per_r * (cw + 10) + 10) / 2) if not una_riga else 0.0)
	var capo: String = v.f[f].capo
	for i in n:
		var s: Dictionary = L[i]
		var x := x0 + (i % per_r) * (cw + 10)
		var y := r.position.y + (i / per_r) * (ch + cap + 6)
		var c := UI.Senatore.new(s, s.k == capo)
		c.tocca.connect(func(): lente.emit(s.carta, _descr(s)))
		UI.metti(q, c, Rect2(x, y, cw, ch))
		# concessioni sotto la carta
		var t := ""
		if not s.conc.is_empty():
			t = ", ".join(s.conc.map(func(cc): return Motore.C[cc].n))
		if cap <= 0:
			continue
		var cl := UI.testo(t, int(clampf(cap * .72, 12, 16)), UI.VERDE, UI.font_grasso)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.metti(q, cl, Rect2(x, y + ch, cw, cap))

func _mano(q: Control, r: Rect2, mano: Array) -> void:
	UI.metti(q, UI.testo("LA TUA MANO", 15, UI.ROSSO, UI.font_titoli), Rect2(r.position.x, r.position.y, r.size.x, 20))
	var n := mano.size()
	var ch := minf((r.size.y - 24) / maxf(1, ceilf(n / 2.0)) - 4, r.size.x / 2 * 501.0 / 700.0)
	var cols := 2
	if n <= 2 or (r.size.y - 24) / n - 4 >= r.size.x * 501.0 / 700.0 * .8:
		cols = 1
		ch = minf((r.size.y - 24) / n - 4, r.size.x * 501.0 / 700.0)
	var cw := ch * 700.0 / 501.0
	for i in n:
		var cid: String = str(mano[i])
		var c := UI.Carta.new(cid)
		c.tocca.connect(func(): lente.emit(cid, ""))
		UI.metti(q, c, Rect2(r.position.x + (i % cols) * (cw + 4), r.position.y + 24 + (i / cols) * (ch + 4), cw, ch))

func _tabella_senatori(q: Control, r: Rect2, f: int) -> void:
	var L := _senatori(f)
	var cols := ["MIL", "ORA", "LEA", "INF", "POP", "CAV", "TAL", "VOTI"]
	var n := L.size() + 1
	var rh := clampf(r.size.y / n, 22, 44)
	var px := int(clampf(rh * .58, 13, 22))
	var w := r.size.x
	var nw := w * .24
	var lw := w * .24
	var cw := (w - nw - lw) / (cols.size() + 2.2)
	var y := r.position.y
	UI.metti(q, UI.testo("SENATORE", px - 3, UI.GRIGIO, UI.font_titoli), Rect2(r.position.x, y, nw, rh))
	for i in cols.size():
		var l := UI.testo(cols[i], px - 4, UI.GRIGIO, UI.font_titoli)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.metti(q, l, Rect2(r.position.x + nw + i * cw, y, cw, rh))
	UI.metti(q, UI.testo("CARICA E LUOGO", px - 4, UI.GRIGIO, UI.font_titoli), Rect2(r.position.x + nw + cols.size() * cw + 8, y, lw, rh))
	UI.metti(q, UI.testo("CONCESSIONI", px - 4, UI.GRIGIO, UI.font_titoli), Rect2(r.position.x + nw + cols.size() * cw + lw + 8, y, w - (nw + cols.size() * cw + lw + 8), rh))
	y += rh
	var capo: String = v.f[f].capo
	for s in L:
		var riga := Button.new()
		riga.flat = true
		riga.focus_mode = FOCUS_NONE
		riga.add_theme_stylebox_override("hover", UI.riquadro(Color(UI.ORO, .25)))
		riga.add_theme_stylebox_override("normal", UI.riquadro(Color(0, 0, 0, .04) if L.find(s) % 2 == 0 else Color(0, 0, 0, 0)))
		var ss: Dictionary = s
		riga.pressed.connect(func(): lente.emit(ss.carta, _descr(ss)))
		UI.metti(q, riga, Rect2(r.position.x, y, w, rh))
		var nc: Color = UI.INCHIOSTRO if s.dove == "roma" else UI.GRIGIO
		UI.metti(riga, UI.testo(("[Capo] " if s.k == capo else "") + s.n, px, nc, UI.font_grasso if s.k == capo else UI.font_testo), Rect2(4, 0, nw - 6, rh))
		var vals := [s.mil, s.ora, s.lea, s.inf, s.pop, s.cav, s.tes, s.voti]
		for i in vals.size():
			var l := UI.testo(str(vals[i]), px, UI.ROSSO if i == 3 else UI.INCHIOSTRO, UI.font_grasso if i == 3 else UI.font_testo)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			UI.metti(riga, l, Rect2(nw + i * cw, 0, cw, rh))
		var et := []
		if s.uff != "": et.append(UFF[s.uff])
		if s.luogo != "": et.append(s.luogo)
		if s.corr: et.append("corrotto")
		UI.metti(riga, UI.testo(", ".join(et), px - 3, UI.ROSSO if s.uff != "" else UI.BLU, UI.font_corsivo), Rect2(nw + cols.size() * cw + 8, 0, lw, rh))
		UI.metti(riga, UI.testo(", ".join(s.conc.map(func(cc): return Motore.C[cc].n)), px - 3, UI.VERDE), Rect2(nw + cols.size() * cw + lw + 8, 0, w - (nw + cols.size() * cw + lw + 12), rh))
		y += rh

func _descr(s: Dictionary) -> String:
	var L := []
	L.append("[b]%s[/b]%s" % [s.n, "  ·  capo dei %s" % v.f[int(s.f)].nome if int(s.f) >= 0 and v.f[int(s.f)].capo == s.k else ""])
	if s.uff != "": L.append("Carica: [b]%s[/b]" % UFF[s.uff])
	if s.luogo != "": L.append("Ora: %s" % s.luogo)
	L.append("Militare %d · Oratoria %d · Lealtà %d" % [s.mil, s.ora, s.lea])
	L.append("Influenza [b]%d[/b] · Popolarità %d · Cavalieri %d · Talenti %d" % [s.inf, s.pop, s.cav, s.tes])
	L.append("Voti in Senato: %d" % s.voti)
	if s.exc: L.append("Ex console: può essere eletto Censore.")
	if s.corr: L.append("[color=#8c2219]Corrotto: può subire un processo minore.[/color]")
	if int(s.leg) + int(s.flo) > 0: L.append("Comanda %d legioni e %d flotte." % [s.leg, s.flo])
	for c in s.conc:
		L.append("Concessione: %s" % Motore.C[c].n)
	return "\n".join(L)

# ---------------------------------------------------------------- a destra: decisione e cronaca
func _destra(r: Rect2, p: Variant) -> void:
	var q := UI.pannello(self, r, UI.foglio(10, 0, UI.PERG, UI.ROSSO, 4))
	var w := r.size.x
	var h := r.size.y
	if p is Dictionary and not tv:
		var dh := h
		if p.k in ["scelta", "multi"]:
			var o: Array = p.o
			if not o.any(func(x): return x is Dictionary and str(x.get("c", "")) != ""):
				var bcols := 2 if w > 620 and o.size() > 3 else 1
				dh = minf(h, _alto_testa(p, w) + ceilf(o.size() / float(bcols)) * 62.0 + 80)
		elif p.k == "numero":
			dh = minf(h, _alto_testa(p, w) + 260)
		_decisione(q, Rect2(0, 0, w, dh), p)
		if h - dh > 120:
			_cronaca(q, Rect2(0, dh, w, h - dh))
	else:
		_cronaca(q, Rect2(0, 0, w, h))

func _cronaca(q: Control, r: Rect2) -> void:
	var y := r.position.y + 8
	var w := r.size.x
	if v.proposta != null:
		var pp := UI.pannello(q, Rect2(10, y, w - 20, 86), UI.riquadro(Color(.55, .13, .1, .92), UI.ORO, 2, 8, 0))
		UI.metti(pp, UI.testo("IN VOTAZIONE", 15, UI.ORO2, UI.font_titoli), Rect2(10, 4, w - 40, 22))
		UI.metti(pp, UI.paragrafo(str(v.proposta.t), w - 44, 18, UI.PERG), Rect2(10, 26, w - 44, 56))
		y += 96
	var chi := ""
	for g in v.f:
		if g.pensa:
			chi = "%s: %s" % [g.nome, g.cosa]
	if chi != "":
		UI.metti(q, UI.testo("In attesa · " + chi, 17, UI.ROSSO, UI.font_corsivo), Rect2(14, y, w - 28, 24))
		y += 28
	UI.metti(q, UI.titolo("Cronaca", 22, UI.ROSSO), Rect2(14, y, w - 28, 30))
	UI.pannello(q, Rect2(14, y + 30, w - 28, 2), UI.riquadro(UI.ORO, Color(0, 0, 0, 0), 0, 0, 0))
	y += 38
	var L: Array = v.log
	var rh := 24.0
	var i := L.size() - 1
	while i >= 0 and y + rh < r.end.y - 6:
		var e: Array = L[i]
		var tipo := str(e[2])
		var col: Color = UI.ROSSO if tipo in ["fase", "fine", "tradimento"] else (UI.BLU if tipo in ["voce", "accordo"] else UI.INCHIOSTRO)
		var t := str(e[1])
		var px := 16
		var hh := UI.alto(t, w - 36, px)
		if y + hh > r.end.y - 6:
			break
		var l := UI.paragrafo(t, w - 36, px, col, UI.font_grasso if tipo == "fase" else UI.font_testo)
		UI.metti(q, l, Rect2(18, y, w - 36, hh))
		y += hh + 4
		i -= 1

func _alto_testa(p: Dictionary, w: float) -> float:
	var aw := w - 28
	var y := 48.0
	var sp: String = str(p.get("s", ""))
	if sp != "":
		var spx := 18
		while spx > 14 and UI.alto(sp, aw, spx) > 110:
			spx -= 1
		y += minf(UI.alto(sp, aw, spx) + 4, 116) + 6
	if guida != "":
		y += minf(UI.alto(guida, aw - 20, 16) + 34, 300) + 8
	return y
func _decisione(q: Control, r: Rect2, p: Dictionary) -> void:
	var w := r.size.x
	var x0 := r.position.x + 14
	var y := r.position.y + 10
	var aw := w - 28
	var tt := str(p.get("t", ""))
	var tpx := 26
	while tpx > 17 and UI.font_titoli.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, tpx).x > aw:
		tpx -= 1
	UI.metti(q, UI.titolo(tt, tpx, UI.ROSSO), Rect2(x0, y, aw, 36))
	y += 38
	var sp: String = str(p.get("s", ""))
	if sp != "":
		var spx := 18
		while spx > 14 and UI.alto(sp, aw, spx) > 110:
			spx -= 1
		var sh := minf(UI.alto(sp, aw, spx) + 4, 116)
		UI.metti(q, UI.paragrafo(sp, aw, spx, UI.INCHIOSTRO), Rect2(x0, y, aw, sh))
		y += sh + 6
	if guida != "":
		var gpx := 16
		var gh := minf(UI.alto(guida, aw - 20, gpx) + 34, r.size.y * .28)
		var gp := UI.pannello(q, Rect2(x0, y, aw, gh), UI.riquadro(Color(.98, .92, .74), UI.ORO, 2, 8, 0))
		UI.metti(gp, UI.testo("GUIDA", 14, UI.ORO.darkened(.35), UI.font_titoli), Rect2(10, 2, aw - 20, 22))
		UI.metti(gp, UI.ricco(guida, aw - 20, gpx), Rect2(10, 24, aw - 20, gh - 28))
		y += gh + 8
	var piede := Rect2(x0, r.end.y - 62, aw, 52)
	var area := Rect2(x0, y, aw, piede.position.y - y - 8)
	match p.k:
		"scelta": _scelte(q, area, piede, p, false)
		"multi": _scelte(q, area, piede, p, true)
		"numero": _numero(q, area, piede, p)
		"tesoro": _tesoro(q, area, piede, p)

func _sen_di(op: Dictionary) -> Dictionary:
	var k := str(op.get("sen", ""))
	if k == "":
		return {}
	for s in v.sen + v.get("foro_sen", []):
		if s.k == k:
			return s
	return {}

func _scelte(q: Control, area: Rect2, piede: Rect2, p: Dictionary, multi: bool) -> void:
	var o: Array = p.o
	var ci := []
	var bi := []
	for i in o.size():
		if o[i] is Dictionary and str(o[i].get("c", "")) != "":
			ci.append(i)
		else:
			bi.append(i)
	# i pulsanti senza carta stanno in fondo
	var bcols := 2 if area.size.x > 620 and bi.size() > 3 else 1
	var brh := 54.0
	var bh := ceilf(bi.size() / float(bcols)) * brh
	if ci.is_empty():
		brh = clampf(area.size.y / maxf(1, ceilf(bi.size() / float(bcols))), 46, 62)
		bh = minf(area.size.y, ceilf(bi.size() / float(bcols)) * brh)
	bh = minf(bh, area.size.y * (.45 if not ci.is_empty() else 1.0))
	var pagine := 1
	var mostra_c := []
	if not ci.is_empty():
		var ca := Rect2(area.position, Vector2(area.size.x, area.size.y - bh - (8 if bh > 0 else 0)))
		var cap := 46.0
		var n := ci.size()
		var lay := [1, 0.0, n]
		for cols in [1, 2, 3, 4]:
			var cw: float = (ca.size.x - (cols - 1) * 10) / cols
			var ch: float = cw * 501.0 / 700.0
			var rows: int = int((ca.size.y + 8) / (ch + cap + 8))
			if rows < 1:
				ch = ca.size.y - cap
				cw = ch * 700.0 / 501.0
				rows = 1
			var per: int = mini(n, rows * cols)
			# meglio carte grandi, ma tutte in una pagina se possibile
			var punti: float = cw * (1.0 if per >= n else float(per) / n)
			if cw >= 150 and punti > float(lay[1]):
				lay = [cols, punti, per]
		var cols: int = lay[0]
		var cw: float = (ca.size.x - (cols - 1) * 10) / cols
		var ch: float = minf(cw * 501.0 / 700.0, ca.size.y - cap)
		cw = minf(cw, ch * 700.0 / 501.0)
		var per: int = maxi(1, lay[2])
		pagine = ceili(float(n) / per)
		_pag = clampi(_pag, 0, pagine - 1)
		var da := _pag * per
		var tot_w: float = cols * (cw + 10) - 10
		var xs := ca.position.x + (ca.size.x - tot_w) / 2
		for j in range(da, mini(n, da + per)):
			var i: int = ci[j]
			var k := j - da
			var x := xs + (k % cols) * (cw + 10)
			var y := ca.position.y + (k / cols) * (ch + cap + 8)
			var op: Dictionary = o[i]
			var s := _sen_di(op)
			if not s.is_empty() and str(s.carta) != str(op.c):
				s = {}
			var c: Control
			if not s.is_empty():
				var capo := false
				if int(s.f) >= 0:
					capo = v.f[int(s.f)].capo == s.k
				c = UI.Senatore.new(s, capo)
			else:
				c = UI.Carta.new(str(op.c))
			c.set("acceso", i == consiglio)
			c.set("sel", sel.has(i))
			c.tocca.connect(func(): _tocca(i, multi))
			UI.metti(q, c, Rect2(x, y, cw, ch))
			var on: bool = sel.has(i)
			var cap_p := UI.pannello(q, Rect2(x, y + ch + 1, cw, cap - 3), UI.riquadro(UI.ROSSO if on else Color(.93, .87, .72), Color(.62, .45, .2), 1, 4, 0))
			var d := str(op.get("d", ""))
			var tpx := 15
			while tpx > 12 and UI.alto(str(op.t), cw - 10, tpx, UI.font_grasso) > cap - 4:
				tpx -= 1
			var tl := UI.paragrafo(str(op.t), cw - 10, tpx, UI.PERG if on else UI.INCHIOSTRO, UI.font_grasso)
			tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tl.max_lines_visible = 2
			tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			UI.metti(cap_p, tl, Rect2(5, 1, cw - 10, cap - 5))
			c.tooltip_text = str(op.t) + ("\n" + d if d != "" else "")
			# lente: vedere la carta in grande senza sceglierla
			var ss: Dictionary = s
			var info: String = (_descr(ss) if not ss.is_empty() else "") + ("\n\n[i]%s[/i]" % d if d != "" else "")
			var lb := UI.bottone_chiaro("Vedi", func(): lente.emit(str(op.c), info.strip_edges()), 13)
			lb.focus_mode = FOCUS_NONE
			lb.modulate = Color(1, 1, 1, .9)
			UI.metti(q, lb, Rect2(x + cw - 52, y + ch - 30, 48, 26))
	if not bi.is_empty():
		var by := area.end.y - bh
		var bw := area.size.x / bcols
		var rh := bh / maxf(1, ceilf(bi.size() / float(bcols)))
		for j in bi.size():
			var i: int = bi[j]
			var op: Dictionary = o[i]
			var x := area.position.x + (j % bcols) * bw
			var y := by + (j / bcols) * rh
			var acceso := sel.has(i)
			var b := UI.bottone_chiaro("", func(): _tocca(i, multi), 20, acceso)
			b.focus_mode = FOCUS_NONE
			if i == consiglio:
				b.add_theme_stylebox_override("normal", UI.foglio(8, 6, Color(1, .95, .75), UI.ORO2, 4))
			UI.metti(q, b, Rect2(x + 2, y + 2, bw - 4, rh - 4))
			var tc: Color = UI.PERG if acceso else UI.INCHIOSTRO
			var d := str(op.get("d", ""))
			var tpx := int(clampf(rh * .34, 15, 21))
			var tl := UI.testo(str(op.t), tpx, tc, UI.font_grasso)
			UI.metti(b, tl, Rect2(12, 1 if d != "" else 0, bw - 28, (rh - 4) * (.56 if d != "" else 1.0)))
			if d != "":
				UI.metti(b, UI.testo(d, maxi(12, tpx - 4), tc if acceso else UI.GRIGIO), Rect2(12, (rh - 4) * .5, bw - 28, (rh - 4) * .46))
	var bx := piede.position.x
	UI.metti(q, UI.bottone_chiaro("Consiglio", func(): vai.emit("consiglio"), 17), Rect2(bx, piede.position.y, 124, piede.size.y))
	if pagine > 1:
		var px0 := bx + 132
		UI.metti(q, UI.bottone_chiaro("Altre %d/%d" % [_pag + 1, pagine], func():
			_pag = (_pag + 1) % pagine
			ridisegna(), 16), Rect2(px0, piede.position.y, 116, piede.size.y))
	if multi:
		var mn: int = int(p.get("min", 0))
		var mx: int = int(p.get("max", 99))
		var ok := UI.bottone("Conferma (%d)" % sel.size(), func(): _invia(sel.duplicate()), 18)
		ok.disabled = sel.size() < mn or sel.size() > mx
		var okw := minf(190, piede.size.x - 262)
		UI.metti(q, ok, Rect2(piede.end.x - okw, piede.position.y, okw, piede.size.y))
func _tocca(i: int, multi: bool) -> void:
	if not multi:
		_invia(i)
		return
	if sel.has(i):
		sel.erase(i)
	else:
		sel.append(i)
		var mx: int = int(mia.pend.get("max", 99))
		while sel.size() > mx:
			sel.pop_front()
	ridisegna()
func _invia(x: Variant) -> void:
	risposta.emit(x)
func _numero(q: Control, area: Rect2, piede: Rect2, p: Dictionary) -> void:
	var mn: int = int(p.get("min", 0))
	var mx: int = int(p.get("max", 0))
	numero = clampi(numero, mn, mx)
	var cx := area.position.x + area.size.x / 2
	var cy := area.position.y + area.size.y / 2
	var n := UI.titolo(str(numero), 64, UI.INCHIOSTRO)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.metti(q, n, Rect2(cx - 90, cy - 50, 180, 90))
	var passi := [[-10, "-10"], [-1, "-1"], [1, "+1"], [10, "+10"]]
	var bw := clampf((area.size.x - 170) / 4.0 - 8, 54, 100)
	var xs := [cx - 85 - 2 * (bw + 8), cx - 85 - (bw + 8), cx + 85 + 8, cx + 85 + bw + 16]
	for i in 4:
		var d: int = passi[i][0]
		UI.metti(q, UI.bottone_chiaro(passi[i][1], func():
			numero = clampi(numero + d, mn, mx)
			ridisegna(), 22), Rect2(xs[i], cy - 35, bw, 64))
	UI.metti(q, UI.testo("da %d a %d" % [mn, mx], 18, UI.GRIGIO), Rect2(cx - 90, cy + 40, 180, 30)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.metti(q, UI.bottone_chiaro("Consiglio", func(): vai.emit("consiglio"), 17), Rect2(piede.position.x, piede.position.y, 124, piede.size.y))
	UI.metti(q, UI.bottone("Conferma %d" % numero, func(): _invia(numero), 20), Rect2(piede.end.x - 200, piede.position.y, 200, piede.size.y))
## redistribuzione: talenti fra senatori e cassa, e doni allo Stato
func _tesoro(q: Control, area: Rect2, piede: Rect2, p: Dictionary) -> void:
	var L = v.sen.filter(func(s): return int(s.f) == io and s.dove != "ribelle" and s.dove != "prigione")
	if tesoro.is_empty():
		tesoro = {"tes": {}, "cassa": int(mia.get("cassa", 0)), "dona": {}}
		for s in L:
			tesoro.tes[s.k] = int(s.tes)
	var n = L.size() + 1
	var rh := clampf(area.size.y / n, 38, 64)
	var w := area.size.x
	var y := area.position.y
	var px := int(clampf(rh * .42, 16, 24))
	for s in L + [null]:
		var k: String = s.k if s != null else ""
		var nome: String = s.n if s != null else "Cassa della fazione (segreta)"
		var val: int = int(tesoro.tes[k]) if s != null else int(tesoro.cassa)
		UI.metti(q, UI.testo(nome, px, UI.INCHIOSTRO, UI.font_grasso if s == null else UI.font_testo), Rect2(area.position.x + 6, y, w * .34, rh))
		var vl := UI.titolo(str(val), px + 4, UI.ROSSO)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.metti(q, vl, Rect2(area.position.x + w * .34, y, w * .1, rh))
		if s != null:
			var bx := area.position.x + w * .45
			for d in [-5, -1, 1, 5]:
				var dd: int = d
				var kk := k
				UI.metti(q, UI.bottone_chiaro(("%+d" % d), func(): _sposta_tes(kk, dd), px - 2), Rect2(bx, y + 3, w * .075, rh - 6))
				bx += w * .08
			var don: int = int(tesoro.dona.get(k, 0))
			var tdon := "Dona: %d" % don if don > 0 else "Dona allo Stato"
			UI.metti(q, UI.bottone_chiaro(tdon, func(): _dona(kk_ret(k)), px - 4, don > 0), Rect2(bx + 6, y + 3, area.end.x - bx - 12, rh - 6))
		y += rh
	UI.metti(q, UI.testo("Il denaro della cassa difende dalle persuasioni; quello dei senatori serve per corrompere, giochi e cavalieri, e si perde se il senatore muore.", 16, UI.GRIGIO, UI.font_corsivo), Rect2(piede.position.x, piede.position.y - 26, piede.size.x, 24))
	UI.metti(q, UI.bottone("Fatto", func(): _invia(tesoro.duplicate(true)), 24), Rect2(piede.end.x - 220, piede.position.y, 220, piede.size.y))
func kk_ret(k: String) -> String:
	return k
func _sposta_tes(k: String, d: int) -> void:
	if d > 0:
		var x := mini(d, int(tesoro.cassa))
		tesoro.cassa -= x
		tesoro.tes[k] += x
	else:
		var x := mini(-d, int(tesoro.tes[k]) - int(tesoro.dona.get(k, 0)))
		tesoro.tes[k] -= x
		tesoro.cassa += x
	ridisegna()
func _dona(k: String) -> void:
	var cur: int = int(tesoro.dona.get(k, 0))
	var nxt = {0: 10, 10: 25, 25: 50, 50: 0}[cur]
	if nxt > int(tesoro.tes[k]):
		nxt = 0
	tesoro.dona[k] = nxt
	ridisegna()

# ---------------------------------------------------------------- diario e battaglie
func _battaglia() -> void:
	var b: Dictionary = v.battaglia
	var W := _dim().x
	var H := _dim().y
	var pw := minf(760.0, W * .5)
	var ph := 330.0
	var q := Control.new()
	q.name = "Battaglia"
	q.mouse_filter = MOUSE_FILTER_IGNORE
	UI.metti(self, q, Rect2((W - pw) / 2, H * .22, pw, ph))
	UI.pannello(q, Rect2(Vector2.ZERO, Vector2(pw, ph)), UI.foglio(12, 0, Color(.14, .09, .06, .96), UI.ORO, 4))
	var bt := UI.quadro(UI.img("battaglia.webp"), Vector2(pw - 8, 120), true)
	bt.position = Vector2(4, 4)
	bt.modulate = Color(1, 1, 1, .8)
	q.add_child(bt)
	var nomi := {"S": "SCONFITTA", "D": "DISASTRO", "T": "STALLO", "P": "PAREGGIO", "V": "VITTORIA"}
	var guerra: String = Motore.C[b.c].n if Motore.C.has(b.c) else ""
	var tl := UI.titolo(("Battaglia navale: " if b.mare else "") + guerra, 26, UI.ORO2)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.metti(q, tl, Rect2(0, 128, pw, 36))
	var roll := Time.get_ticks_msec() < _dadi_anim
	var d: Array = b.dadi
	for i in 3:
		var dv: int = randi_range(1, 6) if roll else int(d[i])
		var dado := Dado.new()
		dado.n = dv
		dado.nero = i == 0
		UI.metti(q, dado, Rect2(pw / 2 - 135 + i * 95, 170, 76, 76))
	var fl := UI.testo("Roma %d contro %d" % [b.forza, b.nemico], 22, UI.PERG, UI.font_titoli)
	UI.metti(q, fl, Rect2(24, 170, pw / 2 - 160, 76))
	if not roll:
		var e := UI.titolo(nomi.get(b.esito, ""), 40, UI.ORO2 if b.esito == "V" else Color(1, .5, .4))
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.metti(q, e, Rect2(0, 252, pw, 50))
		var pr := UI.testo("totale %d · perse %d legioni e %d flotte" % [b.tot, b.pl if int(b.pl) < 99 else 99, b.pf if int(b.pf) < 99 else 99], 18, UI.PERG)
		pr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.metti(q, pr, Rect2(0, 298, pw, 26))
class Dado extends Control:
	var n := 1
	var nero := false
	func _draw() -> void:
		var s := size.x
		draw_style_box(UI.riquadro(UI.NOTTE if nero else UI.PERG, UI.ORO, 3, 12, 0), Rect2(Vector2.ZERO, size))
		var c: Color = UI.PERG if nero else UI.INCHIOSTRO
		var P := {1: [[.5, .5]], 2: [[.27, .27], [.73, .73]], 3: [[.25, .25], [.5, .5], [.75, .75]], 4: [[.27, .27], [.73, .27], [.27, .73], [.73, .73]], 5: [[.27, .27], [.73, .27], [.5, .5], [.27, .73], [.73, .73]], 6: [[.27, .24], [.73, .24], [.27, .5], [.73, .5], [.27, .76], [.73, .76]]}
		for pt in P[clampi(n, 1, 6)]:
			draw_circle(Vector2(pt[0], pt[1]) * s, s * .085, c)

func _finale() -> void:
	var W := _dim().x
	var H := _dim().y
	var q := UI.pannello(self, Rect2(W * .2, H * .2, W * .6, H * .56), UI.foglio(14, 0, UI.PERG, UI.ORO, 5))
	var w := W * .6
	var ill := UI.quadro(UI.img("senato.webp"), Vector2(w - 10, H * .2), true)
	ill.position = Vector2(5, 5)
	q.add_child(ill)
	var vin: int = int(v.vincitore)
	var t := UI.titolo("Vincono i %s!" % v.f[vin].nome if vin >= 0 else "Roma è caduta", 44, UI.ROSSO)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.metti(q, t, Rect2(0, H * .21, w, 60))
	var e := UI.paragrafo(str(v.esito), w - 80, 24)
	e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.metti(q, e, Rect2(40, H * .21 + 64, w - 80, 70))
	var y := H * .21 + 140
	var L := range(v.f.size())
	L.sort_custom(func(a, b): return int(v.f[a].inf) > int(v.f[b].inf))
	for f in L:
		var g: Dictionary = v.f[f]
		UI.pannello(q, Rect2(w * .2, y + 6, 18, 18), UI.riquadro(UI.colore(int(g.col)), UI.INCHIOSTRO, 1, 3, 0))
		UI.metti(q, UI.testo(g.nome, 22, UI.INCHIOSTRO, UI.font_grasso), Rect2(w * .2 + 28, y, w * .35, 30))
		UI.metti(q, UI.testo("%d Influenza" % g.inf, 22), Rect2(w * .58, y, w * .25, 30))
		y += 32
	UI.metti(q, UI.bottone_chiaro("Scarica il log", func(): vai.emit("log"), 22), Rect2(w / 2 - 340, H * .56 - 76, 320, 60))
	UI.metti(q, UI.bottone("Nuova partita", func(): vai.emit("nuova"), 24), Rect2(w / 2 + 20, H * .56 - 76, 320, 60))
