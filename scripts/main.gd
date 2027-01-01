extends Control
## Avvio, menu, preparazione, stanza con QR code, partita, finestre, tutorial e salvataggi.

const NOMI_IA := ["Cornelii", "Claudii", "Fabii", "Valerii", "Aemilii", "Iulii", "Servilii", "Caecilii"]
const NEUTRALI := ["Imperiali", "Plutocrati", "Conservatori", "Populisti"]

var rete: Rete
var tav: Tavolo
var strato: Control
var suoni := {}
var m: Motore
var modo := ""                  # ia, solo, tv, online, tutorial
var v := {}
var mia := {}
var scelte := {"fazioni": 4, "nome": "Gens Mea", "audio": true, "ritmo": 1.0, "neutrali": false, "scene3d": true}
var posti := []
var url_stanza := ""
var errore := ""
var schermata := "avvio"
var finestra := ""
var salvata := ""
var codice_partita := ""
var guida_on := false
var _pub := 0.0
var _salva := 0.0
var _punto := ""
var _pag := 0
var _visto := -1

func _ready() -> void:
	randomize()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = UI.tema()
	Motore.carica()
	var s := TextureRect.new()
	s.texture = UI.img("pergamena.webp")
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	s.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(s)
	tav = Tavolo.new()
	add_child(tav)
	tav.visible = false
	tav.risposta.connect(_risposta)
	tav.vai.connect(_vai)
	tav.lente.connect(_lente)
	strato = Control.new()
	strato.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	strato.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(strato)
	rete = Rete.new()
	add_child(rete)
	rete.evento.connect(_evento)
	for n in ["carta", "tocca", "punti", "fine", "turno"]:
		var a := AudioStreamPlayer.new()
		a.stream = load("res://assets/suoni/%s.wav" % n)
		a.volume_db = -12
		add_child(a)
		suoni[n] = a
	var t := rete.carica("roma_scelte")
	var j: Variant = JSON.parse_string(t) if t != "" else null
	if j is Dictionary:
		scelte.merge(j, true)
	salvata = rete.carica("roma_partita")
	resized.connect(_ridisegna)
	_avvio()

func suona(n: String) -> void:
	if scelte.audio and suoni.has(n):
		suoni[n].play()
func _dim() -> Vector2:
	return get_viewport_rect().size
func _ridisegna() -> void:
	match schermata:
		"avvio": _avvio()
		"menu": _menu()
		"prepara": _prepara(modo)
		"stanza": _stanza()
	if schermata == "gioco" and finestra != "":
		_apri(finestra)
func _pagina() -> Control:
	UI.svuota(strato)
	finestra = ""
	tav.visible = false
	var c := Control.new()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	strato.add_child(c)
	return c

# ---------------------------------------------------------------- avvio e menu
func _avvio() -> void:
	schermata = "avvio"
	var c := _pagina()
	var W := _dim().x
	var H := _dim().y
	var f := UI.quadro(UI.img("senato.webp"), Vector2(W, H), true)
	c.add_child(f)
	var ombra := ColorRect.new()
	ombra.color = Color(0, 0, 0, .35)
	UI.metti(c, ombra, Rect2(0, H * .55, W, H * .45))
	var lw := minf(W * .62, 1000.0)
	UI.metti(c, UI.quadro(UI.img("logo.webp"), Vector2(lw, lw * .41)), Rect2((W - lw) / 2, H * .56, lw, lw * .41))
	var t := UI.titolo("Tocca per entrare in Senato", 30, UI.ORO2)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.metti(c, t, Rect2(0, H - 70, W, 50))
	var b := Button.new()
	b.flat = true
	b.focus_mode = FOCUS_ALL
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func():
		suona("turno")
		_menu())
	UI.metti(c, b, Rect2(0, 0, W, H))
	b.grab_focus()
	var q := rete.parametri()
	if q.has("s"):
		rete.vai_telefono(str(q.s))

func _menu() -> void:
	schermata = "menu"
	m = null
	var c := _pagina()
	var W := _dim().x
	var H := _dim().y
	var sw := W * .52
	var ill := UI.quadro(UI.img("senato.webp"), Vector2(sw, H * .62), true)
	ill.position = Vector2(W * .03, H * .06)
	c.add_child(ill)
	UI.pannello(c, Rect2(W * .03 - 4, H * .06 - 4, sw + 8, H * .62 + 8), UI.riquadro(Color(0, 0, 0, 0), UI.ORO, 4, 4, 0))
	var lw := sw * .86
	UI.metti(c, UI.quadro(UI.img("logo.webp"), Vector2(lw, lw * .41)), Rect2(W * .03 + (sw - lw) / 2, H * .70, lw, lw * .41))
	var au := UI.testo("Un gioco di Richard Berthold, Don Greenwood e Robert Haines · 2ª edizione Valley Games", 18, UI.GRIGIO, UI.font_corsivo)
	au.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.metti(c, au, Rect2(W * .03, H - 40, sw, 30))
	var x := W * .59
	var w := W - x - W * .04
	var B := []
	if salvata != "":
		B.append(["Riprendi la partita", "Si riparte dall'inizio della fase in cui eri", func(): _riprendi(salvata)])
	B.append(["Tutorial guidato", "Una partita vera con la guida a ogni decisione", _avvia_tutorial])
	B.append(["Gioca contro la IA", "Tu e da 2 a 5 fazioni artificiali", func(): _prepara("ia")])
	B.append(["Solitario e due giocatori", "Contro le fazioni neutrali: Imperiali, Plutocrati, Conservatori, Populisti", func(): _prepara("solo")])
	B.append(["Tavolo sulla TV", "Lo schermo è il Senato, ognuno decide dal telefono col QR code", func(): _prepara("tv")])
	B.append(["Partita online", "Apri una stanza: gli amici entrano dal telefono o dal computer", func(): _prepara("online")])
	B.append(["Entra in una stanza", "Con il codice di 4 lettere", _chiedi_stanza])
	B.append(["Riprendi con il codice", "Da un altro dispositivo, con 6 lettere", _chiedi_codice])
	B.append(["Regolamento", "Le regole complete, illustrate", func(): _apri("regole")])
	var h := minf(104.0, (H * .92) / B.size())
	var y := (H - h * B.size()) / 2
	var primo: Button = null
	for b in B:
		var n := UI.bottone_chiaro("", b[2], 24)
		UI.metti(c, n, Rect2(x, y, w, h - 10))
		UI.metti(n, UI.titolo(b[0], int(h * .27), UI.ROSSO), Rect2(20, (h - 10) * .06, w - 40, (h - 10) * .5))
		UI.metti(n, UI.testo(b[1], int(h * .2), UI.GRIGIO), Rect2(20, (h - 10) * .55, w - 40, (h - 10) * .38))
		if primo == null:
			primo = n
		y += h
	if errore != "":
		UI.metti(c, UI.testo(errore, 22, UI.ROSSO), Rect2(x, y, w, 34))
		errore = ""
	primo.grab_focus()

