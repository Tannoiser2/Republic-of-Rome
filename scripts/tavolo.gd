class_name Tavolo
extends Control
## Il tavolo: fazioni ai lati, il Foro con le guerre al centro, la decisione da prendere sotto.
## Tutto si ridisegna da "v" (la vista pubblica) e da "mia" (mano e decisione di chi guarda).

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
var _nd := -1
var _pag := 0
var _batt_vista := -1
var _batt_fino := 0.0
var _dadi_anim := 0.0

const NOMI_FASI := ["Mortalità", "Rendite", "Foro", "Popolazione", "Senato", "Combattimento", "Rivoluzione"]
const CHIAVI_FASI := ["mortalita", "rendite", "foro", "popolazione", "senato", "combattimento", "rivoluzione"]
const UFF := {"dittatore": "Dittatore", "console_roma": "Console di Roma", "console_campo": "Console sul campo", "censore": "Censore", "magister": "Magister equitum"}
const UFF_BREVE := {"dittatore": "Dittatore", "console_roma": "Cons. Roma", "console_campo": "Cons. campo", "censore": "Censore", "magister": "Magister"}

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
	var bh := 66.0
	_barra(Rect2(0, 0, W, bh))
	var lw := clampf(W * .235, 330, 520)
	var nf: int = v.f.size()
	var sx := ceili(nf / 2.0)
	_colonna(Rect2(8, bh + 8, lw - 12, H - bh - 62), range(0, sx))
	_colonna(Rect2(W - lw + 4, bh + 8, lw - 12, H - bh - 62), range(sx, nf))
	var cx := lw + 4
	var cw := W - lw * 2 - 8
	var p: Variant = mia.get("pend")
	var dec_h := 0.0
	if p is Dictionary and not tv:
		# il pannello delle decisioni prende solo lo spazio che serve: il resto va alle guerre e al Foro
		var aw_est: float = cw - (clampf(cw * .30, 260, 420) + 16 if guida != "" else 0.0)
		var serve := 150.0
		match str(p.get("k", "")):
			"scelta", "multi":
				var o: Array = p.get("o", [])
				var carte: bool = o.any(func(x): return x is Dictionary and not str(x.get("c", "")).is_empty())
				var cols: int = clampi(int(aw_est / 300.0), 1, 4)
				serve += ceilf(o.size() / float(cols)) * (70.0 if carte else 56.0)
			"tesoro":
				serve = 560.0
			_:
				serve += 130.0
		dec_h = clampf(serve + 40.0, 300.0, (H - bh) * .5)
	_foro(Rect2(cx, bh + 8, cw, H - bh - 62 - dec_h - (8 if dec_h > 0 else 0)))
	if dec_h > 0:
		_decisione(Rect2(cx, H - 54 - dec_h, cw, dec_h), p)
	_diario(Rect2(0, H - 50, W, 50))
	if Time.get_ticks_msec() < _batt_fino:
		_battaglia()
	if v.fine:
		_finale()

