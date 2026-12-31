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
var modo_sen := "carte"         # "carte" o "tabella"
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
	var p: Variant = mia.get("pend")
	var n: int = int(p.nd) if p is Dictionary else -1
	if n != _nd:
		_nd = n
		sel = []
		_pag = 0
		consiglio = -1
		if p is Dictionary:
			numero = int(p.get("min", 0))
			if p.k == "numero" and p.has("proposto"):
				numero = int(p.proposto)
			tesoro = {}
	var b: Dictionary = v.get("battaglia", {})
	if not b.is_empty() and int(b.get("n", -1)) != _batt_vista:
		_batt_vista = int(b.n)
		_batt_fino = Time.get_ticks_msec() + 4200
		_dadi_anim = Time.get_ticks_msec() + 900
	ridisegna()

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
	var bh := 60.0
	_barra(Rect2(0, 0, W, bh))
	var p: Variant = mia.get("pend")
	var rw := clampf(W * .27, 340, 560)
	if tv:
		rw = clampf(W * .22, 300, 460)
	elif p is Dictionary and p.k == "tesoro":
		rw = clampf(W * .42, 480, 860)
	var lw := W - rw - 24
	var tab_h := floorf((H - bh - 24) * .54)
	_tabellone(Rect2(8, bh + 8, lw, tab_h))
	_tribuna(Rect2(8, bh + 16 + tab_h, lw, H - bh - 24 - tab_h))
	_destra(Rect2(W - rw - 8, bh + 8, rw, H - bh - 16), p)
	if Time.get_ticks_msec() < _batt_fino:
		_battaglia()
	if v.fine:
		_finale()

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
	var fw := (bx - x - 12) / 7.0
	for i in 7:
		var att: bool = v.fase == CHIAVI_FASI[i]
		var passata: bool = CHIAVI_FASI.find(str(v.fase)) > i
		var q := UI.pannello(self, Rect2(x + 2, 9, fw - 4, 40), UI.riquadro(UI.ROSSO if att else Color(1, 1, 1, .05), UI.ORO2 if att else Color(UI.ORO, .35), 2, 20, 0))
		var col: Color = UI.ORO2 if att else (Color(UI.PERG, .45) if passata else Color(UI.PERG, .8))
		var px := int(clampf(fw * .13, 12, 18))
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

# ---------------------------------------------------------------- il tabellone
func _tabellone(r: Rect2) -> void:
	var q := UI.pannello(self, r, UI.foglio(10, 0, Color(.93, .86, .70), Color(.55, .38, .16), 4))
	var fondo := UI.quadro(UI.img("pergamena.webp"), r.size - Vector2(8, 8), true)
	fondo.position = Vector2(4, 4)
	fondo.modulate = Color(1, 1, 1, .5)
	q.add_child(fondo)
	var colw := clampf(r.size.x * .28, 230, 380)
	var aw := r.size.x - colw - 18
	var ah := r.size.y - 12
	var mw := minf(aw, ah * 1254.0 / 670.0)
	var mh := mw * 670.0 / 1254.0
	var mappa := Rect2(6, 6, mw, mh)
	var resto_h := ah - mh
	var cx := mw + 12
	var cw := r.size.x - cx - 6
	if resto_h >= 90:
		# striscia sotto la mappa: erario e leggi; a destra Foro e Curia
		_erario(q, Rect2(6, mh + 12, mw * .48, resto_h - 6))
		_leggi(q, Rect2(6 + mw * .48 + 8, mh + 12, mw * .52 - 8, resto_h - 6))
		var hh := r.size.y - 12
		_foro(q, Rect2(cx, 6, cw, hh * .55 - 4))
		_curia(q, Rect2(cx, 6 + hh * .55 + 4, cw, hh * .45 - 4))
	else:
		var hh := r.size.y - 12
		var he := clampf(hh * .25, 96, 150)
		_erario(q, Rect2(cx, 6, cw, he))
		var rest := hh - he - 8
		_foro(q, Rect2(cx, 6 + he + 8, cw, rest * .42 - 6))
		_curia(q, Rect2(cx, 6 + he + 8 + rest * .42, cw, rest * .30 - 6))
		_leggi(q, Rect2(cx, 6 + he + 8 + rest * .72, cw, rest * .28))
	_mappa(q, mappa)