func _prepara(q: String) -> void:
	modo = q
	schermata = "prepara"
	var c := _pagina()
	var W := _dim().x
	var H := _dim().y
	var mx := W * .06
	var w := W - mx * 2
	var mx0 := mx
	var w0 := w
	var titoli := {"ia": "Gioca contro la IA", "solo": "Solitario e due giocatori", "tv": "Tavolo sulla TV", "online": "Partita online"}
	UI.pannello(c, Rect2(mx - 20, 30, w + 40, H - 60), UI.foglio(12, 0, Color(UI.PERG, .95), UI.ORO, 4))
	UI.metti(c, UI.titolo(titoli[q], 48), Rect2(mx, 50, w, 66))
	var y := 140.0
	if q == "solo":
		UI.metti(c, UI.paragrafo("Le regole del capitolo IV: cinque fazioni, quattro neutrali (o tre se siete in due). Gli Imperiali sono la fazione più forte in guerra, i Plutocrati la più influente, i Conservatori ricevono due senatori in più, i Populisti uno. Le neutrali sono guidate dalla IA secondo le loro inclinazioni. Il secondo giocatore entra dal telefono con il QR code.", w, 24), Rect2(mx, y, w, 110))
		y += 130
		for n in [1, 2]:
			var nn: int = n
			UI.metti(c, UI.bottone_chiaro("%d giocator%s" % [n, "e" if n == 1 else "i"], func():
				scelte.umani = nn
				_prepara(modo), 24, int(scelte.get("umani", 1)) == n), Rect2(mx + (n - 1) * 260, y, 240, 70))
		y += 100
	elif q == "ia":
		var wp := minf(w, 1180.0) if w > 1560 else w
		y = _posti(c, mx, y, wp)
		var ph := H - 150 - y
		if ph > 160:
			var cornice := UI.pannello(c, Rect2(mx, y, wp, ph), UI.foglio(8, 0, UI.NOTTE, UI.ORO, 3))
			var ill := UI.quadro(UI.img("senato.webp"), Vector2(wp - 8, ph - 8), true)
			ill.position = Vector2(4, 4)
			cornice.add_child(ill)
		if w > 1560:
			# il resto in una colonna a destra
			mx = mx + wp + 40
			w = W * .94 - mx
			y = 140.0
	else:
		UI.metti(c, UI.testo("Quante fazioni? (da 3 a 6, i posti liberi li prende la IA)", 26, UI.INCHIOSTRO), Rect2(mx, y, w, 40))
		y += 50
		for n in range(3, 7):
			var nn: int = n
			UI.metti(c, UI.bottone_chiaro(str(n), func():
				scelte.fazioni = nn
				_prepara(modo), 30, int(scelte.fazioni) == n), Rect2(mx + (n - 3) * 120, y, 100, 76))
		y += 110
	if q in ["solo", "online"]:
		UI.metti(c, UI.testo("Il nome della tua fazione", 26), Rect2(mx, y, w, 40))
		var e := _campo("Il nome della tua fazione", scelte.nome, 18, 30)
		e.text_changed.connect(func(t): scelte.nome = t)
		UI.metti(c, e, Rect2(mx, y + 46, 520, 70))
		y += 140
	UI.metti(c, UI.testo("Scenario", 26), Rect2(mx, y, w, 40))
	var SC := [["antica", "Repubblica Antica · 264 a.C."], ["mezzo", "Repubblica di Mezzo · 146 a.C."], ["tarda", "Repubblica Tarda · 88 a.C."],
		["estesa", "Partita lunga: dall'Antica alla Tarda"], ["estesa_mezzo", "Partita lunga: dalla Mezzo alla Tarda"], ["alternativa", "Storia alternativa"]]
	var ncol := 3 if w > 1000 else 1
	var bw: float = minf(460.0, (w - 20 * (ncol - 1)) / ncol)
	var bh2 := 66.0 if ncol == 3 else 50.0
	for i in SC.size():
		var sc: String = SC[i][0]
		UI.metti(c, UI.bottone_chiaro(SC[i][1], func():
			scelte.scenario = sc
			_prepara(modo), 21 if ncol == 3 else 19, str(scelte.get("scenario", "antica")) == sc), Rect2(mx + (i % ncol) * (bw + 20), y + 46 + (i / ncol) * (bh2 + 10), bw, bh2))
	y += 46 + ceilf(SC.size() / float(ncol)) * (bh2 + 10) + 16
	if q != "solo":
		UI.metti(c, UI.testo("Regole avanzate" + (" (Pontefice Massimo, avvocati, leggi votate, guerre provinciali e guarnigioni)" if w > 1000 else ""), 24), Rect2(mx, y, w, 36))
		for i in 2:
			var av: bool = i == 1
			UI.metti(c, UI.bottone_chiaro("Sì" if av else "No", func():
				scelte.avanzate = av
				_prepara(modo), 22, bool(scelte.get("avanzate", false)) == av), Rect2(mx + i * 160, y + 40, 140, 60))
		y += 116
	UI.metti(c, UI.testo("Ritmo delle fazioni artificiali", 26), Rect2(mx, y, w, 40))
	var R := [["Calmo", 1.5], ["Normale", 1.0], ["Svelto", .45]]
	for i in 3:
		var rr: float = R[i][1]
		UI.metti(c, UI.bottone_chiaro(R[i][0], func():
			scelte.ritmo = rr
			_prepara(modo), 24, absf(float(scelte.ritmo) - rr) < .01), Rect2(mx + i * minf(200, w / 3.0), y + 46, minf(180, w / 3.0 - 16), 66))
	var by := H - 130
	UI.metti(c, UI.bottone_chiaro("Indietro", _menu, 26), Rect2(mx0, by, 220, 74))
	var g := UI.bottone("Si comincia" if q in ["ia"] or (q == "solo" and int(scelte.get("umani", 1)) == 1) else "Apri la stanza", func(): _comincia(), 30)
	UI.metti(c, g, Rect2(mx0 + w0 - 380, by, 380, 74))
	g.grab_focus()