# ---------------------------------------------------------------- barra in alto
func _barra(r: Rect2) -> void:
	var b := UI.pannello(self, r, UI.riquadro(UI.NOTTE, UI.ORO, 0, 0, 0))
	var lg := UI.quadro(UI.img("logo.webp"), Vector2(170, 54))
	lg.position = Vector2(10, 6)
	add_child(lg)
	UI.metti(self, UI.titolo("Anno %d" % v.turno, 26, UI.ORO2), Rect2(190, 0, 130, r.size.y))
	var x := 318.0
	var fw := minf(132.0, (r.size.x - 318 - 760) / 7.0)
	for i in 7:
		var att: bool = v.fase == CHIAVI_FASI[i]
		var q := UI.pannello(self, Rect2(x, 14, fw - 4, 38), UI.riquadro(UI.ROSSO if att else Color(1, 1, 1, .07), UI.ORO if att else Color(0, 0, 0, 0), 2, 6, 2))
		var l := UI.testo(NOMI_FASI[i], int(clampf(fw * .15, 13, 19)), UI.PERG if att else Color(UI.PERG, .55), UI.font_titoli)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.metti(q, l, Rect2(2, 0, fw - 8, 38))
		x += fw
	x += 10
	var ic := UI.quadro(UI.img("talento.png"), Vector2(38, 38))
	ic.position = Vector2(x, 14)
	add_child(ic)
	var tc: Color = UI.ORO2 if v.tesoro >= 60 else Color(1, .45, .35)
	UI.metti(self, UI.titolo(str(v.tesoro), 28, tc), Rect2(x + 42, 0, 80, r.size.y))
	x += 118
	var dc: Color = UI.PERG if v.disordini < 5 else Color(1, .45, .35)
	UI.metti(self, UI.testo("Disordini", 17, Color(UI.PERG, .7), UI.font_titoli), Rect2(x, 4, 110, 26))
	UI.metti(self, UI.titolo(str(v.disordini), 26, dc), Rect2(x, 26, 110, 36))
	x += 104
	var lg2 := UI.quadro(UI.img("legione.webp"), Vector2(34, 34))
	lg2.position = Vector2(x, 16)
	add_child(lg2)
	UI.metti(self, UI.titolo("%d" % v.leg_roma, 24, UI.PERG), Rect2(x + 38, 0, 50, r.size.y))
	var fl := UI.quadro(UI.img("flotta.webp"), Vector2(34, 34))
	fl.position = Vector2(x + 82, 16)
	add_child(fl)
	UI.metti(self, UI.titolo("%d" % v.flo_roma, 24, UI.PERG), Rect2(x + 120, 0, 50, r.size.y))
	var bx := r.size.x - 3 * 128 - 8
	for q in [["Regole", "regole"], ["Diario", "diario"], ["Menu", "menu"]]:
		var bt := UI.bottone(q[0], func(): vai.emit(q[1]), 20)
		bt.focus_mode = FOCUS_NONE
		UI.metti(self, bt, Rect2(bx, 10, 120, 46))
		bx += 128

# ---------------------------------------------------------------- fazioni
func _colonna(r: Rect2, quali: Array) -> void:
	if quali.is_empty():
		return
	var righe := 0
	for f in quali:
		righe += 2 + _senatori(f).size()
	var rh := clampf((r.size.y - quali.size() * 14) / maxf(righe, 1), 20, 48)
	var y := r.position.y
	for f in quali:
		var n: int = _senatori(f).size()
		var h := rh * (2 + n) + 6
		_fazione(Rect2(r.position.x, y, r.size.x, h), f, rh)
		y += h + 8
func _senatori(f: int) -> Array:
	var L = v.sen.filter(func(s): return int(s.f) == f)
	L.sort_custom(func(a, b): return int(a.inf) > int(b.inf))
	return L