func _sezione(q: Control, r: Rect2, titolo: String, info := "") -> Rect2:
	var p := UI.pannello(q, r, UI.riquadro(Color(.98, .94, .84, .88), Color(.62, .45, .2), 2, 6, 0))
	var th := clampf(r.size.y * .2, 20, 28)
	var tl := UI.testo(titolo.to_upper(), int(th * .7), UI.ROSSO, UI.font_titoli)
	UI.metti(p, tl, Rect2(8, 1, r.size.x * .6, th))
	if info != "":
		var il := UI.testo(info, int(th * .56), UI.GRIGIO, UI.font_corsivo)
		il.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		UI.metti(p, il, Rect2(r.size.x * .35, 1, r.size.x * .65 - 8, th))
	UI.pannello(p, Rect2(6, th, r.size.x - 12, 1), UI.riquadro(Color(.62, .45, .2, .7), Color(0, 0, 0, 0), 0, 0, 0))
	return Rect2(r.position + Vector2(6, th + 4), r.size - Vector2(12, th + 8))

## una fila di carte che riempie il riquadro (una o due righe)
func _fila(q: Control, r: Rect2, voci: Array, vuoto: String) -> void:
	if voci.is_empty():
		UI.metti(q, UI.testo(vuoto, int(clampf(r.size.y * .16, 13, 17)), UI.GRIGIO, UI.font_corsivo), Rect2(r.position.x + 4, r.position.y, r.size.x - 8, minf(r.size.y, 30)))
		return
	var n := voci.size()
	var best := 0.0
	var righe := 1
	for rr in [1, 2, 3]:
		var per: int = ceili(float(n) / rr)
		var c_h: float = (r.size.y - (rr - 1) * 6) / rr
		var c_w: float = (r.size.x - (per - 1) * 6) / per
		var hh: float = minf(c_h, c_w * 501.0 / 700.0)
		if hh > best:
			best = hh
			righe = rr
	var ch := best
	var cw := ch * 700.0 / 501.0
	var per_r: int = ceili(float(n) / righe)
	for i in n:
		var x := r.position.x + (i % per_r) * (cw + 6)
		var y := r.position.y + (i / per_r) * (ch + 6)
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

func _erario(q: Control, r: Rect2) -> void:
	var c := _sezione(q, r, "Erario di Roma", "Mazzo %d · %s" % [v.mazzo, ERE.get(str(v.get("era", "er")), "")])
	var h := c.size.y
	var mon := UI.quadro(UI.img("talento.png"), Vector2(h * .62, h * .62))
	mon.position = c.position + Vector2(0, 0)
	q.add_child(mon)
	var tc: Color = UI.ROSSO if v.tesoro < 30 else UI.INCHIOSTRO
	UI.metti(q, UI.titolo(str(v.tesoro), int(h * .42), tc), Rect2(c.position.x + h * .66, c.position.y, c.size.x * .3, h * .62))
	# disordini: tracciato 0-9
	var tx := c.position.x + h * .66 + c.size.x * .26
	var tw := c.end.x - tx
	UI.metti(q, UI.testo("DISORDINI", int(clampf(h * .13, 11, 15)), UI.GRIGIO, UI.font_titoli), Rect2(tx, c.position.y, tw, h * .2))
	var bw := tw / 10.0
	for i in 10:
		var att: bool = mini(int(v.disordini), 9) == i
		var col := Color(.98, .95, .86)
		if i >= 6:
			col = Color(.95, .8, .72)
		var b := UI.pannello(q, Rect2(tx + i * bw, c.position.y + h * .22, bw - 2, h * .36), UI.riquadro(UI.ROSSO if att else col, Color(.5, .32, .15), 1, 3, 0))
		var l := UI.testo(str(i) if not (att and int(v.disordini) > 9) else str(v.disordini), int(h * .2), UI.PERG if att else UI.GRIGIO, UI.font_titoli)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.metti(b, l, Rect2(0, 0, bw - 2, h * .36))
	# forze di Roma
	var y := c.position.y + h * .66
	var ih := h * .32
	var x := c.position.x
	for e in [["legione.webp", "%d legioni" % v.leg_roma + (" (%d vet.)" % v.vet_roma if int(v.vet_roma) > 0 else "")], ["flotta.webp", "%d flotte" % v.flo_roma]]:
		var im := UI.quadro(UI.img(e[0]), Vector2(ih, ih))
		im.position = Vector2(x, y)
		q.add_child(im)
		UI.metti(q, UI.testo(e[1], int(ih * .55), UI.INCHIOSTRO, UI.font_grasso), Rect2(x + ih + 4, y, c.size.x * .5 - ih - 8, ih))
		x += c.size.x * .5