## i posti al tavolo: per ognuno il nome e chi lo occupa (tu, la IA con la sua forza, nessuno)
const TIPI_POSTO := [["umano", "Tu"], ["ia1", "IA facile"], ["ia2", "IA normale"], ["ia3", "IA forte"], ["no", "Nessuno"]]
func _posti_default() -> Array:
	var P := []
	for i in 6:
		P.append({"nome": scelte.get("nome", "Gens Mea") if i == 0 else NOMI_IA[i], "tipo": "umano" if i == 0 else ("ia3" if i < int(scelte.get("fazioni", 4)) else "no")})
	return P
func _posti(c: Control, mx: float, y: float, w: float) -> float:
	if not scelte.has("posti") or not scelte.posti is Array or scelte.posti.size() != 6:
		scelte.posti = _posti_default()
	var P: Array = scelte.posti
	var attivi := P.filter(func(p): return p.tipo != "no").size()
	var umani := P.filter(func(p): return p.tipo == "umano").size()
	var info := "I posti al tavolo: da 3 a 6 fazioni. Senza nessun «Tu» guardi una partita fra sole IA."
	if attivi < 3:
		info = "Servono almeno 3 fazioni al tavolo."
	UI.metti(c, UI.testo(info, 24, UI.ROSSO if attivi < 3 else UI.INCHIOSTRO), Rect2(mx, y, w, 36))
	y += 44
	var rh := 58.0
	var nw := minf(320.0, w * .26)
	var bw := minf(150.0, (w - nw - 60) / 5.0 - 8)
	for i in 6:
		var p: Dictionary = P[i]
		var ii: int = i
		UI.pannello(c, Rect2(mx, y + 8, 14, rh - 16), UI.riquadro(UI.colore(i), UI.INCHIOSTRO, 1, 3, 0))
		var e := _campo("Nome", str(p.nome), 18, 24)
		e.editable = p.tipo != "no"
		e.text_changed.connect(func(t):
			P[ii].nome = t
			if P[ii].tipo == "umano":
				scelte.nome = t)
		UI.metti(c, e, Rect2(mx + 26, y + 2, nw, rh - 6))
		var x := mx + 40 + nw
		for tp in TIPI_POSTO:
			var tt: String = tp[0]
			var b := UI.bottone_chiaro(tp[1], func():
				if tt == "umano":
					for j in 6:
						if P[j].tipo == "umano":
							P[j].tipo = "ia3"
				P[ii].tipo = tt
				_prepara(modo), 19, p.tipo == tt)
			b.focus_mode = FOCUS_NONE
			UI.metti(c, b, Rect2(x, y + 2, bw, rh - 6))
			x += bw + 8
		y += rh
	return y + 18
func _campo(ph: String, t: String, n: int, px: int) -> LineEdit:
	var e := LineEdit.new()
	e.text = t
	e.max_length = n
	e.placeholder_text = ph
	e.add_theme_font_override("font", UI.font_titoli)
	e.add_theme_font_size_override("font_size", px)
	e.add_theme_color_override("font_color", UI.INCHIOSTRO)
	e.add_theme_color_override("caret_color", UI.ROSSO)
	e.add_theme_stylebox_override("normal", UI.riquadro(Color.WHITE, UI.ORO, 3, 8, 12))
	e.add_theme_stylebox_override("focus", UI.riquadro(Color.WHITE, UI.ROSSO, 3, 8, 12))
	return e
func _salva_scelte() -> void:
	rete.salva("roma_scelte", JSON.stringify(scelte))
func _comincia() -> void:
	if str(scelte.nome).strip_edges() == "":
		scelte.nome = "Gens Mea"
	if modo == "ia" and scelte.get("posti") is Array and scelte.posti.filter(func(p): return p.tipo != "no").size() < 3:
		return
	_salva_scelte()
	posti = []
	if modo == "ia" or (modo == "solo" and int(scelte.get("umani", 1)) == 1):
		var sc: String = str(scelte.get("scenario", "antica"))
		if Guida.SCENARI.has(sc):
			_intro = Guida.SCENARI[sc]
			_intro_fine = _avvia_partita
			_gpag = 0
			_apri_guida_iniziale()
			return
		_avvia_partita()
		return
	if not rete.web:
		errore = "Stanze e telefoni funzionano nella versione web"
		_menu()
		return
	url_stanza = ""
	rete.avvia("")
	_stanza()