func _fazione(r: Rect2, f: int, rh: float) -> void:
	var g: Dictionary = v.f[f]
	var col := UI.colore(int(g.col))
	var mio := f == io
	var q := UI.pannello(self, r, UI.foglio(8, 4, UI.PERG if not mio else Color(1, .97, .88), col, 4 if mio else 3))
	var w := r.size.x
	var ph := int(clampf(rh * .62, 14, 24))
	UI.pannello(q, Rect2(0, 0, w, rh * 1.05), UI.riquadro(col, Color(0, 0, 0, 0), 0, 6, 0))
	var tc: Color = UI.INCHIOSTRO if int(g.col) == 5 or int(g.col) == 3 else UI.PERG
	UI.metti(q, UI.testo(g.nome, ph + 2, tc, UI.font_titoli), Rect2(8, 0, w * .46, rh * 1.05))
	var info := "%s%d voti · %d INF · %d carte" % ["IA · " if g.ia else "", g.voti, g.inf, g.carte]
	var li := UI.testo(info, ph - 3, tc)
	li.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.metti(q, li, Rect2(w * .46, 0, w * .54 - 22, rh * 1.05))
	if g.pensa:
		var pz := UI.pannello(q, Rect2(w - 16, rh * .3, 10, 10), UI.riquadro(UI.ORO2, UI.INCHIOSTRO, 1, 5, 0))
	# intestazioni
	var y := rh * 1.1
	var cols := ["MIL", "ORA", "LEA", "INF", "POP", "CAV", "TAL"]
	var sx := w * .44
	var cwid := (w - sx - 6) / 7.0
	UI.metti(q, UI.testo(("Cassa %d talenti" % int(mia.get("cassa", 0))) if mio else "Senatori", ph - 3, UI.GRIGIO, UI.font_titoli), Rect2(8, y, sx - 10, rh * .9))
	for i in 7:
		var l := UI.testo(cols[i], maxi(ph - 7, 11), UI.GRIGIO, UI.font_titoli)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.metti(q, l, Rect2(sx + i * cwid, y, cwid, rh * .9))
	y += rh * .9
	for s in _senatori(f):
		var riga := Button.new()
		riga.flat = true
		riga.focus_mode = FOCUS_NONE
		riga.add_theme_stylebox_override("hover", UI.riquadro(Color(UI.ORO, .25)))
		riga.add_theme_stylebox_override("pressed", UI.riquadro(Color(UI.ORO, .35)))
		riga.add_theme_stylebox_override("normal", UI.riquadro(Color(0, 0, 0, 0)))
		var ss: Dictionary = s
		riga.pressed.connect(func(): lente.emit(ss.carta, _descr(ss)))
		UI.metti(q, riga, Rect2(4, y, w - 8, rh))
		var lontano: bool = s.dove != "roma"
		var nc: Color = UI.INCHIOSTRO if not lontano else UI.GRIGIO
		var capo: bool = g.capo == s.k
		var nm: String = s.n
		var et := ""
		if s.uff != "":
			et = UFF_BREVE[s.uff]
		elif s.luogo != "":
			et = s.luogo
		var nl := UI.testo(nm, ph, nc, UI.font_grasso if capo else UI.font_testo)
		UI.metti(riga, nl, Rect2(18 if capo else 4, 0, sx * (.66 if et != "" else .98) - (18 if capo else 4), rh))
		if capo:
			UI.pannello(riga, Rect2(2, rh * .3, 11, rh * .4), UI.riquadro(UI.ORO, UI.INCHIOSTRO, 1, 2, 0))
		if et != "":
			var ec: Color = UI.ROSSO if s.uff != "" else UI.BLU
			UI.metti(riga, UI.testo(et, ph - 6, ec, UI.font_corsivo), Rect2(sx * .66, 0, sx * .34 - 4, rh))
		var vals := [s.mil, s.ora, s.lea, s.inf, s.pop, s.cav, s.tes]
		for i in 7:
			var t := str(vals[i])
			var l := UI.testo(t, ph, UI.INCHIOSTRO if i != 3 else UI.ROSSO, UI.font_grasso if i == 3 else UI.font_testo)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			UI.metti(riga, l, Rect2(sx - 4 + i * cwid, 0, cwid, rh))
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