func _foro(q: Control, r: Rect2) -> void:
	var voci := []
	for s in v.foro_sen:
		voci.append({"cid": s.carta, "info": "[b]%s[/b] è nel Foro, senza fazione.\nInfluenza %d · Oratoria %d · Lealtà %d · Talenti %d\nSi può convincere con una persuasione." % [s.n, s.inf, s.ora, s.lea, s.tes]})
	for c in v.foro_conc:
		voci.append({"cid": c, "info": "Concessione nel Foro: il Senato può assegnarla a un senatore."})
	var info := ""
	if int(v.siccita) > 0: info = "Siccità %d" % v.siccita
	_fila(q, _sezione(q, r, "Il Foro", info), voci, "Nessun senatore o concessione nel Foro")

func _curia(q: Control, r: Rect2) -> void:
	var voci := []
	for c in v.capi_curia:
		voci.append({"cid": c, "info": "Capo nemico nella Curia: aspetta una sua guerra. A fine Foro muore con 5 o 6."})
	for c in v.curia:
		voci.append({"cid": c, "info": "Nella Curia: torna nel Foro con 5 o 6 alla fine della fase del Foro."})
	_fila(q, _sezione(q, r, "Curia"), voci, "La Curia è vuota")

func _leggi(q: Control, r: Rect2) -> void:
	var chips := []
	if int(v.carenza) > 0: chips.append("Arruolare costa %d" % v.costo)
	if v.noreclute: chips.append("Niente reclutamento")
	if int(v.presagi) > 0: chips.append("Cattivi presagi")
	if not v.agrarie.is_empty(): chips.append("Leggi agrarie " + ", ".join(v.agrarie.map(func(a): return ["I", "II", "III"][int(a) - 1])))
	if v.era_finita: chips.append("FINE DELL'ERA")
	var voci := []
	for c in v.get("leggi_c", []):
		voci.append({"cid": c, "info": ""})
	_fila(q, _sezione(q, r, "Leggi in vigore", " · ".join(chips)), voci, "Nessuna legge speciale in vigore")