func _stanza() -> void:
	schermata = "stanza"
	var c := _pagina()
	var W := _dim().x
	var H := _dim().y
	var mx := W * .05
	var lato := minf(H - 380, W * .32)
	UI.pannello(c, Rect2(mx - 16, 24, W - 2 * mx + 32, H - 48), UI.foglio(12, 0, Color(UI.PERG, .95), UI.ORO, 4))
	UI.metti(c, UI.titolo("Si apre la seduta", 44), Rect2(mx, 40, lato + 200, 60))
	var fp := UI.pannello(c, Rect2(mx, 120, lato, lato), UI.riquadro(Color.WHITE, UI.ORO, 3, 8, 0))
	var q := QR.new()
	q.dati = rete.qr(url_stanza) if url_stanza != "" else ""
	UI.metti(c, q, Rect2(mx + 10, 130, lato - 20, lato - 20))
	UI.metti(c, UI.titolo(rete.codice if rete.codice != "" else "....", 90, UI.ROSSO), Rect2(mx, 126 + lato, lato, 110))
	UI.metti(c, UI.paragrafo("Inquadra il codice col telefono, oppure apri il gioco e scegli «Entra in una stanza» con le 4 lettere.", lato + 40, 24), Rect2(mx, 236 + lato, lato + 40, 80))
	var x := mx + lato + W * .05
	var w := W - x - mx
	UI.metti(c, UI.titolo("I senatori presenti", 36), Rect2(x, 40, w, 56))
	var L := _giocatori_stanza()
	var mxp := _max_posti()
	var rh := minf(84.0, (H - 360) / mxp)
	for k in mxp:
		var pieno := k < L.size()
		var p := UI.pannello(c, Rect2(x, 110 + k * rh, w, rh - 10), UI.foglio(8, 0, Color.WHITE if pieno else Color(UI.PERG, .5), UI.colore(k) if pieno else Color(UI.ORO, .4), 3))
		UI.metti(p, UI.titolo(L[k].nome if pieno else "Posto libero", int(rh * .34), UI.INCHIOSTRO if pieno else Color(UI.GRIGIO, .5)), Rect2(20, 0, w - 220, rh - 10))
		if pieno and L[k].get("ia", false):
			var kk: int = k
			UI.metti(p, UI.bottone_chiaro("Togli", func():
				posti.erase(L[kk])
				_stanza(), 20), Rect2(w - 150, 8, 130, rh - 26))
	var y := 110 + mxp * rh + 10
	var ba := UI.bottone_chiaro("Aggiungi una fazione IA", func():
		if _giocatori_stanza().size() < _max_posti():
			posti.append({"uid": "", "nome": _nome_ia(), "ia": true})
			_stanza(), 24)
	ba.disabled = L.size() >= mxp or modo == "solo"
	UI.metti(c, ba, Rect2(x, y, 420, 66))
	var g := UI.bottone("Si comincia", _avvia_partita, 30)
	g.disabled = L.size() < (1 if modo == "solo" else 2) or rete.codice == ""
	UI.metti(c, g, Rect2(W - mx - 360, H - 120, 360, 74))
	UI.metti(c, UI.bottone_chiaro("Chiudi la stanza", func():
		rete.chiudi()
		_menu(), 24), Rect2(x, H - 120, 300, 74))
	if errore != "":
		UI.metti(c, UI.testo(errore, 22, UI.ROSSO), Rect2(x, H - 170, w, 36))
func _max_posti() -> int:
	return 2 if modo == "solo" else 6
func _nome_ia() -> String:
	var usati := posti.map(func(p): return p.nome)
	for n in NOMI_IA:
		if not usati.has(n):
			return n
	return "Senato"
func _giocatori_stanza() -> Array:
	var L := []
	if modo in ["online", "solo"]:
		L.append({"uid": "io", "nome": scelte.nome})
	return L + posti

func _avvia_partita() -> void:
	var gg := []
	if modo == "ia" and posti.is_empty() and scelte.get("posti") is Array:
		var N := NOMI_IA.duplicate()
		for p in scelte.posti:
			if p.tipo == "no":
				continue
			var nome: String = str(p.nome).strip_edges()
			if nome == "":
				nome = N.pop_front()
			if p.tipo == "umano":
				gg.append({"uid": "io", "nome": nome, "ia": false})
			else:
				gg.append({"uid": "", "nome": nome, "ia": true, "liv": int(str(p.tipo).substr(2))})
	elif modo in ["ia", "solo"] and posti.is_empty():
		gg.append({"uid": "io", "nome": scelte.nome, "ia": false})
	else:
		for p in _giocatori_stanza():
			gg.append({"uid": p.uid, "nome": p.nome, "ia": p.get("ia", false)})
	if modo == "solo":
		var umani := gg.size()
		for i in range(umani, 5):
			gg.append({"uid": "", "nome": "", "ia": true})
		_assegna_neutrali(gg)
	elif modo != "ia" or not scelte.get("posti") is Array:
		var n: int = maxi(int(scelte.fazioni), gg.size())
		var N := NOMI_IA.duplicate()
		N.shuffle()
		var k := 0
		while gg.size() < n:
			gg.append({"uid": "", "nome": N[k], "ia": true})
			k += 1
	for i in gg.size():
		gg[i].col = i
	_nuovo_codice()
	m = _nuovo_motore()
	m.nuova({"modo": modo, "scenario": str(scelte.get("scenario", "antica")), "avanzate": bool(scelte.get("avanzate", false)) and modo != "solo"}, gg)
	m.prepara_scenario()
	if modo == "solo":
		_rinomina_neutrali()
	_entra_gioco()
	m.gioca()