# ---------------------------------------------------------------- il Foro
func _foro(r: Rect2) -> void:
	if r.size.y < 120:
		return
	var q := UI.pannello(self, r, UI.foglio(10, 0, Color(.12, .08, .05), UI.ORO, 3))
	var mp := UI.quadro(UI.img("mappa.webp"), r.size - Vector2(8, 8), true)
	mp.position = Vector2(4, 4)
	mp.modulate = Color(1, 1, 1, .55)
	q.add_child(mp)
	var w := r.size.x
	var h := r.size.y
	# righe: guerre (attive, non combattute, imminenti, inattive), poi il Foro
	var gruppi := [["attiva", "Guerre attive", UI.ROSSO2], ["nonpers", "Guerre non combattute", Color(.8, .3, .1)], ["imminente", "Guerre imminenti", UI.ORO], ["inattiva", "Guerre inattive", UI.GRIGIO]]
	var G := []
	for gr in gruppi:
		for g in v.guerre:
			if g.stato == gr[0]:
				G.append([g, gr])
	var altri := []
	for k in v.foro_sen:
		altri.append(["sen", k])
	for c in v.foro_conc:
		altri.append(["conc", c])
	for p in v.prov:
		if p.gov == "":
			altri.append(["prov", p])
	for l in v.capi_curia:
		altri.append(["capo", l])
	var nG: int = maxi(G.size(), 1)
	# il Foro prende solo una striscia; le guerre tutto il resto
	var hf: float = clampf(h * .30, 130, 230) if not altri.is_empty() else 70.0
	var hz: float = h - hf - 12
	var ch := 0.0
	var righe := 1
	for rr in [1, 2, 3]:
		var per_riga: int = ceili(float(nG) / rr)
		var c_h: float = (hz - 8) / rr - 8
		var c_w: float = ((w - 20) / maxf(per_riga, 1) - 10) * 501.0 / 700.0
		var c: float = minf(c_h, c_w)
		if c > ch:
			ch = c
			righe = rr
	ch = minf(ch, 320)
	var cw := ch * 700.0 / 501.0
	# le carte si centrano nella loro fascia
	var per_r: int = ceili(float(nG) / righe)
	var x0: float = maxf(10.0, (w - per_r * (cw + 10)) / 2.0)
	var zona_g := righe * (ch + 8) + 8
	var x := x0
	var y := 8.0
	if G.is_empty():
		var l := UI.titolo("Nessuna guerra in corso: Roma è in pace", 26, UI.ORO2)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.metti(q, l, Rect2(0, 10, w, 40))
		zona_g = 54
	for e in G:
		var g: Dictionary = e[0]
		if x + cw > w - 6:
			x = x0
			y += ch + 8
		var c := UI.Carta.new(g.c)
		c.acceso = g.stato in ["attiva", "nonpers"]
		c.tocca.connect(func(): lente.emit(g.c, _descr_guerra(g)))
		UI.metti(q, c, Rect2(x, y, cw, ch))
		# stato e forza in una sola fascia in fondo alla carta, per non coprirne la testa
		var fs: int = int(clampf(ch / 9.0, 13, 17))
		var bh2: float = fs + 10.0
		var stato_t: String = {"attiva": "Attiva", "nonpers": "Non combattuta", "imminente": "Imminente", "inattiva": "Inattiva"}[g.stato]
		var forza := "%s · Terra %d" % [stato_t, g.terra] + (" · Mare %d" % g.mare if int(g.mare) > 0 else "") + (" · Flotte %d" % g.app if int(g.app) > 0 else "")
		var fb := UI.pannello(q, Rect2(x, y + ch - bh2, cw, bh2), UI.riquadro(Color(e[1][2].darkened(.55), .9), Color(0, 0, 0, 0), 0, 0, 0))
		var fl := UI.testo(forza, fs, UI.ORO2, UI.font_titoli)
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fl.clip_text = true
		UI.metti(fb, fl, Rect2(2, 0, cw - 4, bh2))
		if not g.cmd.is_empty():
			var cb := UI.pannello(q, Rect2(x, y + ch - 2 * bh2, cw, bh2), UI.riquadro(Color(UI.ROSSO, .85), Color(0, 0, 0, 0), 0, 0, 0))
			var cl := UI.testo(" %s · %d leg. %d fl." % [", ".join(g.cmd), g.leg, g.flo], fs - 1, UI.PERG)
			cl.clip_text = true
			UI.metti(cb, cl, Rect2(0, 0, cw, bh2))
		x += cw + 10
	# Foro: senatori, concessioni, province, capi in Curia
	var y2 := zona_g + 14
	if h - y2 < 60:
		return
	UI.pannello(q, Rect2(6, y2 - 4, w - 12, h - y2), UI.riquadro(Color(UI.PERG, .88), UI.ORO, 2, 8, 0))
	UI.metti(q, UI.titolo("Il Foro", 22, UI.ROSSO), Rect2(16, y2, 200, 30))
	var info := "Mazzo: %d carte" % v.mazzo
	if v.siccita > 0: info += " · Siccità %d" % v.siccita
	if v.carenza > 0: info += " · Arruolare costa %d" % v.costo
	if v.noreclute: info += " · Niente reclutamento"
	if int(v.presagi) > 0: info += " · Cattivi presagi"
	if not v.agrarie.is_empty(): info += " · Leggi agrarie: " + ", ".join(v.agrarie.map(func(a): return ["I", "II", "III"][int(a) - 1]))
	if v.era_finita: info += " · FINE DELL'ERA"
	var il := UI.testo(info, 17, UI.GRIGIO)
	il.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.metti(q, il, Rect2(200, y2, w - 220, 30))
	var hh := h - y2 - 40
	if altri.is_empty() or hh < 40:
		UI.metti(q, UI.testo("Nessun senatore, concessione o provincia in attesa", 18, UI.GRIGIO, UI.font_corsivo), Rect2(16, y2 + 34, w - 32, 30))
		return
	var cw2 := minf(hh * 700.0 / 501.0, (w - 24) / maxf(altri.size(), 1) - 8)
	cw2 = maxf(cw2, 70)
	hh = minf(hh, cw2 * 501.0 / 700.0)
	var x2 := 14.0
	for a in altri:
		if x2 + cw2 > w - 8:
			break
		var cid := ""
		var info2 := ""
		match a[0]:
			"sen":
				cid = a[1].carta
				info2 = "[b]%s[/b] è nel Foro, senza fazione.\nInfluenza %d · Oratoria %d · Lealtà %d · Talenti %d\nSi può convincere con una persuasione." % [a[1].n, a[1].inf, a[1].ora, a[1].lea, a[1].tes]
			"conc":
				cid = a[1]
				info2 = "Concessione nel Foro: il Senato può assegnarla a un senatore."
			"prov":
				cid = a[1].c
				info2 = "Provincia senza governatore: il Senato deve eleggerlo."
			"capo":
				cid = a[1]
				info2 = "Capo nemico nella Curia: aspetta una sua guerra. Ogni fine Foro muore con 5 o 6."
		var c := UI.Carta.new(cid)
		var ii := info2
		var cc := cid
		c.tocca.connect(func(): lente.emit(cc, ii))
		UI.metti(q, c, Rect2(x2, y2 + 34, cw2, hh))
		x2 += cw2 + 8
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