class Linee extends Control:
	var L := []
	func _draw() -> void:
		for l in L:
			draw_line(l[0], l[1], Color(.45, .08, .05, .85), 3)
			draw_circle(l[0], 6, Color(.6, .1, .06))
			draw_circle(l[0], 3, Color(1, .85, .4))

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
		var et: String = str(p.gov) if p.gov != "" else "da assegnare"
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
	# guerre: carte appuntate vicino alla loro regione, senza sovrapporsi
	var G := []
	for g in v.guerre:
		var serie: String = str(Motore.C[g.c].get("serie", ""))
		var dove: Vector2 = GUERRE.get(serie, Vector2(.6, .3))
		if serie.begins_with("riv"):
			dove = PROV.get(serie.substr(3), dove)
		var grande: bool = g.stato in ["attiva", "nonpers"]
		var cw := clampf(w * (.17 if grande else .12), 90, 240)
		var ch := cw * 501.0 / 700.0
		G.append({"g": g, "a": pt.call(dove), "c": pt.call(dove) + Vector2(0, -ch * .2), "s": Vector2(cw, ch)})
	for it in 60:
		for i in G.size():
			for j in G.size():
				if i >= j:
					continue
				var A: Dictionary = G[i]
				var B: Dictionary = G[j]
				var d: Vector2 = B.c - A.c
				var ox: float = (A.s.x + B.s.x) / 2 + 6 - absf(d.x)
				var oy: float = (A.s.y + B.s.y) / 2 + 24 - absf(d.y)
				if ox > 0 and oy > 0:
					if ox < oy:
						var sx := signf(d.x) if d.x != 0 else 1.0
						A.c.x -= sx * ox / 2
						B.c.x += sx * ox / 2
					else:
						var sy := signf(d.y) if d.y != 0 else 1.0
						A.c.y -= sy * oy / 2
						B.c.y += sy * oy / 2
		for e in G:
			e.c.x = clampf(e.c.x, r.position.x + e.s.x / 2 + 2, r.end.x - e.s.x / 2 - 2)
			e.c.y = clampf(e.c.y, r.position.y + e.s.y / 2 + 2, r.end.y - e.s.y / 2 - 22)
	var linee := Linee.new()
	linee.mouse_filter = MOUSE_FILTER_IGNORE
	UI.metti(q, linee, Rect2(Vector2.ZERO, q.size))
	for e in G:
		linee.L.append([e.a, e.c])
	if G.is_empty():
		var l := UI.titolo("Roma è in pace", int(clampf(w * .03, 18, 30)), Color(1, .9, .6))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color(.15, .07, .02))
		l.add_theme_constant_override("outline_size", 8)
		UI.metti(q, l, Rect2(r.position.x, r.position.y + h * .86, w, 40))
	var colori := {"attiva": UI.ROSSO2, "nonpers": Color(.85, .35, .1), "imminente": Color(.7, .55, .15), "inattiva": Color(.4, .35, .3)}
	var nomi := {"attiva": "ATTIVA", "nonpers": "NON COMBATTUTA", "imminente": "IMMINENTE", "inattiva": "INATTIVA"}
	for e in G:
		var g: Dictionary = e.g
		var rr := Rect2(e.c - e.s / 2, e.s)
		var c := UI.Carta.new(g.c)
		c.acceso = g.stato in ["attiva", "nonpers"]
		c.scura = g.stato == "inattiva"
		c.tocca.connect(func(): lente.emit(g.c, _descr_guerra(g)))
		UI.metti(q, c, rr)
		var fs := int(clampf(e.s.y / 8.5, 11, 17))
		var bh2 := fs + 8.0
		var forza := "%s · %d" % [nomi[g.stato], g.terra] + (" · mare %d" % g.mare if int(g.mare) > 0 else "")
		var fb := UI.pannello(q, Rect2(rr.position.x, rr.end.y, rr.size.x, bh2), UI.riquadro(Color(colori[g.stato].darkened(.35), .95), Color(.85, .65, .25), 1, 3, 0))
		var fl := UI.testo(forza, fs, Color(1, .92, .65), UI.font_titoli)
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.metti(fb, fl, Rect2(2, 0, rr.size.x - 4, bh2))
		if not g.cmd.is_empty():
			var cb := UI.pannello(q, Rect2(rr.position.x, rr.end.y - bh2, rr.size.x, bh2), UI.riquadro(Color(.1, .12, .2, .88), Color(0, 0, 0, 0), 0, 0, 0))
			var cl := UI.testo("%s · %d leg. %d fl." % [", ".join(g.cmd), g.leg, g.flo], fs - 1, Color(1, .92, .65), UI.font_grasso)
			cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			UI.metti(cb, cl, Rect2(2, 0, rr.size.x - 4, bh2))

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
func _tribuna(r: Rect2) -> void:
	var nf: int = v.f.size()
	var f := _scelta_f()
	var th := 54.0
	var tgw := 230.0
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
	for m in [["carte", "Carte"], ["tabella", "Tabella"]]:
		var mm: String = m[0]
		var bt := UI.bottone_chiaro(m[1], func():
			modo_sen = mm
			ridisegna(), 17, modo_sen == mm)
		bt.focus_mode = FOCUS_NONE
		UI.metti(self, bt, Rect2(bx, r.position.y + 2, tgw / 2 - 4, th - 6))
		bx += tgw / 2
	var g: Dictionary = v.f[f]
	var col := UI.colore(int(g.col))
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

func _carte_senatori(q: Control, r: Rect2, f: int) -> void:
	var L := _senatori(f)
	if L.is_empty():
		UI.metti(q, UI.testo("Nessun senatore", 18, UI.GRIGIO, UI.font_corsivo), Rect2(r.position, Vector2(r.size.x, 30)))
		return
	var n := L.size()
	var cap := 20.0
	var best := 0.0
	var righe := 1
	for rr in [1, 2, 3]:
		var per: int = ceili(float(n) / rr)
		var c_h: float = (r.size.y - rr * cap - (rr - 1) * 6) / rr
		var c_w: float = (r.size.x - (per - 1) * 10) / per
		var hh: float = minf(c_h, c_w * 501.0 / 700.0)
		if hh > best:
			best = hh
			righe = rr
	var ch := best
	var cw := ch * 700.0 / 501.0
	var per_r: int = ceili(float(n) / righe)
	var x0 := r.position.x + maxf(0, (r.size.x - per_r * (cw + 10) + 10) / 2)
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
	for s in v.sen:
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