func _assegna_neutrali(gg: Array) -> void:
	var nn := 0
	for g in gg:
		if g.ia:
			g.neutrale = "tmp"
			nn += 1
func _rinomina_neutrali() -> void:
	## dopo la distribuzione dei senatori: Imperiali (MIL), Plutocrati (INF), Conservatori (meno INF, +2), Populisti (+1)
	var S: Dictionary = m.S
	var neu := []
	for i in S.f.size():
		if S.f[i].ia:
			neu.append(i)
	var mil := func(f): return m.vivi(f).reduce(func(a, k): return a + S.sen[k].mil, 0)
	neu.sort_custom(func(a, b): return mil.call(a) > mil.call(b))
	var ordine := {}
	if not neu.is_empty():
		ordine[neu[0]] = "Imperiali"
		var resto := neu.slice(1)
		resto.sort_custom(func(a, b): return m.influenza_f(a) > m.influenza_f(b))
		if resto.size() > 0: ordine[resto[0]] = "Plutocrati"
		if resto.size() > 1: ordine[resto[-1]] = "Conservatori"
		if resto.size() > 2: ordine[resto[1]] = "Populisti"
	var CAR := {"Imperiali": {"nome": "imperiale", "onesta": .7, "avidita": .5, "prudenza": .4, "memoria": 1.0, "audacia": .8}, "Plutocrati": {"nome": "plutocrate", "onesta": .6, "avidita": .95, "prudenza": .6, "memoria": .8, "audacia": .4}, "Conservatori": {"nome": "conservatore", "onesta": .9, "avidita": .3, "prudenza": .95, "memoria": 1.2, "audacia": .1}, "Populisti": {"nome": "populista", "onesta": .6, "avidita": .4, "prudenza": .5, "memoria": 1.0, "audacia": .5}}
	for f in ordine:
		S.f[f].nome = ordine[f]
		S.f[f].neutrale = ordine[f]
		S.f[f].carattere = CAR[ordine[f]].duplicate()
	# senatori in più a Conservatori (2) e Populisti (1), dal mazzo
	for f in ordine:
		var extra: int = {"Conservatori": 2, "Populisti": 1}.get(ordine[f], 0)
		for i in extra:
			for j in range(S.mazzo.size() - 1, -1, -1):
				if Motore.C[S.mazzo[j]].t == "fam":
					var cid: String = S.mazzo[j]
					S.mazzo.remove_at(j)
					var k: String = m._crea_senatore(cid)
					S.sen[k].f = f
					S.sen[k].dove = "roma"
					break
	# il senatore più influente dei Plutocrati è il Console di Roma provvisorio (4.01.2)
	for f in ordine:
		if ordine[f] == "Plutocrati" and not m.vivi(f).is_empty():
			var L: Array = m.vivi(f)
			L.sort_custom(func(a, b): return S.sen[a].inf > S.sen[b].inf)
			for k in m.vivi():
				if S.sen[k].uff == "console_roma":
					S.sen[k].uff = ""
					S.sen[k].inf -= 5
					S.sen[k].exc = false
			S.sen[L[0]].uff = "console_roma"
			S.sen[L[0]].exc = true
			S.sen[L[0]].inf += 5
func _nuovo_motore() -> Motore:
	var mm := Motore.new()
	add_child(mm)
	mm.ritmo = float(scelte.ritmo)
	mm.cambiato.connect(_cambiato)
	# la Curia in 3D mette in scena il Senato; la IA aspetta che la scena finisca
	mm.scena.connect(func(e): tav.evento_3d(e))
	mm.regia_occupata = func(): return tav.aula != null and tav.aula.occupata()
	return mm
func _avvia_tutorial() -> void:
	modo = "tutorial"
	_apri_guida_iniziale()
func _parti_tutorial() -> void:
	var gg := [{"uid": "io", "nome": scelte.nome, "ia": false, "col": 0}, {"uid": "", "nome": "Claudii", "ia": true, "col": 1}, {"uid": "", "nome": "Fabii", "ia": true, "col": 2}]
	_nuovo_codice()
	m = _nuovo_motore()
	m.ritmo = maxf(1.2, float(scelte.ritmo))
	m.rng.seed = 1964
	m.nuova({"modo": "tutorial"}, gg)
	m.prepara_scenario()
	guida_on = true
	_entra_gioco()
	m.gioca()
func _nuovo_codice() -> void:
	codice_partita = ""
	for k in 6:
		codice_partita += "ABCDEFGHJKLMNPQRSTUVWXYZ"[randi() % 24]
func _entra_gioco() -> void:
	schermata = "gioco"
	finestra = ""
	UI.svuota(strato)
	tav.visible = true
	tav.scene3d = bool(scelte.get("scene3d", true))
	tav.tv = modo == "tv"
	guida_on = modo == "tutorial"
	_cambiato()

# ---------------------------------------------------------------- partita
func _cambiato() -> void:
	if m == null:
		return
	v = Vista.fai(m)
	_pub = .15
	_aggiorna()
	if m.punto != _punto:
		_punto = m.punto
		_salva = .5
func _aggiorna() -> void:
	mia = v.mani.get("io", {}) if modo != "tv" else {}
	var p: Variant = mia.get("pend")
	tav.guida = ""
	if guida_on and p is Dictionary:
		tav.guida = Guida.testo(p)
	var n: int = v.log.size()
	if n != _visto:
		if _visto >= 0 and not v.log.is_empty():
			var t: String = str(v.log[-1][2])
			if t in ["battaglia", "vittoria"]: suona("punti")
			elif t == "fase": suona("turno")
			elif t == "fine": suona("fine")
			elif t != "": suona("carta")
		_visto = n
	tav.mostra(v, mia)
	if guida_on and p is Dictionary:
		_consiglia(false)