# ---------------------------------------------------------------- la decisione
func _decisione(r: Rect2, p: Dictionary) -> void:
	var q := UI.pannello(self, r, UI.foglio(10, 0, UI.PERG, UI.ROSSO, 4))
	var w := r.size.x
	var h := r.size.y
	var gw := 0.0
	if guida != "":
		gw = clampf(w * .30, 260, 420)
		var gp := UI.pannello(q, Rect2(w - gw - 8, 8, gw, h - 16), UI.riquadro(Color(.98, .93, .78), UI.ORO, 2, 8, 0))
		UI.metti(gp, UI.titolo("Guida", 22, UI.ORO.darkened(.3)), Rect2(12, 6, gw - 24, 30))
		var gt := UI.ricco(guida, gw - 24, int(clampf(gw / 19.0, 16, 21)))
		UI.metti(gp, gt, Rect2(12, 40, gw - 24, h - 60))
	var aw := w - gw - (16 if gw > 0 else 0)
	UI.metti(q, UI.titolo(str(p.get("t", "")), 28, UI.ROSSO), Rect2(18, 8, aw - 36, 40))
	var sp: String = str(p.get("s", ""))
	var spx := 20
	while spx > 15 and UI.alto(sp, aw - 36, spx) > 80:
		spx -= 1
	var sh := minf(UI.alto(sp, aw - 36, spx) + 6, 86)
	var sl := UI.paragrafo(sp, aw - 36, spx, UI.INCHIOSTRO)
	UI.metti(q, sl, Rect2(18, 48, aw - 36, sh))
	var area := Rect2(14, 54 + sh, aw - 28, h - 54 - sh - 74)
	var piede := Rect2(14, h - 68, aw - 28, 58)
	match p.k:
		"scelta": _scelte(q, area, piede, p, false)
		"multi": _scelte(q, area, piede, p, true)
		"numero": _numero(q, area, piede, p)
		"tesoro": _tesoro(q, area, piede, p)