func _risposta(x: Variant) -> void:
	var p: Variant = mia.get("pend")
	if m == null or not p is Dictionary:
		return
	suona("tocca")
	m.rispondi(int(mia.i), int(p.nd), x)
func _consiglia(applica := true) -> void:
	var p: Variant = mia.get("pend")
	if m == null or not p is Dictionary:
		return
	var r: Variant = IA.rispondi(m, int(mia.i), p)
	if p.k == "scelta":
		tav.consiglio = int(r)
	elif p.k == "numero":
		tav.numero = int(r)
	elif p.k == "multi" and r is Array:
		tav.sel = r.duplicate()
	if applica:
		tav.ridisegna()
func _vai(q: String) -> void:
	match q:
		"consiglio": _consiglia()
		"nuova":
			m = null
			_menu()
		"log": _scarica_log()
		_: _apri(q)
## il registro completo della partita (cronaca e decisioni), per allenare la IA
func _scarica_log() -> void:
	if m == null:
		return
	var testo: String = m.esporta_log()
	var nome := "repubblica_di_roma_%s.json" % Time.get_datetime_string_from_system().replace(":", "-")
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(testo.to_utf8_buffer(), nome, "application/json")
	else:
		var f := FileAccess.open("user://" + nome, FileAccess.WRITE)
		if f:
			f.store_string(testo)
			f.close()
		OS.shell_open(ProjectSettings.globalize_path("user://"))
func _process(dt: float) -> void:
	if m == null or schermata != "gioco":
		return
	if _pub > 0:
		_pub -= dt
		if _pub <= 0 and modo in ["tv", "online", "solo"] and rete.codice != "":
			rete.stato(v)
	if _salva > 0:
		_salva -= dt
		if _salva <= 0:
			_scrivi_salvataggio()

func _scrivi_salvataggio() -> void:
	if modo == "tutorial" or m == null:
		return
	if m.S.fine:
		salvata = ""
		rete.salva("roma_partita", "")
		return
	salvata = JSON.stringify({"S": m.punto, "modo": modo, "codice": codice_partita, "stanza": rete.codice})
	rete.salva("roma_partita", salvata)
	if rete.web:
		rete.salva_campionato(codice_partita, salvata)
func _riprendi(j: String) -> void:
	var d: Variant = JSON.parse_string(j) if j != "" else null
	if not d is Dictionary or not d.has("S"):
		errore = "Non trovo questa partita"
		salvata = ""
		_menu()
		return
	var s: Variant = JSON.parse_string(str(d.S))
	if not s is Dictionary:
		errore = "Il salvataggio è rovinato"
		_menu()
		return
	modo = d.modo
	codice_partita = d.codice
	m = _nuovo_motore()
	m.S = Motore.intero(s)
	if modo in ["tv", "online"] and rete.web:
		rete.avvia(d.get("stanza", ""))
	_entra_gioco()
	m.gioca()

# ---------------------------------------------------------------- rete
func _chiedi_stanza() -> void:
	_domanda("Entra in una stanza", "4 lettere", 4, func(t):
		if rete.web:
			rete.vai_telefono(t)
		else:
			errore = "Le stanze funzionano nella versione web"
			_menu())
func _chiedi_codice() -> void:
	_domanda("Riprendi una partita", "6 lettere", 6, func(t):
		if not rete.web:
			errore = "I codici funzionano nella versione web"
		else:
			rete.chiedi_campionato(t.to_upper())
			errore = "Cerco la partita..."
		_menu())
func _domanda(t: String, ph: String, n: int, f: Callable) -> void:
	var c := _pagina()
	schermata = "domanda"
	var W := _dim().x
	var H := _dim().y
	var p := UI.pannello(c, Rect2(W / 2 - 400, H / 2 - 200, 800, 400), UI.foglio(12, 0, UI.PERG, UI.ORO, 4))
	UI.metti(p, UI.titolo(t, 44), Rect2(50, 30, 700, 64))
	var e := _campo(ph, "", n, 56)
	e.alignment = HORIZONTAL_ALIGNMENT_CENTER
	e.text_changed.connect(func(x):
		var q := e.caret_column
		e.text = x.to_upper()
		e.caret_column = q)
	UI.metti(p, e, Rect2(50, 120, 700, 100))
	UI.metti(p, UI.bottone_chiaro("Indietro", _menu, 26), Rect2(50, 280, 260, 76))
	var ok := func():
		if e.text.length() == n:
			f.call(e.text.strip_edges())
	UI.metti(p, UI.bottone("Vai", ok, 30), Rect2(350, 280, 400, 76))
	e.text_submitted.connect(func(_x): ok.call())
	e.grab_focus()
func _evento(e: Dictionary) -> void:
	match e.get("e", ""):
		"stanza":
			url_stanza = rete.url
			if schermata == "stanza":
				_stanza()
			elif schermata == "gioco":
				rete.stato(v)
		"entra":
			var u: String = e.uid
			if m != null and schermata == "gioco":
				rete.stato(v)
				return
			for p in posti:
				if p.uid == u:
					p.nome = str(e.nome).substr(0, 16)
					_stanza()
					return
			if schermata == "stanza" and _giocatori_stanza().size() < _max_posti():
				posti.append({"uid": u, "nome": str(e.nome).substr(0, 16)})
				suona("punti")
				_stanza()
		"esce":
			if schermata == "stanza":
				posti = posti.filter(func(p): return p.uid != e.uid)
				_stanza()
		"azione":
			var p: Variant = JSON.parse_string(str(e.get("p", "")))
			if m == null or not p is Dictionary or schermata != "gioco":
				return
			p = Motore.intero(p)
			if e.k == "a":
				for i in m.S.f.size():
					var g: Dictionary = m.S.f[i]
					if g.uid == e.uid and g.uid != "" and g.pend != null:
						m.rispondi(i, int(p.get("nd", -1)), p.get("v"))
						return
			elif e.k == "posto":
				if m.S.f.any(func(g): return g.uid == e.uid) or not p.get("i") is int:
					return
				var i: int = p.i
				if i >= 0 and i < m.S.f.size() and m.S.f[i].ia:
					m.S.f[i].ia = false
					m.S.f[i].uid = e.uid
					_cambiato()
		"campionato":
			if schermata == "menu":
				if e.get("dati", "") == "":
					errore = "Nessuna partita con il codice %s" % e.get("codice", "")
					_menu()
				else:
					_riprendi(e.dati)
		"errore":
			errore = str(e.get("msg", ""))
			if schermata == "stanza":
				errore = "Non riesco a collegarmi: " + errore
				_stanza()