func _scelte(q: Control, area: Rect2, piede: Rect2, p: Dictionary, multi: bool) -> void:
	var o: Array = p.o
	var con_carte := o.any(func(x): return x.has("c") and not str(x.get("c", "")).is_empty())
	var n := o.size()
	var cols := 1
	var rh := 0.0
	var per := n
	# quante colonne e righe ci stanno senza scorrere
	for c in range(1, 6):
		cols = c
		var righe := ceili(float(n) / c)
		rh = area.size.y / righe
		if rh >= (64.0 if con_carte else 50.0) or area.size.x / (c + 1) < 330:
			break
	rh = clampf(rh, 46, 96)
	per = int(area.size.y / rh) * cols
	var pagine := ceili(float(n) / maxi(per, 1))
	_pag = clampi(_pag, 0, maxi(pagine - 1, 0))
	var cw := area.size.x / cols
	var da := _pag * per
	for i in range(da, mini(n, da + per)):
		var k := i - da
		var x := area.position.x + (k % cols) * cw
		var y := area.position.y + (k / cols) * rh
		var op: Dictionary = o[i]
		var acceso := sel.has(i)
		var b := UI.bottone_chiaro("", func(): _tocca(i, multi), 20, acceso)
		if i == consiglio:
			b.add_theme_stylebox_override("normal", UI.foglio(8, 6, Color(1, .95, .75), UI.ORO2, 4))
		UI.metti(q, b, Rect2(x + 3, y + 3, cw - 6, rh - 6))
		var tx := 12.0
		if con_carte and str(op.get("c", "")) != "":
			var im := UI.quadro(UI.carta(op.c), Vector2((rh - 14) * 1.4, rh - 14))
			im.position = Vector2(6, 4)
			b.add_child(im)
			tx = (rh - 14) * 1.4 + 14
		var tc: Color = UI.PERG if acceso else UI.INCHIOSTRO
		var tt := UI.testo(str(op.t), int(clampf(rh * .30, 17, 24)), tc, UI.font_grasso)
		var d := str(op.get("d", ""))
		UI.metti(b, tt, Rect2(tx, 2 if d != "" else 0, cw - tx - 18, (rh - 6) * (.55 if d != "" else 1.0)))
		if d != "":
			UI.metti(b, UI.testo(d, int(clampf(rh * .22, 14, 19)), tc if acceso else UI.GRIGIO), Rect2(tx, (rh - 6) * .52, cw - tx - 18, (rh - 6) * .44))
	var bx := piede.position.x
	if pagine > 1:
		UI.metti(q, UI.bottone_chiaro("Altre", func():
			_pag = (_pag + 1) % pagine
			ridisegna(), 20), Rect2(bx, piede.position.y, 150, piede.size.y))
		UI.metti(q, UI.testo("%d di %d" % [_pag + 1, pagine], 18, UI.GRIGIO), Rect2(bx + 160, piede.position.y, 90, piede.size.y))
		bx += 260
	UI.metti(q, UI.bottone_chiaro("Consiglio", func(): vai.emit("consiglio"), 20), Rect2(bx, piede.position.y, 170, piede.size.y))
	if multi:
		var mn: int = int(p.get("min", 0))
		var mx: int = int(p.get("max", 99))
		var ok := UI.bottone("Conferma (%d)" % sel.size(), func(): _invia(sel.duplicate()), 22)
		ok.disabled = sel.size() < mn or sel.size() > mx
		UI.metti(q, ok, Rect2(piede.end.x - 260, piede.position.y, 260, piede.size.y))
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
	for i in 4:
		var d: int = passi[i][0]
		var x := cx - 380 + i * 190 + (240 if i >= 2 else 0) - (0 if i < 2 else 240)
		x = [cx - 330, cx - 210, cx + 110, cx + 230][i]
		UI.metti(q, UI.bottone_chiaro(passi[i][1], func():
			numero = clampi(numero + d, mn, mx)
			ridisegna(), 24), Rect2(x, cy - 40, 100, 70))
	UI.metti(q, UI.testo("da %d a %d" % [mn, mx], 18, UI.GRIGIO), Rect2(cx - 90, cy + 40, 180, 30)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.metti(q, UI.bottone_chiaro("Consiglio", func(): vai.emit("consiglio"), 20), Rect2(piede.position.x, piede.position.y, 170, piede.size.y))
	UI.metti(q, UI.bottone("Conferma %d" % numero, func(): _invia(numero), 24), Rect2(piede.end.x - 280, piede.position.y, 280, piede.size.y))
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
func _diario(r: Rect2) -> void:
	var q := UI.pannello(self, r, UI.riquadro(UI.NOTTE, UI.ORO, 0, 0, 0))
	var L: Array = v.log
	var t := ""
	if not L.is_empty():
		t = str(L[-1][1])
	var chi := ""
	for g in v.f:
		if g.pensa:
			chi = "%s: %s" % [g.nome, g.cosa]
	if v.proposta != null:
		chi = "In votazione: " + str(v.proposta.t)
	UI.metti(q, UI.testo(t, 21, UI.PERG), Rect2(16, 0, r.size.x * .6, r.size.y))
	var lc := UI.testo(chi, 19, UI.ORO2, UI.font_corsivo)
	lc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.metti(q, lc, Rect2(r.size.x * .6, 0, r.size.x * .4 - 16, r.size.y))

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
	UI.metti(q, UI.bottone("Nuova partita", func(): vai.emit("nuova"), 24), Rect2(w / 2 - 160, H * .56 - 76, 320, 60))