# ---------------------------------------------------------------- finestre
func _chiudi_finestra() -> void:
	finestra = ""
	if schermata == "menu":
		_menu()
		return
	UI.svuota(strato)
func _velo() -> Control:
	UI.svuota(strato)
	var c := ColorRect.new()
	c.color = Color(.08, .04, .02, .78)
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	strato.add_child(c)
	c.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_chiudi_finestra())
	return c
func _apri(q: String) -> void:
	finestra = q
	match q:
		"regole": _regole()
		"diario": _diario()
		"menu": _menu_partita()
		"guida0": _apri_guida_iniziale()
func _menu_partita() -> void:
	var c := _velo()
	var W := _dim().x
	var H := _dim().y
	var stanza := modo in ["tv", "online", "solo"] and url_stanza != ""
	var w := 1180.0 if stanza else 720.0
	var hp := 770.0
	var p := UI.pannello(c, Rect2((W - w) / 2, (H - hp) / 2, w, hp), UI.foglio(12, 0, UI.PERG, UI.ORO, 4))
	p.mouse_filter = MOUSE_FILTER_STOP
	UI.metti(p, UI.titolo("Menu", 44), Rect2(40, 20, 500, 60))
	var B := [["Continua", _chiudi_finestra, true], ["Suoni: %s" % ("sì" if scelte.audio else "no"), func():
		scelte.audio = not scelte.audio
		_salva_scelte()
		_apri("menu"), false], ["Ritmo della IA: %s" % {1.5: "calmo", 1.0: "normale", .45: "svelto"}.get(float(scelte.ritmo), "normale"), func():
		scelte.ritmo = {1.5: 1.0, 1.0: .45, .45: 1.5}.get(float(scelte.ritmo), 1.0)
		if m: m.ritmo = float(scelte.ritmo)
		_salva_scelte()
		_apri("menu"), false], ["Senato in 3D: %s" % ("sì" if scelte.get("scene3d", true) else "no"), func():
		scelte.scene3d = not scelte.get("scene3d", true)
		tav.scene3d = scelte.scene3d
		tav.quadro = ""
		_salva_scelte()
		tav.ridisegna()
		_apri("menu"), false], ["Guida alle decisioni: %s" % ("sì" if guida_on else "no"), func():
		guida_on = not guida_on
		_aggiorna()
		_apri("menu"), false], ["Schermo intero", func(): rete.schermo_intero(), false], ["Torna al menu principale", func():
		if modo in ["tv", "online", "solo"]:
			rete.chiudi()
		if m != null and not m.S.fine:
			_scrivi_salvataggio()
		if m:
			m.queue_free()
		m = null
		tav.visible = false
		_menu(), false]]
	var y := 100.0
	for b in B:
		UI.metti(p, UI.bottone(b[0], b[1], 26) if b[2] else UI.bottone_chiaro(b[0], b[1], 24), Rect2(40, y, 640, 66))
		y += 78
	if modo in ["ia", "solo", "tv", "online"]:
		UI.metti(p, UI.testo("Per riprendere da un altro dispositivo:", 22, UI.GRIGIO), Rect2(40, y + 6, 420, 40))
		UI.metti(p, UI.titolo(codice_partita, 36, UI.ROSSO), Rect2(460, y, 220, 50))
	if stanza:
		var q := QR.new()
		q.dati = rete.qr(url_stanza)
		UI.metti(p, q, Rect2(740, 100, 400, 400))
		UI.metti(p, UI.titolo("Stanza %s" % rete.codice, 40, UI.ROSSO), Rect2(740, 510, 400, 60))
		UI.metti(p, UI.paragrafo("Chi entra adesso può prendere il posto di una fazione IA.", 400, 22), Rect2(740, 574, 400, 80))
func _diario() -> void:
	var c := _velo()
	var W := _dim().x
	var H := _dim().y
	var p := UI.pannello(c, Rect2(W * .08, 40, W * .84, H - 80), UI.foglio(12, 0, UI.PERG, UI.ORO, 4))
	p.mouse_filter = MOUSE_FILTER_STOP
	var w := W * .84
	UI.metti(p, UI.titolo("Annali della Repubblica", 40), Rect2(40, 14, 800, 60))
	UI.metti(p, UI.bottone_chiaro("Chiudi", _chiudi_finestra, 22), Rect2(w - 200, 18, 170, 56))
	var righe := int((H - 80 - 110) / 30)
	var L: Array = v.get("log", []).slice(-righe * 2)
	for q in L.size():
		var x := 40 + (q / righe) * (w - 60) / 2
		var y := 86 + (q % righe) * 30
		var col: Color = UI.ROSSO if str(L[q][2]) in ["fase", "fine", "tradimento"] else (UI.BLU if str(L[q][2]) in ["voce", "accordo"] else UI.INCHIOSTRO)
		UI.metti(p, UI.testo("%d · %s" % [int(L[q][0]), L[q][1]], 19, col, UI.font_grasso if str(L[q][2]) == "fase" else UI.font_testo), Rect2(x, y, (w - 60) / 2 - 16, 30))
func _lente(cid: String, info: String) -> void:
	var prima := finestra
	var c := ColorRect.new()
	c.color = Color(.08, .04, .02, .82)
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	strato.add_child(c)
	c.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			finestra = prima
			c.queue_free())
	var W := _dim().x
	var H := _dim().y
	var cw := minf(W * .48, 900.0)
	var ch := cw * 501.0 / 700.0
	var im: Control = UI.Carta.new(cid)
	for s in v.get("sen", []):
		if s.carta == cid:
			var capo := false
			if int(s.f) >= 0 and int(s.f) < v.f.size():
				capo = v.f[int(s.f)].capo == s.k
			im = UI.Senatore.new(s, capo)
			break
	UI.metti(c, im, Rect2(W * .04, (H - ch) / 2, cw, ch))
	im.mouse_filter = MOUSE_FILTER_IGNORE
	var tw := W - cw - W * .12
	var spieg := info if info != "" else Regole.spiega_carta(cid)
	var p := UI.pannello(c, Rect2(W * .08 + cw, (H - ch) / 2, tw, ch), UI.foglio(12, 0, UI.PERG, UI.ORO, 4))
	UI.metti(p, UI.ricco(spieg, tw - 48, 24), Rect2(24, 24, tw - 48, ch - 80))
	UI.metti(p, UI.testo("Tocca per chiudere", 20, UI.GRIGIO, UI.font_corsivo), Rect2(24, ch - 50, tw - 48, 34))
func _regole() -> void:
	finestra = "regole"
	var c := _velo()
	var W := _dim().x
	var H := _dim().y
	var f := UI.pannello(c, Rect2(16, 14, W - 32, H - 28), UI.foglio(12, 0, UI.PERG, UI.ORO, 4))
	f.mouse_filter = MOUSE_FILTER_STOP
	var P: Array = Regole.PAGINE
	_pag = clampi(_pag, 0, P.size() - 1)
	var iw := clampf(W * .2, 260, 380)
	var h := (H - 120) / P.size()
	for q in P.size():
		var qq: int = q
		var b := UI.bottone_chiaro(P[q].t, func():
			_pag = qq
			suona("tocca")
			_regole(), int(clampf(h * .42, 14, 21)), q == _pag)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = FOCUS_NONE
		UI.metti(f, b, Rect2(20, 30 + q * h, iw, h - 4))
	var x := iw + 50
	var w := W - 32 - x - 30
	var pg: Dictionary = P[_pag]
	UI.metti(f, UI.titolo(pg.t, 40), Rect2(x, 24, w - 220, 58))
	UI.metti(f, UI.bottone("Chiudi", _chiudi_finestra, 24), Rect2(x + w - 190, 24, 190, 56))
	Regole.pagina(f, pg, Rect2(x, 96, w, H - 28 - 96 - 90))
	var by := H - 28 - 80
	if _pag > 0:
		UI.metti(f, UI.bottone_chiaro("Indietro", func():
			_pag -= 1
			_regole(), 22), Rect2(x, by, 200, 58))
	var np := UI.testo("%d di %d" % [_pag + 1, P.size()], 22, UI.GRIGIO)
	np.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.metti(f, np, Rect2(x + w / 2 - 100, by, 200, 58))
	if _pag < P.size() - 1:
		UI.metti(f, UI.bottone_chiaro("Avanti", func():
			_pag += 1
			_regole(), 22), Rect2(x + w - 200, by, 200, 58))
var _gpag := 0
var _intro: Array = []
var _intro_fine := Callable()
func _apri_guida_iniziale() -> void:
	finestra = "guida0"
	schermata = "tutorial0"
	var c := _pagina()
	var W := _dim().x
	var H := _dim().y
	var P: Array = Guida.INTRO if _intro.is_empty() else _intro
	_gpag = clampi(_gpag, 0, P.size() - 1)
	var pg: Dictionary = P[_gpag]
	var f := UI.pannello(c, Rect2(30, 24, W - 60, H - 48), UI.foglio(12, 0, Color(UI.PERG, .97), UI.ORO, 4))
	var iw := (W - 60) * .42
	var im := UI.quadro(UI.img(pg.img), Vector2(iw, H - 48 - 150), true)
	im.position = Vector2(24, 24)
	f.add_child(im)
	var x := iw + 60
	var w := W - 60 - x - 30
	UI.metti(f, UI.titolo(pg.t, 42), Rect2(x, 30, w, 60))
	UI.metti(f, UI.ricco(pg.s, w, int(clampf(H / 40.0, 18, 27))), Rect2(x, 104, w, H - 48 - 240))
	var by := H - 48 - 100
	UI.metti(f, UI.bottone_chiaro("Esci", _menu, 22), Rect2(24, by, 180, 66))
	if _gpag > 0:
		UI.metti(f, UI.bottone_chiaro("Indietro", func():
			_gpag -= 1
			_apri_guida_iniziale(), 22), Rect2(x, by, 200, 66))
	var np := UI.testo("%d di %d" % [_gpag + 1, P.size()], 22, UI.GRIGIO)
	np.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.metti(f, np, Rect2(x + w / 2 - 100, by, 200, 66))
	var ult: bool = _gpag == P.size() - 1
	UI.metti(f, UI.bottone("Si comincia!" if ult else "Avanti", func():
		if ult:
			_gpag = 0
			if _intro.is_empty():
				_parti_tutorial()
			else:
				_intro = []
				_intro_fine.call()
		else:
			_gpag += 1
			_apri_guida_iniziale(), 26), Rect2(x + w - 260, by, 260, 66))
