class_name Motore
extends Node
## Tutte le regole di Republic of Rome (2ª edizione, Living Rules 1.07), scenario Repubblica Antica.
## La partita è una sequenza di fasi scritte come una storia: quando serve una decisione di una fazione
## il motore si ferma (chiedi) finché la risposta arriva dal tavolo, da un telefono o dalla IA.
## Lo stato S è un dizionario semplice: si salva in JSON all'inizio di ogni fase e da lì si riprende.

signal cambiato
signal risposto
## eventi per la regia 3D (non salvati): {k: tipo, ...}
signal scena(e: Dictionary)

static var C := {}            # carte
static var TAB_EVENTI := {}
static var TAB_ERE := {}
const SCENARI := {"antica": "Repubblica Antica", "mezzo": "Repubblica di Mezzo", "tarda": "Repubblica Tarda"}
const FASI := ["mortalita", "rendite", "foro", "popolazione", "senato", "combattimento", "rivoluzione"]
const NOMI_FASI := {"mortalita": "Mortalità", "rendite": "Rendite", "foro": "Foro", "popolazione": "Popolazione", "senato": "Senato", "combattimento": "Combattimento", "rivoluzione": "Rivoluzione"}
const UFFICI := ["dittatore", "console_roma", "console_campo", "censore", "magister"]
const NOMI_UFFICI := {"dittatore": "Dittatore", "console_roma": "Console di Roma", "console_campo": "Console sul campo", "censore": "Censore", "magister": "Maestro della cavalleria"}
const FAZIONI := ["Rossi", "Azzurri", "Verdi", "Gialli", "Porpora", "Bianchi"]
const CRT := {3: ["S", 99, 99], 4: ["S", 4, 4], 5: ["S", 3, 3], 6: ["S", 2, 2], 7: ["S", 1, 1], 8: ["P", 5, 5], 9: ["P", 4, 4], 10: ["P", 3, 3], 11: ["P", 2, 2], 12: ["P", 1, 1], 13: ["P", 0, 0], 14: ["V", 4, 4], 15: ["V", 3, 3], 16: ["V", 2, 2], 17: ["V", 1, 1], 18: ["V", 0, 0]}
const APPELLO := {2: -99, 3: -16, 4: -12, 5: -8, 6: -4, 7: 0, 8: 4, 9: 8, 10: 12, 11: 16, 12: 99}
const GIOCHI := [["Corse e dadi", 7, 1], ["Festa di sangue", 13, 2], ["Gladiatori", 18, 3]]
const LEGGI_AGRARIE := {1: {"costo": 20, "pro": 2, "co": 1, "contro": 1, "dis": 1}, 2: {"costo": 5, "pro": 2, "co": 1, "contro": 1, "dis": 2}, 3: {"costo": 10, "pro": 4, "co": 2, "contro": 2, "dis": 3}}

var S := {}
var nd := 0
var ritmo := 0.0                # pausa delle decisioni IA (0 nelle prove)
var regia_occupata := Callable()  # la regia 3D sta recitando una scena
var senato_obj
var foro_obj
var finito := false
var rng := RandomNumberGenerator.new()
static var stampa := false

static func carica() -> void:
	if not C.is_empty():
		return
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/dati/carte.json"))
	C = j.carte
	for era in ["er", "mr", "lr"]:
		TAB_ERE[era] = {}
		for k in j["eventi_" + era]:
			TAB_ERE[era][int(k)] = j["eventi_" + era][k]
	TAB_EVENTI = TAB_ERE.er

## Godot legge i numeri del JSON come decimali: li rimette interi dove servono
static func intero(v: Variant) -> Variant:
	if v is float and v == floor(v):
		return int(v)
	if v is Array:
		return v.map(func(x): return intero(x))
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = intero(v[k])
		return d
	return v

func _init() -> void:
	carica()
	rng.randomize()
	senato_obj = Senato.new(self)
	foro_obj = Foro.new(self)

# ================================================================ dadi e registro
func d6(n := 1) -> int:
	var t := 0
	for i in n:
		t += rng.randi_range(1, 6)
	return t
func dadi(n: int) -> Array:
	var a := []
	for i in n:
		a.append(rng.randi_range(1, 6))
	return a
## i Cattivi presagi tolgono 1 a quasi tutti i tiri
func presagi() -> int:
	return int(S.get("presagi", 0))
func nota(t: String, tipo := "") -> void:
	t = grammatica(t)
	S.log.append([S.turno, t, tipo])
	if stampa:
		print("[%d %s] %s" % [S.turno, S.fase, t])
	if S.log.size() > 2500:
		S.log = S.log.slice(-2500)
	if tipo != "":
		S.ultimo = {"t": t, "tipo": tipo, "n": S.log.size()}
	cambiato.emit()
func regia(e: Dictionary) -> void:
	scena.emit(e)
func nome(k: String) -> String:
	return S.sen[k].n if S.sen.has(k) else k
func nome_f(f: int) -> String:
	return S.f[f].nome if f >= 0 else "il Foro"

## "dei Azzurri" -> "degli Azzurri": articoli e preposizioni davanti ai nomi delle fazioni
const _GLI := {"i": "gli", "I": "Gli", "dei": "degli", "Dei": "Degli", "ai": "agli", "Ai": "Agli", "dai": "dagli", "Dai": "Dagli", "sui": "sugli", "nei": "negli", "coi": "con gli", "con i": "con gli", "Con i": "Con gli", "tra i": "tra gli", "fra i": "fra gli"}
func _vuole_gli(n: String) -> bool:
	var l := n.to_lower()
	if l.is_empty():
		return false
	if "aeiouhàèéìòù".contains(l[0]):
		return true
	if l[0] in ["z", "x", "y"]:
		return true
	if l.length() > 1 and ((l[0] == "s" and not "aeiou".contains(l[1])) or l.begins_with("gn") or l.begins_with("ps") or l.begins_with("pn")):
		return true
	return false
var _re_gli := {}
func grammatica(t: String) -> String:
	if S.is_empty() or not S.has("f") or not t.contains(" "):
		return t
	for g in S.f:
		var n: String = g.nome
		if not t.contains(n) or not _vuole_gli(n):
			continue
		if not _re_gli.has(n):
			var L := []
			for a in _GLI:
				L.append([RegEx.create_from_string("(^|[^\\p{L}])" + a + " " + n + "(?![\\p{L}])"), "$1" + _GLI[a] + " " + n])
			_re_gli[n] = L
		for r in _re_gli[n]:
			t = r[0].sub(t, r[1], true)
	return t

# ================================================================ decisioni
## Chiede una decisione a una fazione e aspetta la risposta.
## d = {q: tag per la IA, k: "scelta"|"multi"|"numero"|"tesoro", t: titolo, s: spiegazione, o: opzioni}
func chiedi(f: int, d: Dictionary) -> Variant:
	nd += 1
	d.nd = nd
	if not d.has("k"):
		d.k = "scelta"
	for c in ["t", "s"]:
		if d.get(c) is String:
			d[c] = grammatica(d[c])
	if d.get("o") is Array:
		for x in d.o:
			if x is Dictionary:
				for c in ["t", "d"]:
					if x.get(c) is String:
						x[c] = grammatica(x[c])
	var g: Dictionary = S.f[f]
	if g.ia:
		if ritmo > 0:
			g.pend = d
			g.pensa = true
			cambiato.emit()
			await Engine.get_main_loop().create_timer(ritmo * (0.6 + randf() * 0.8)).timeout
			# la regia 3D finisce la scena prima che la IA vada avanti (massimo 15 secondi)
			var att := 0.0
			while regia_occupata.is_valid() and regia_occupata.call() and att < 15.0:
				await Engine.get_main_loop().create_timer(0.1).timeout
				att += 0.1
			g.pensa = false
		g.pend = null
		var r: Variant = IA.rispondi(self, f, d)
		# IA più deboli: ogni tanto una scelta a caso
		var errore: float = {1: .3, 2: .08}.get(int(g.get("liv", 3)), 0.0)
		if d.k == "scelta" and d.o.size() > 1 and rng.randf() < errore:
			r = rng.randi_range(0, d.o.size() - 1)
		var vv: Variant = _valida(d, r)
		_registra(f, d, vv)
		return vv
	g.pend = d
	g.risp = null
	cambiato.emit()
	while true:
		var x: Array = await risposto
		if x[0] == f and x[1] == d.nd:
			break
	var v: Variant = g.risp
	g.pend = null
	g.risp = null
	_registra(f, d, v)
	return v
## registro delle decisioni, scaricabile a fine partita per allenare la IA
func _registra(f: int, d: Dictionary, r: Variant) -> void:
	if not S.has("registro"):
		S.registro = []
	var o := []
	if d.get("o") is Array:
		for x in d.o:
			if o.size() < 12:
				o.append(str(x.get("t", "")) if x is Dictionary else str(x))
	S.registro.append({"turno": S.turno, "fase": S.fase, "f": f, "ia": S.f[f].ia, "q": str(d.get("q", "")), "k": d.k, "t": str(d.get("t", "")), "o": o, "r": r, "tesoro": S.tesoro, "disordini": S.disordini})
	if S.registro.size() > 3000:
		S.registro = S.registro.slice(-3000)
func esporta_log() -> String:
	var fz := []
	for i in S.f.size():
		var g: Dictionary = S.f[i]
		fz.append({"nome": g.nome, "ia": g.ia, "liv": g.get("liv", 2), "carattere": g.carattere.get("nome", "") if g.ia else "", "influenza": influenza_f(i)})
	return JSON.stringify({"gioco": "La Repubblica di Roma", "cfg": S.cfg, "turni": S.turno, "esito": S.esito, "vincitore": S.vincitore, "fazioni": fz, "cronaca": S.log, "decisioni": S.get("registro", [])}, "  ")
func rispondi(f: int, n: int, v: Variant) -> bool:
	if f < 0 or f >= S.f.size():
		return false
	var g: Dictionary = S.f[f]
	if g.pend == null or int(g.pend.nd) != n:
		return false
	var ok: Variant = _valida(g.pend, v)
	if ok == null:
		return false
	g.risp = ok
	risposto.emit([f, n])
	return true
func _valida(d: Dictionary, v: Variant) -> Variant:
	match d.k:
		"scelta":
			if (v is int or v is float) and int(v) >= 0 and int(v) < d.o.size():
				return int(v)
			return 0
		"multi":
			if not v is Array:
				return []
			var r := []
			for x in v:
				if (x is int or x is float) and int(x) >= 0 and int(x) < d.o.size() and not r.has(int(x)):
					r.append(int(x))
			return r.slice(0, int(d.get("max", 99)))
		"numero":
			if not (v is int or v is float):
				return int(d.get("min", 0))
			return clampi(int(v), int(d.get("min", 0)), int(d.get("max", 0)))
		"tesoro":
			return v if v is Dictionary else {}
	return v
func scegli(f: int, q: String, t: String, s: String, o: Array, extra := {}) -> Variant:
	## comodità: restituisce direttamente il valore v dell'opzione scelta
	if o.is_empty():
		return null
	var d := {"q": q, "t": t, "s": s, "o": o}
	d.merge(extra)
	var i: int = await chiedi(f, d)
	return o[i].get("v")
func numero(f: int, q: String, t: String, s: String, mn: int, mx: int, extra := {}) -> int:
	if mx <= mn:
		return mn
	var d := {"q": q, "k": "numero", "t": t, "s": s, "min": mn, "max": mx}
	d.merge(extra)
	return await chiedi(f, d)
func si_no(f: int, q: String, t: String, s: String, extra := {}) -> bool:
	return await scegli(f, q, t, s, [{"t": "Sì", "v": true}, {"t": "No", "v": false}], extra)

# ================================================================ nuova partita
## giocatori: [{nome, ia, liv, uid, col}]
func nuova(cfg: Dictionary, giocatori: Array) -> void:
	S = {"cfg": cfg, "turno": 0, "fase": "inizio", "f": [], "sen": {}, "mazzo": [], "scarti": [], "foro_sen": [], "curia_sen": [], "curia_conc": [], "foro_conc": [], "capi_curia": [],
		"guerre": {}, "ordine_guerre": [], "prov": {}, "foro_prov": [], "leg": [], "flo": [], "tesoro": 100, "disordini": 0, "eventi": {}, "leggi": [], "agrarie": [], "carenza": 0, "noreclute": false,
		"presagi": 0, "log": [], "fine": false, "vincitore": -1, "esito": "", "era_finita": false, "mod_combattimento": [], "ultimo": {}, "accordi": [], "patti": [], "rancori": {}, "ribelle": "", "cfl": "",
		"dado": [], "voto": {}, "aula": {}, "seq": 0}
	for i in giocatori.size():
		var p: Dictionary = giocatori[i]
		S.f.append({"nome": p.get("nome", FAZIONI[i]), "col": p.get("col", i), "ia": p.get("ia", false), "liv": p.get("liv", 3), "uid": p.get("uid", ""), "volto": p.get("volto", i),
			"tesoro": 0, "mano": [], "capo": "", "pend": null, "risp": null, "pensa": false, "neutrale": p.get("neutrale", ""), "carattere": p.get("carattere", IA.carattere(i)), "fama": 0})
	for n in 25:
		S.leg.append({"n": n + 1, "vet": false, "fed": "", "loc": "pool"})
		S.flo.append({"n": n + 1, "loc": "pool"})
	for i in 4:
		S.leg[i].loc = "roma"

func _crea_senatore(cid: String) -> String:
	var c: Dictionary = C[cid]
	var k := cid
	S.sen[k] = {"k": k, "n": c.n, "id": str(c.id), "num": int(str(c.id).to_int()), "carta": cid, "fam": cid if c.t == "fam" else "", "sta": cid if c.t == "sta" else "",
		"mil": int(c.mil), "ora": int(c.ora), "lea": int(c.lea), "inf": int(c.inf), "pop": int(c.get("pop", 0)), "cav": 0, "tes": 0, "f": -1, "dove": "foro",
		"uff": "", "exc": false, "corr": false, "magg": false, "conc": [], "cmd": "", "rib": false, "prig": false, "corrotte": []}
	return k

## solitario e due giocatori con le regole ufficiali: il Senato della coalizione di governo
func solitario() -> bool:
	return S.get("cfg", {}).get("modo", "") == "solo" and S.f.any(func(g): return g.get("neutrale", "") != "")
func avanzate() -> bool:
	return bool(S.get("cfg", {}).get("avanzate", false))
func scenario() -> String:
	return S.get("cfg", {}).get("scenario", "antica")
## l'era in corso: nello scenario esteso cambia quando si pesca la prima carta del mazzo nuovo,
## in quello di storia alternativa al turno 8 e al turno 16
func era() -> String:
	match scenario():
		"mezzo": return "mr"
		"tarda": return "lr"
		"estesa", "estesa_mezzo": return S.get("era", "er" if scenario() == "estesa" else "mr")
		"alternativa": return "lr" if S.turno >= 16 else ("mr" if S.turno >= 8 else "er")
	return "er"
## numero di fedeltà delle legioni a un ribelle (1.11.31): 5 Antica, 4 Mezzo, 3 Tarda
func fedelta() -> int:
	return {"er": 5, "mr": 4, "lr": 3}[era()]
func tabella_eventi() -> Dictionary:
	return TAB_ERE[era()]
## nello scenario esteso la prima carta di un mazzo nuovo fa cambiare era
func controlla_era(cid: String) -> void:
	if not scenario() in ["estesa", "estesa_mezzo"]:
		return
	var e: String = C[cid].get("era", "er")
	var ordine := ["er", "mr", "lr"]
	if ordine.find(e) > ordine.find(era()):
		S.era = e
		nota("Si pesca la prima carta della %s: cambiano la tabella degli eventi e la fedeltà delle legioni" % ("Repubblica di Mezzo" if e == "mr" else "Repubblica Tarda"), "fase")
func _carte_era(era: String) -> Array:
	var L := []
	for k in C:
		if C[k].get("era", "") == era and C[k].t in ["fam", "sta", "guerra", "capo", "conc", "intr", "legge", "evf"]:
			L.append(k)
	L.sort()
	return L

## Preparazione degli scenari (3.01, 3.02, 3.03)
func prepara_scenario() -> void:
	match scenario():
		"mezzo": _prepara_mezzo()
		"tarda": _prepara_tarda()
		"estesa": _prepara_estesa(true)
		"estesa_mezzo": _prepara_estesa(false)
		"alternativa": _prepara_alternativa()
		_: _prepara_antica()
	_console_provvisorio()

func _prepara_antica() -> void:
	var er := _carte_era("er")
	var mr := _carte_era("mr")
	er.erase("er03")
	_metti_guerra("er03", "inattiva")
	er = _dai_famiglie(er, [], 3)
	_mescola(er)
	er = _dai_mani(er)
	_mescola(mr)
	var fondo := mr.slice(0, 6)
	for i in 6:
		fondo.append(er.pop_back())
	fondo.append("lr14")
	_mescola(fondo)
	# il mazzo si pesca dalla fine: il fondo va all'inizio dell'array
	S.mazzo = fondo + er

func _prepara_mezzo() -> void:
	var er := _carte_era("er")
	var mr := _carte_era("mr")
	var lr := _carte_era("lr")
	var fam_er := er.filter(func(k): return C[k].t == "fam")
	mr = _dai_famiglie(mr, fam_er, 4)
	mr.append_array(er.filter(func(k): return C[k].t == "conc"))
	var altre := er.filter(func(k): return C[k].t in ["intr", "legge"])
	_mescola(altre)
	mr.append_array(altre.slice(0, 6))
	_mescola(mr)
	mr = _dai_mani(mr)
	_mescola(lr)
	var fondo := lr.slice(0, 6)
	for i in 6:
		fondo.append(mr.pop_back())
	fondo.append("lr14")
	_mescola(fondo)
	S.mazzo = fondo + mr
	_legioni(6)
	_province_iniziali(["p14", "p11", "p13", "p09", "p10", "p06"], false)

func _prepara_tarda() -> void:
	var er := _carte_era("er")
	var mr := _carte_era("mr")
	var lr := _carte_era("lr")
	lr.append_array(["mr08", "mr13"])
	for k in mr:
		if C[k].t == "legge" and not C[k].k in ["servilia", "acilia"]:
			S.leggi.append(C[k].k)
	var fam := er.filter(func(k): return C[k].t == "fam") + mr.filter(func(k): return C[k].t == "fam")
	lr = _dai_famiglie(lr, fam, 5)
	lr.append_array(er.filter(func(k): return C[k].t == "conc"))
	var altre := er.filter(func(k): return C[k].t == "intr") + mr.filter(func(k): return C[k].t in ["intr", "conc"])
	_mescola(altre)
	lr.append_array(altre.slice(0, 6))
	_mescola(lr)
	lr = _dai_mani(lr)
	var fondo := []
	for i in 10:
		fondo.append(lr.pop_back())
	fondo.append("lr14")
	_mescola(fondo)
	S.mazzo = fondo + lr
	_legioni(8)
	_province_iniziali(["p14", "p11", "p13", "p09", "p10", "p06"], true)
	_province_iniziali(["p07", "p04", "p12", "p01", "p02"], false, true)

## Scenario esteso (3.04): si prepara il primo mazzo come nel suo scenario, gli altri si mettono sotto;
## la Fine dell'era va fra le ultime 10 carte della Repubblica Tarda
func _prepara_estesa(da_antica: bool) -> void:
	var er := _carte_era("er")
	var mr := _carte_era("mr")
	var lr := _carte_era("lr")
	lr.erase("lr14")
	_mescola(lr)
	var fondo: Array = lr.slice(0, 10)
	fondo.append("lr14")
	_mescola(fondo)
	var sopra_lr: Array = lr.slice(10)
	if da_antica:
		er.erase("er03")
		_metti_guerra("er03", "inattiva")
		er = _dai_famiglie(er, [], 3)
		_mescola(er)
		er = _dai_mani(er)
		_mescola(mr)
		S.mazzo = fondo + sopra_lr + mr + er
	else:
		var fam_er := er.filter(func(k): return C[k].t == "fam")
		mr = _dai_famiglie(mr, fam_er, 4)
		mr.append_array(er.filter(func(k): return C[k].t == "conc"))
		var altre := er.filter(func(k): return C[k].t in ["intr", "legge"])
		_mescola(altre)
		mr.append_array(altre.slice(0, 6))
		_mescola(mr)
		mr = _dai_mani(mr)
		S.mazzo = fondo + sopra_lr + mr
		_legioni(6)
		_province_iniziali(["p14", "p11", "p13", "p09", "p10", "p06"], false)

## Storia alternativa (3.05): i tre mazzi mescolati insieme, la Fine dell'era fra le ultime 12 carte
func _prepara_alternativa() -> void:
	var tutte := _carte_era("er") + _carte_era("mr") + _carte_era("lr")
	tutte.erase("lr14")
	tutte.erase("er03")
	_metti_guerra("er03", "inattiva")
	tutte = _dai_famiglie(tutte, [], 3)
	_mescola(tutte)
	tutte = _dai_mani(tutte)
	var fondo: Array = tutte.slice(0, 11)
	fondo.append("lr14")
	_mescola(fondo)
	S.mazzo = fondo + tutte.slice(11)

## distribuisce le famiglie (quelle del mazzo più le extra), restituisce il mazzo con le rimanenti
func _dai_famiglie(mazzo: Array, extra: Array, n: int) -> Array:
	var fam: Array = mazzo.filter(func(k): return C[k].t == "fam") + extra
	var resto: Array = mazzo.filter(func(k): return C[k].t != "fam")
	_mescola(fam)
	var piu := {"Conservatori": 2, "Populisti": 1}
	for i in S.f.size():
		var q: int = n + int(piu.get(S.f[i].neutrale, 0))
		for j in q:
			if fam.is_empty():
				break
			var k: String = _crea_senatore(fam.pop_back())
			S.sen[k].f = i
			S.sen[k].dove = "roma"
	resto.append_array(fam)
	return resto
## tre carte fazione a testa: le carte del Foro si scartano e si rimescolano
func _dai_mani(mazzo: Array) -> Array:
	var via := []
	for i in S.f.size():
		while S.f[i].mano.size() < 3 and not mazzo.is_empty():
			var k: String = mazzo.pop_back()
			if carta_fazione(k):
				S.f[i].mano.append(k)
			else:
				via.append(k)
	mazzo.append_array(via)
	_mescola(mazzo)
	return mazzo
func _legioni(n: int) -> void:
	for i in S.leg.size():
		S.leg[i].loc = "roma" if i < n else "pool"
## una provincia a testa, governata da un senatore della fazione per 1-3 turni; le altre nel Foro
func _province_iniziali(L: Array, svil: bool, salta_uno := false) -> void:
	var P := L.duplicate()
	_mescola(P)
	var ordine := range(S.f.size())
	_mescola(ordine)
	if salta_uno and S.f.size() >= 6:
		ordine.pop_back()
	for p in P:
		S.prov[p] = {"svil": svil, "gov": "", "term": 0}
	for i in ordine:
		if P.is_empty():
			break
		var p: String = P.pop_back()
		var liberi: Array = vivi(i).filter(func(k): return S.sen[k].dove == "roma")
		if liberi.is_empty():
			S.foro_prov.append(p)
			continue
		liberi.sort_custom(func(a, b): return S.sen[a].inf < S.sen[b].inf)
		var k: String = liberi[0]
		S.prov[p].gov = k
		S.prov[p].term = rng.randi_range(1, 3)
		S.sen[k].dove = "via"
	for p in P:
		S.foro_prov.append(p)

func _console_provvisorio() -> void:
	var gettoni := _gettoni()
	_mescola(gettoni)
	for g in gettoni:
		var s := _sen_con_numero(g)
		if s != "" and S.sen[s].dove == "roma":
			S.sen[s].uff = "console_roma"
			S.sen[s].exc = true
			S.sen[s].inf += 5
			nota("%s diventa Console di Roma provvisorio" % nome(s), "ufficio")
			break

func carta_fazione(k: String) -> bool:
	return C[k].t in ["sta", "conc", "intr", "legge"] or k == "lr13"
func _gettoni() -> Array:
	var g := []
	for i in range(1, 31):
		g.append(i)
	g.append_array([0, 0, 0, 0, -2, -2])
	return g
func _mescola(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
func _sen_con_numero(n: int) -> String:
	var L := []
	for k in S.sen:
		var s: Dictionary = S.sen[k]
		if s.num == n and s.f >= 0 and s.dove != "morto":
			L.append(k)
	if L.is_empty():
		return ""
	return L[rng.randi_range(0, L.size() - 1)]

# ================================================================ consultazioni dello stato
func vivi(f := -99) -> Array:
	var L := []
	for k in S.sen:
		var s: Dictionary = S.sen[k]
		if s.dove in ["morto", "foro", "curia", "mazzo"]:
			continue
		if f == -99 or s.f == f:
			L.append(k)
	return L
func in_roma(f := -99) -> Array:
	return vivi(f).filter(func(k): return S.sen[k].dove == "roma" and not S.sen[k].rib)
func voti(k: String) -> int:
	var s: Dictionary = S.sen[k]
	return s.ora + s.cav if s.dove == "roma" else 0
func voti_f(f: int) -> int:
	var t := 0
	for k in in_roma(f):
		t += voti(k)
	return t
func influenza_f(f: int) -> int:
	var t := 0
	for k in vivi(f):
		if not S.sen[k].rib and not S.sen[k].prig:
			t += S.sen[k].inf
	return t
func ufficio(u: String) -> String:
	for k in vivi():
		if S.sen[k].uff == u:
			return k
	return ""
func hrao(escludi := []) -> String:
	for u in UFFICI:
		var k := ufficio(u)
		if k != "" and S.sen[k].dove == "roma" and not escludi.has(k):
			return k
	var best := ""
	for k in in_roma():
		if escludi.has(k):
			continue
		if best == "" or _piu_alto(k, best):
			best = k
	return best
func _piu_alto(a: String, b: String) -> bool:
	var x: Dictionary = S.sen[a]
	var y: Dictionary = S.sen[b]
	if x.inf != y.inf:
		return x.inf > y.inf
	if x.ora != y.ora:
		return x.ora > y.ora
	return x.num < y.num
func f_hrao() -> int:
	var k := hrao()
	return S.sen[k].f if k != "" else 0
## ordine di gioco: dall'HRAO in senso orario
func giro(da := -1) -> Array:
	if da < 0:
		da = f_hrao()
	var L := []
	for i in S.f.size():
		L.append((da + i) % S.f.size())
	return L
func capo_f(f: int) -> String:
	var k: String = S.f[f].capo
	if k != "" and S.sen.has(k) and S.sen[k].f == f and S.sen[k].dove != "morto":
		return k
	return ""
func dell_era(k: String) -> String:
	return C[k].get("era", "er")

# ---------------------------------------------------------------- guerre
func _metti_guerra(cid: String, stato: String) -> void:
	S.guerre[cid] = {"stato": stato, "vn": false, "capi": [], "nuova": true}
	S.ordine_guerre.append(cid)
func guerre(stati := ["attiva", "nonpers"]) -> Array:
	return S.ordine_guerre.filter(func(c): return S.guerre.has(c) and stati.has(S.guerre[c].stato))
func attive() -> Array:
	return guerre(["attiva", "nonpers"])
func n_attive() -> int:
	var n := attive().size()
	if S.ribelle != "":
		n += 1
	return n
func molt(cid: String) -> int:
	var sr: String = C[cid].serie
	var n := 0
	for c in attive():
		if C[c].serie == sr:
			n += 1
	if S.guerre[cid].stato in ["attiva", "nonpers"]:
		return maxi(n, 1)
	return 1
func forza_terra(cid: String) -> int:
	var g: Dictionary = S.guerre[cid]
	var f: int = int(C[cid].land) * molt(cid)
	for c in g.capi:
		f += int(C[c].f)
	for a in g.get("alleate", []):
		f += int(a.forza)
	if g.get("meta", false):
		f = f / 2
	return f
func forza_mare(cid: String) -> int:
	var g: Dictionary = S.guerre[cid]
	if g.vn or int(C[cid].nav) == 0:
		return 0
	var f: int = int(C[cid].nav) * molt(cid)
	for c in g.capi:
		f += int(C[c].f)
	return f
func appoggio(cid: String) -> int:
	return int(C[cid].fs)
func siccita() -> int:
	var n: int = int(S.eventi.get("siccita", 0))
	for c in S.ordine_guerre:
		if S.guerre.has(c) and C[c].sic and S.guerre[c].stato != "imminente":
			if S.guerre[c].stato != "inattiva" or true:
				n += 1
	return n
## una guerra è "matching" con le altre della stessa serie: si combatte prima la più vecchia
func guerra_attaccabile(cid: String, gia := []) -> bool:
	var sr: String = C[cid].serie
	for c in attive():
		if c != cid and C[c].serie == sr and int(C[c].num) < int(C[cid].num) and not gia.has(c):
			if S.guerre[cid].stato in ["attiva", "nonpers"]:
				return false
	return true

# ---------------------------------------------------------------- legioni e flotte
func leg_a(loc: String) -> Array:
	return S.leg.filter(func(l): return l.loc == loc)
func flo_a(loc: String) -> Array:
	return S.flo.filter(func(l): return l.loc == loc)
func n_leg(loc: String) -> int:
	return leg_a(loc).size()
func n_flo(loc: String) -> int:
	return flo_a(loc).size()
func forza_leg(loc: String) -> int:
	var t := 0
	for l in leg_a(loc):
		t += 2 if l.vet else 1
	return t
func costo_unita() -> int:
	return 10 + 10 * int(S.carenza)
func esistenti_leg() -> int:
	return S.leg.filter(func(l): return l.loc != "pool" and l.loc != "banca").size()
func esistenti_flo() -> int:
	return S.flo.filter(func(l): return l.loc != "pool").size()
func mil_comandante(k: String) -> int:
	var s: Dictionary = S.sen[k]
	var m: int = s.mil
	if s.uff == "dittatore":
		var mh := ufficio("magister")
		if mh != "" and not S.sen[mh].prig:
			m += S.sen[mh].mil
	if S.get("cleopatra", "") == k and S.guerre.has("lr07"):
		m += 3
	return m
## forza di un esercito romano: legioni (veterane doppie) + MIL del comandante, che non supera le legioni
func forza_attacco(k: String, mare: bool) -> int:
	var loc := "g:" + k
	var u := n_flo(loc) if mare else forza_leg(loc)
	return u + mini(mil_comandante(k), u)

# ================================================================ la partita
func gioca() -> void:
	if S.fase == "inizio":
		await _avvio()
	var i := FASI.find(S.fase)
	if i < 0:
		i = 0
	while not S.fine:
		S.fase = FASI[i]
		S.seq += 1
		salva_punto()
		nota("%s del turno %d" % [NOMI_FASI[S.fase], S.turno], "fase")
		regia({"k": "fase", "fase": S.fase})
		match S.fase:
			"mortalita": await fase_mortalita()
			"rendite": await fase_rendite()
			"foro": await foro_obj.fase()
			"popolazione": await fase_popolazione()
			"senato": await senato_obj.fase()
			"combattimento": await fase_combattimento()
			"rivoluzione": await fase_rivoluzione()
		if S.fine:
			break
		i += 1
		if i >= FASI.size():
			i = 0
			S.turno += 1
	cambiato.emit()

var punto := ""
func salva_punto() -> void:
	var s := S.duplicate(true)
	for g in s.f:
		g.pend = null
		g.risp = null
		g.pensa = false
	punto = JSON.stringify(s)

func _avvio() -> void:
	S.turno = 1
	match scenario():
		"mezzo": nota("Inizia la Repubblica di Mezzo (dal 146 a.C.): sei legioni e le prime province", "fase")
		"tarda": nota("Inizia la Repubblica Tarda (dall'88 a.C.): otto legioni, undici province e le leggi della Repubblica di Mezzo già in vigore", "fase")
		"estesa": nota("Inizia la partita lunga: dalla Repubblica Antica alla Tarda, i mazzi si susseguono", "fase")
		"estesa_mezzo": nota("Inizia la partita lunga dalla Repubblica di Mezzo alla Tarda", "fase")
		"alternativa": nota("Storia alternativa: i tre mazzi sono mescolati insieme, l'era avanza al turno 8 e al turno 16", "fase")
		_: nota("Inizia la Repubblica Antica: 1ª Guerra Punica tra le guerre inattive", "fase")
	for f in giro():
		await scegli_capo(f, true)
	for f in giro():
		await gioca_carte(f, "inizio")
	S.fase = "mortalita"

func scegli_capo(f: int, primo := false) -> void:
	var L := vivi(f)
	if L.is_empty():
		return
	var o := []
	for k in L:
		var s: Dictionary = S.sen[k]
		o.append({"t": s.n, "d": "INF %d  ORA %d  MIL %d" % [s.inf, s.ora, s.mil], "c": s.carta, "v": k, "sen": k})
	var k: String = await scegli(f, "capo", "Scegli il capo della tua fazione" if primo else "Nuovo capo della fazione", "Il capo prende 3 talenti a turno invece di 1 e non può essere convinto a cambiare fazione.", o)
	if k != S.f[f].capo:
		S.f[f].capo = k
		nota("%s guida i %s" % [nome(k), nome_f(f)])

# ---------------------------------------------------------------- statisti e concessioni (inizio e Rivoluzione)
func statista_giocabile(f: int, cid: String) -> bool:
	var id := str(C[cid].id)
	var num := id.to_int()
	for k in S.sen:
		var s: Dictionary = S.sen[k]
		if s.dove == "morto":
			continue
		if s.sta != "" and s.sta != cid and str(C[s.sta].id).to_int() == num and not (num in [25, 29]):
			return false
		if s.sta == "" and s.fam != "" and s.num == num and s.f >= 0 and s.f != f and s.dove != "foro":
			if not (num in [25, 29] and _fratello_in_gioco(cid)):
				return false
	return true
func _fratello_in_gioco(cid: String) -> bool:
	for k in S.sen:
		if S.sen[k].sta != "" and S.sen[k].sta != cid and str(C[S.sen[k].sta].id).to_int() == str(C[cid].id).to_int() and S.sen[k].dove != "morto":
			return true
	return false
func gioca_statista(f: int, cid: String) -> void:
	S.f[f].mano.erase(cid)
	var num := str(C[cid].id).to_int()
	var fam_k := ""
	for k in S.sen:
		var s: Dictionary = S.sen[k]
		if s.sta == "" and s.fam != "" and s.num == num and s.dove != "morto" and (s.f == f or s.dove == "foro"):
			fam_k = k
	var c: Dictionary = C[cid]
	if fam_k != "":
		var s: Dictionary = S.sen[fam_k]
		var nuovo := {"n": c.n, "id": str(c.id), "sta": cid, "carta": cid, "mil": int(c.mil), "ora": int(c.ora), "lea": int(c.lea), "inf": maxi(int(c.inf), s.inf), "pop": maxi(int(c.get("pop", 0)), s.pop)}
		s.merge(nuovo, true)
		s.f = f
		if s.dove == "foro":
			s.dove = "roma"
			S.foro_sen.erase(fam_k)
		nota("%s entra in gioco sopra la famiglia %s" % [c.n, C[s.fam].n], "statista")
	else:
		var k := _crea_senatore(cid)
		S.sen[k].f = f
		S.sen[k].dove = "roma"
		S.sen[k].fam = ""
		nota("%s entra in gioco con i %s" % [c.n, nome_f(f)], "statista")

func gioca_carte(f: int, quando: String) -> void:
	var giri := 0
	while giri < 12:
		giri += 1
		var o := []
		for cid in S.f[f].mano:
			var c: Dictionary = C[cid]
			if quando != "senato" and c.t == "sta" and statista_giocabile(f, cid):
				o.append({"t": "Gioca " + c.n, "d": "Statista: entra nella tua fazione", "c": cid, "v": ["sta", cid]})
			elif quando != "senato" and c.t == "conc" and not (c.get("x", "") == "agrario" and S.agrarie.is_empty()):
				for k in vivi(f):
					if not S.sen[k].rib:
						o.append({"t": "%s a %s" % [c.n, nome(k)], "d": "Concessione: %s" % ("rende %d talenti a turno" % c.r if c.r > 0 else "rende quando si arruola"), "c": cid, "v": ["conc", cid, k], "sen": k})
			elif quando == "senato" and c.t == "legge" and legge_giocabile(cid):
				o.append({"t": "Promulga: " + c.n, "d": "Legge: cambia le regole da subito", "c": cid, "v": ["legge", cid]})
				if c.k == "servilia" and "acilia" in S.leggi:
					o.append({"t": "Scarta la Legge Servilia per abrogare la Legge Acilia", "c": cid, "v": ["abroga_acilia", cid]})
			elif quando != "rivoluzione" and c.t == "intr" and c.k == "traffico":
				for g in S.f.size():
					if g != f and not S.f[g].mano.is_empty():
						o.append({"t": "Traffico di influenze sui %s" % nome_f(g), "d": "Peschi a caso una delle loro %d carte" % S.f[g].mano.size(), "c": cid, "v": ["traffico", cid, g]})
			elif false:
				pass
			elif quando == "rendite" and c.t == "intr" and c.k == "guardia_palese":
				for k in in_roma(f):
					if not S.sen[k].get("guardia", false) and S.sen[k].tes >= 1:
						o.append({"t": "Guardia del corpo palese a %s" % nome(k), "d": "1 talento e 1 Popolarità a turno, -2 agli assassinii contro di lui", "c": cid, "v": ["guardia", cid, k], "sen": k})
		if avanzate():
			for k in vivi(f):
				var sk: Dictionary = S.sen[k]
				var vet: int = S.leg.filter(func(l): return l.vet and l.fed == k and l.loc == "g:" + k).size()
				if quando == "rivoluzione" and vet > 0 and int(sk.get("vinto", -1)) == S.turno and not sk.rib:
					o.append({"t": "%s scioglie %d legioni veterane" % [nome(k), vet], "d": "+1 Oratoria e +1 Influenza ciascuna; si possono richiamare da console o dittatore", "c": sk.carta, "v": ["sciogli", k], "sen": k})
				var sciolte: int = S.leg.filter(func(l): return l.fed == k and l.loc == "banca").size()
				if quando == "senato" and sciolte > 0 and sk.uff in ["console_roma", "console_campo", "dittatore"] and sk.dove == "roma":
					o.append({"t": "%s richiama %d legioni veterane" % [nome(k), sciolte], "d": "10 talenti l'una dal suo tesoro o dalla cassa; -1 Oratoria e -1 Influenza ciascuna", "c": sk.carta, "v": ["richiama_vet", k], "sen": k})
		if o.is_empty():
			return
		o.append({"t": "Basta così", "v": ["fine"]})
		var tit := {"senato": "Leggi e intrighi", "rendite": "Carte da giocare", "inizio": "Statisti e concessioni", "rivoluzione": "Statisti e concessioni"}.get(quando, "Carte")
		var v: Array = await scegli(f, "carte", tit, "Puoi giocare ora alcune carte dalla tua mano.", o)
		match v[0]:
			"fine":
				return
			"sta":
				gioca_statista(f, v[1])
			"conc":
				S.f[f].mano.erase(v[1])
				S.sen[v[2]].conc.append(v[1])
				nota("%s riceve la concessione %s" % [nome(v[2]), C[v[1]].n], "concessione")
			"legge":
				if avanzate():
					await proponi_legge(f, v[1])
				else:
					await promulga(f, v[1])
			"abroga_acilia":
				S.f[f].mano.erase(v[1])
				S.scarti.append(v[1])
				S.leggi.erase("acilia")
				nota("I %s scartano la Legge Servilia: la Legge Acilia è abrogata" % nome_f(f), "legge")
			"traffico":
				S.f[f].mano.erase(v[1])
				S.scarti.append(v[1])
				var g: int = v[2]
				if not S.f[g].mano.is_empty():
					var x: String = S.f[g].mano[rng.randi_range(0, S.f[g].mano.size() - 1)]
					S.f[g].mano.erase(x)
					S.f[f].mano.append(x)
					nota("I %s rubano una carta ai %s con il Traffico di influenze" % [nome_f(f), nome_f(g)], "carta")
					IA.ricorda(self, g, f, -3)
			"sciogli":
				var k: String = v[1]
				var n := 0
				for l in S.leg:
					if l.vet and l.fed == k and l.loc == "g:" + k:
						l.loc = "banca"
						n += 1
				S.sen[k].ora += n
				S.sen[k].inf += n
				nota("%s scioglie %d legioni veterane: +%d Oratoria e Influenza" % [nome(k), n, n], "esercito")
			"richiama_vet":
				var k: String = v[1]
				var L: Array = S.leg.filter(func(l): return l.fed == k and l.loc == "banca")
				var paga: int = await numero(f, "richiama_vet_n", "Quante legioni richiami?", "10 talenti l'una (%s ha %d talenti, la cassa %d)." % [nome(k), S.sen[k].tes, S.f[f].tesoro], 0, L.size(), {"sen": k})
				var fatte := 0
				for l in L:
					if fatte >= paga:
						break
					var da_sen: int = mini(10, S.sen[k].tes)
					if da_sen + S.f[f].tesoro < 10:
						break
					S.sen[k].tes -= da_sen
					S.f[f].tesoro -= 10 - da_sen
					l.loc = "roma"
					fatte += 1
				S.sen[k].ora = maxi(1, S.sen[k].ora - fatte)
				S.sen[k].inf = maxi(0, S.sen[k].inf - fatte)
				if fatte > 0:
					nota("%s richiama %d legioni veterane fedeli a lui" % [nome(k), fatte], "esercito")
			"guardia":
				S.f[f].mano.erase(v[1])
				S.scarti.append(v[1])
				S.sen[v[2]].guardia = true
				nota("%s assolda una guardia del corpo" % nome(v[2]), "carta")

## Regola avanzata 2.06: la legge va votata, con un promotore (+3 Influenza) e un co-promotore (+1)
func proponi_legge(f: int, cid: String) -> void:
	var L: Array = in_roma(f)
	if L.size() < 2:
		L = in_roma().filter(func(k): return S.sen[k].f >= 0)
	if L.size() < 2:
		return
	var o := []
	for k in L:
		o.append({"t": nome(k), "d": "%s · ORA %d" % [nome_f(S.sen[k].f), S.sen[k].ora], "c": S.sen[k].carta, "v": k, "sen": k})
	var sel: Array = await chiedi(f, {"q": "promotori_legge", "k": "multi", "t": "Promotori della %s" % C[cid].n, "s": "Il primo scelto è il promotore (+3 Influenza se passa), il secondo il co-promotore (+1).", "o": o, "min": 2, "max": 2, "carta": cid})
	if sel.size() < 2:
		return
	var a: String = o[int(sel[0])].v
	var b: String = o[int(sel[1])].v
	for x in [a, b]:
		if S.sen[x].f != f and not await si_no(S.sen[x].f, "promotore_ok", "%s promuove la %s?" % [nome(x), C[cid].n], "I %s chiedono al tuo senatore di promuovere una legge." % nome_f(f), {"sen": x}):
			nota("%s rifiuta di promuovere la legge" % nome(x))
			return
	S.f[f].mano.erase(cid)
	if await senato_obj.vota({"tipo": "legge", "t": "%s (promotori %s e %s)" % [C[cid].n, nome(a), nome(b)], "legge": cid, "vetabile": false, "firma": "legge|" + cid}, f, true):
		S.f[f].mano.append(cid)
		await promulga(f, cid)
		if S.sen.has(a): S.sen[a].inf += 3
		if S.sen.has(b): S.sen[b].inf += 1
		nota("%s +3 e %s +1 Influenza per la legge" % [nome(a), nome(b)])
	else:
		nota("La %s è respinta ed esce dal gioco" % C[cid].n, "legge")

## una legge si può promulgare se le sue condizioni sono vere
func legge_giocabile(cid: String) -> bool:
	match C[cid].k:
		"acilia": return "calpurnia" in S.leggi
		"tradizione":
			var t := 0
			for c in attive():
				t += forza_terra(c)
			return t >= 15
		"gabinia":
			for c in guerre(["attiva", "nonpers", "inattiva", "imminente"]):
				if C[c].serie in ["cilicia", "illirica", "pirati"]:
					return true
			return false
		"giulia", "plauzia":
			return S.guerre.has("lr40")
	return true
func promulga(f: int, cid: String) -> void:
	var c: Dictionary = C[cid]
	S.f[f].mano.erase(cid)
	nota("I %s promulgano la %s" % [nome_f(f), c.n], "legge")
	match c.k:
		"servilia":
			S.servilia = f
		"giulia":
			S.carenza = 0
			S.noreclute = false
			S.disordini = maxi(0, S.disordini - 3)
			for k in vivi(f):
				var x: int = d6()
				S.sen[k].inf = maxi(0, S.sen[k].inf - x)
			nota("Cittadinanza alle colonie latine: disordini -3; i senatori dei %s perdono Influenza" % nome_f(f))
		"plauzia":
			if S.guerre.has("lr40"):
				S.guerre.lr40.meta = true
			S.disordini = maxi(0, S.disordini - 2)
			for k in vivi(f):
				S.sen[k].pop = maxi(-9, S.sen[k].pop - 1)
			nota("Cittadinanza a chi la chiede: la Guerra Sociale è dimezzata, disordini -2")
	if not c.k in ["giulia", "plauzia"]:
		S.leggi.append(c.k)
	S.scarti.append(cid)

# ---------------------------------------------------------------- morte
func estrai_gettoni(n: int) -> Array:
	var sacco := _gettoni()
	_mescola(sacco)
	var usciti := []
	var da := n
	while da > 0 and not sacco.is_empty():
		var g: int = sacco.pop_back()
		if g == -2:
			sacco.append(-2)
			_mescola(sacco)
			da += 1
		elif g > 0:
			usciti.append(g)
		da -= 1
	return usciti
func morte(k: String, motivo: String) -> void:
	var s: Dictionary = S.sen[k]
	if s.dove == "morto":
		return
	var f: int = s.f
	nota("Muore %s (%s)" % [s.n, motivo], "morte")
	regia({"k": "morte", "sen": k, "motivo": motivo})
	if S.ribelle == k:
		await ribellione_fallita()
	if S.cfl == k:
		S.cfl = ""
	if S.get("pontefice", "") == k:
		S.pontefice = ""
	for c in s.conc:
		S.foro_conc.append(c)
	s.conc = []
	for p in S.prov:
		if S.prov[p].gov == k:
			_libera_provincia(p)
	if s.cmd != "":
		for l in S.leg:
			if l.loc == "g:" + k:
				l.loc = "w:" + s.cmd
		for l in S.flo:
			if l.loc == "g:" + k:
				l.loc = "w:" + s.cmd
		s.cmd = ""
	for l in S.leg:
		if l.fed == k:
			l.fed = ""
			if l.loc == "banca":
				# le legioni sciolte tornano disponibili e perdono l'esperienza
				l.loc = "pool"
				l.vet = false
	var era_capo: bool = f >= 0 and S.f[f].capo == k
	if s.uff == "magister":
		pass
	s.uff = ""
	if s.sta != "":
		# lo statista esce per sempre; la famiglia sotto di lui subisce la morte normale
		s.dove = "morto"
		if s.fam != "":
			var nk: String = s.fam
			var nuovo: String = k + "_" + str(S.seq) + str(rng.randi())
			S.sen[nuovo] = _scheda_famiglia(s.fam, nuovo)
			if era_capo:
				S.sen[nuovo].f = f
				S.sen[nuovo].dove = "roma"
				S.f[f].capo = nuovo
			else:
				S.sen[nuovo].dove = "curia"
				S.curia_sen.append(nuovo)
		elif era_capo:
			S.f[f].capo = ""
		return
	# famiglia: se era capo resta nella fazione (il nuovo capofamiglia), altrimenti va in fondo alla Curia
	var base: Dictionary = _scheda_famiglia(s.fam, k)
	if era_capo:
		base.f = f
		base.dove = "roma"
	else:
		base.f = -1
		base.dove = "curia"
		S.curia_sen.push_front(k)
	S.sen[k] = base
func _scheda_famiglia(cid: String, k: String) -> Dictionary:
	var c: Dictionary = C[cid]
	return {"k": k, "n": c.n, "id": str(c.id), "num": int(c.id), "carta": cid, "fam": cid, "sta": "", "mil": int(c.mil), "ora": int(c.ora), "lea": int(c.lea), "inf": int(c.inf), "pop": 0, "cav": 0, "tes": 0,
		"f": -1, "dove": "curia", "uff": "", "exc": false, "corr": false, "magg": false, "conc": [], "cmd": "", "rib": false, "prig": false, "corrotte": []}
func _libera_provincia(p: String) -> void:
	S.prov[p].gov = ""
	S.prov[p].term = 0
	if not S.foro_prov.has(p):
		S.foro_prov.append(p)
func uccidi_gettoni(n: int, motivo: String, filtro: Callable) -> void:
	for g in estrai_gettoni(n):
		var k := _sen_con_numero(g)
		if k != "" and filtro.call(k):
			await morte(k, motivo)

# ================================================================ I. MORTALITÀ
func fase_mortalita() -> void:
	# le guerre imminenti diventano attive (una per serie, nell'ordine)
	var viste := {}
	var imm := guerre(["imminente"])
	imm.sort_custom(func(a, b): return int(C[a].num) < int(C[b].num))
	for c in imm:
		var sr: String = C[c].serie
		if not viste.has(sr):
			viste[sr] = true
			S.guerre[c].stato = "attiva"
			nota("La %s diventa attiva" % C[c].n, "guerra")
	for c in S.guerre:
		S.guerre[c].nuova = false
	var g := estrai_gettoni(1)
	if g.is_empty():
		nota("Nessun senatore muore quest'anno")
	for n in g:
		var k := _sen_con_numero(n)
		if k == "":
			nota("Esce il numero %d: nessun senatore in gioco" % n)
		else:
			await morte(k, "morte naturale")

# ================================================================ II. RENDITE
func fase_rendite() -> void:
	S.contributi_giocatori = 0
	if avanzate():
		await Province.inizio_rendite(self)
		if S.fine:
			return
	var entr := {}
	for f in S.f.size():
		entr[f] = 0
	# rendita personale
	for k in vivi():
		var s: Dictionary = S.sen[k]
		if s.rib or s.prig or s.f < 0:
			continue
		var r: int = 3 if capo_f(s.f) == k else 1
		r += s.cav
		for c in s.conc:
			var cc: Dictionary = C[c]
			if cc.r > 0:
				var x: int = cc.r
				# grano in tempo di siccità: rendita moltiplicata ma il popolo non perdona (solo chi se lo può permettere)
				if cc.get("x", "") == "grano" and siccita() > 0 and s.pop - 1 - siccita() >= 2:
					x *= 1 + siccita()
					s.pop = maxi(s.pop - 1 - siccita(), -9)
					nota("%s specula sul grano durante la siccità" % s.n)
				r += x
				if not s.corrotte.has(c):
					s.corrotte.append(c)
		s.tes += r
		s.entr_turno = r
		entr[s.f] += r
	var pmk: String = S.get("pontefice", "")
	if avanzate() and pmk != "" and S.sen.has(pmk) and S.sen[pmk].dove != "morto" and not S.sen[pmk].rib:
		var dx: int = d6()
		S.sen[pmk].tes += dx
		nota("Il Pontefice Massimo %s raccoglie %d talenti" % [nome(pmk), dx])
	# guardie del corpo palesi: 1 talento e 1 Popolarità a turno
	for k in vivi():
		var s: Dictionary = S.sen[k]
		if s.get("guardia", false):
			if s.tes >= 1 and s.dove == "roma":
				s.tes -= 1
				s.pop = maxi(-9, s.pop - 1)
			else:
				s.guardia = false
				nota("%s congeda la guardia del corpo" % s.n)
	for f in giro():
		await gioca_carte(f, "rendite")
	# province: spoglie e sviluppo
	var tasse := 0
	var verre: int = 3 * int(S.eventi.get("verre", 0)) + (2 if int(S.eventi.get("verre", 0)) >= 2 else 0)
	for p in S.prov.keys():
		var pr: Dictionary = S.prov[p]
		if pr.gov == "":
			continue
		var gv: Dictionary = S.sen[pr.gov]
		if gv.rib:
			continue
		if avanzate() and Province.ferma(self, p):
			if Province.attaccata(self, p):
				nota("La %s non rende: è sotto attacco" % C[p].n)
			continue
		var cp: Dictionary = C[p]
		var tab: Array = cp.d if pr.svil else cp.u
		if gv.f >= 0:
			var prendi: bool = await si_no(gv.f, "spoglie", "Spoglie della provincia: %s" % cp.n, "%s può prendere le spoglie di %s (%s). Chi le prende diventa corrotto e può essere processato." % [gv.n, cp.n, _espr(tab[0])], {"sen": pr.gov, "prov": p})
			if prendi:
				var x: int = _tira(tab[0]) - presagi() - verre
				gv.corr = true
				if x >= 0:
					gv.tes += x
					nota("%s prende %d talenti dalla %s" % [gv.n, x, cp.n])
				else:
					tasse += x
					nota("La %s rende %d: paga lo Stato" % [cp.n, x])
		if not pr.svil:
			var t: int = d6() + (0 if gv.corr else 1) - presagi()
			if t >= 6:
				pr.svil = true
				gv.inf += 3
				nota("%s sviluppa la provincia %s (+3 Influenza)" % [gv.n, cp.n], "provincia")
		tasse += _tira(tab[1]) - presagi() + verre
	S.eventi.erase("verre")
	# entrate dello Stato
	var prima: int = S.tesoro
	var entrate := 100 + tasse
	if S.eventi.has("alleati"):
		entrate += 50 if int(S.eventi.alleati) == 1 else 75
		S.eventi.erase("alleati")
	if S.eventi.has("pergamo_raccolto"):
		entrate += maxi(int(S.eventi.pergamo_raccolto), 35) if int(S.eventi.pergamo_raccolto) > 1 else 50
		S.eventi.erase("pergamo_raccolto")
	var uscite := 20 * attive().size() + (20 if S.get("ribelle_prov", "") != "" and S.ribelle != "" else 0)
	for a in S.agrarie:
		uscite += LEGGI_AGRARIE[int(a)].costo
	var unita: int = S.leg.filter(func(l): return l.loc != "pool" and l.loc != "r" and l.loc != "banca").size() + S.flo.filter(func(l): return l.loc != "pool" and l.loc != "r").size()
	uscite += 2 * unita
	S.prev_rendite = {"entrate": entrate, "uscite": uscite, "guerre": attive().size(), "unita": unita, "tasse": tasse}
	# manutenzione dei ribelli prima della redistribuzione
	if S.ribelle != "":
		await _manutenzione_ribelle()
	# redistribuzione e contributi
	for f in giro():
		await redistribuzione(f, entr[f])
	S.tesoro += entrate - uscite
	if avanzate():
		await Province.tasse_locali(self)
	S.agrarie = S.agrarie.filter(func(a): return int(a) != 1)
	nota("Stato: +%d entrate, -%d spese (guerre %d, unità %d). Tesoro %d" % [entrate, uscite, attive().size(), unita, S.tesoro], "tesoro")
	if S.tesoro < 0:
		await bancarotta()
		return
	# accordi pubblici in talenti si pagano adesso
	await Accordi.paga(self)
	# governatori che tornano
	for p in S.prov.keys():
		var pr: Dictionary = S.prov[p]
		if pr.gov != "" and not S.sen[pr.gov].rib:
			pr.term -= 1
			if pr.term <= 0:
				var gv: Dictionary = S.sen[pr.gov]
				gv.dove = "roma" if gv.f >= 0 else "foro"
				if gv.f < 0:
					S.foro_sen.append(pr.gov)
				gv.torna = S.turno
				nota("%s torna a Roma dalla %s" % [gv.n, C[p].n])
				for l in S.leg:
					if l.loc == "p:" + p:
						pass
				_libera_provincia(p)

func _espr(e: Array) -> String:
	var n: int = e[0]
	var b: int = e[1]
	var s := ("-" if n < 0 else "") + "%dd6" % absi(n)
	if b > 0:
		s += "+%d" % b
	elif b < 0:
		s += "%d" % b
	return s
func _tira(e: Array) -> int:
	var n: int = e[0]
	var x := d6(absi(n))
	return (-x if n < 0 else x) + int(e[1])

func redistribuzione(f: int, entrata: int) -> void:
	var g: Dictionary = S.f[f]
	if g.ia and solitario() and g.get("neutrale", "") != "":
		IA.redistribuisci_neutrale(self, f)
		return
	if g.ia:
		IA.redistribuisci(self, f)
		return
	var d := {"q": "tesoro", "k": "tesoro", "t": "Redistribuzione", "s": "Hai incassato %d talenti. Sposta il denaro tra i tuoi senatori e la cassa della fazione (segreta, l'unica che difende dalle persuasioni). Ogni senatore può anche donare allo Stato: 10 talenti +1 Influenza, 25 +3, 50 +7." % entrata}
	var r: Dictionary = await chiedi(f, d)
	applica_tesoro(f, r)
## r = {"tes": {k: nuovo}, "cassa": n, "dona": {k: talenti}}
func applica_tesoro(f: int, r: Dictionary) -> void:
	var L := vivi(f).filter(func(k): return not S.sen[k].rib and not S.sen[k].prig)
	var tot: int = S.f[f].tesoro
	for k in L:
		tot += S.sen[k].tes
	var nuovo: Dictionary = r.get("tes", {})
	var somma := 0
	for k in L:
		somma += maxi(0, int(nuovo.get(k, S.sen[k].tes)))
	var cassa: int = int(r.get("cassa", S.f[f].tesoro))
	if somma + cassa != tot or cassa < 0:
		return
	for k in L:
		S.sen[k].tes = maxi(0, int(nuovo.get(k, S.sen[k].tes)))
	S.f[f].tesoro = cassa
	var dona: Dictionary = r.get("dona", {})
	for k in dona:
		if L.has(k):
			contributo(k, int(dona[k]))
			if not S.f[f].ia:
				S.contributi_giocatori = maxi(int(S.get("contributi_giocatori", 0)), int(dona[k]))
func contributo(k: String, t: int) -> void:
	var s: Dictionary = S.sen[k]
	t = mini(t, s.tes)
	if t < 10:
		return
	s.tes -= t
	S.tesoro += t
	var gain := 7 if t >= 50 else (3 if t >= 25 else 1)
	s.inf += gain
	nota("%s dona %d talenti allo Stato (+%d Influenza)" % [s.n, t, gain], "dono")

func bancarotta() -> void:
	if S.ribelle != "":
		await fine_ribelle("Lo Stato è in bancarotta mentre %s marcia su Roma" % nome(S.ribelle))
	else:
		fine_partita(-1, "Lo Stato è in bancarotta: Roma cade e tutti perdono.")

# ================================================================ IV. POPOLAZIONE
func fase_popolazione() -> void:
	var np := guerre(["nonpers"]).size()
	if S.get("ribelle_prov", "") != "" and S.ribelle != "" and not S.get("ribelle_attaccato", false):
		np += 1
	S.ribelle_attaccato = false
	var sc := siccita()
	if np + sc > 0:
		S.disordini += np + sc
		nota("Disordini +%d (%d guerre non combattute, %d siccità): ora %d" % [np + sc, np, sc, S.disordini], "disordini")
	var k := hrao()
	var pop: int = S.sen[k].pop if k != "" else 0
	var t := dadi(3)
	S.dado = t
	var r: int = t[0] + t[1] + t[2] - S.disordini + pop - presagi()
	regia({"k": "discorso", "sen": k})
	nota("Discorso sullo stato della Repubblica di %s: %d (3d6 %d - disordini %d + popolarità %d)" % [nome(k), r, t[0] + t[1] + t[2], S.disordini, pop], "discorso")
	S.noreclute = false
	if r < 0:
		if S.ribelle != "":
			await fine_ribelle("Il popolo si ribella mentre %s marcia su Roma" % nome(S.ribelle))
		else:
			fine_partita(-1, "Il popolo si ribella al Senato: tutti perdono.")
		return
	var mod := 0
	var ms := false
	var nr := false
	var mob := false
	if r >= 18: mod = -3
	elif r == 17: mod = -2
	elif r == 16: mod = -1
	elif r >= 11: mod = 0
	elif r == 10: mod = 1
	elif r == 9: mod = 2
	elif r == 8: mod = 3
	elif r == 7: mod = 3; ms = true
	elif r == 6: mod = 4
	elif r == 5: mod = 4; ms = true
	elif r == 4: mod = 5
	elif r == 3: mod = 5; ms = true
	elif r == 2: mod = 5; nr = true
	elif r == 1: mod = 5; nr = true; mob = true
	else: mod = 6; nr = true; mob = true
	S.disordini = maxi(0, S.disordini + mod)
	nota("Disordini %s%d: ora %d" % ["+" if mod >= 0 else "", mod, S.disordini], "disordini")
	if ms:
		S.carenza += 1
		nota("Carenza di uomini: arruolare costa %d talenti" % costo_unita(), "evento")
	if nr:
		S.noreclute = true
		nota("Niente reclutamento per questo turno", "evento")
	if mob:
		nota("La folla assalta il Senato!", "evento")
		await uccidi_gettoni(6, "uccisione della folla", func(x): return S.sen[x].dove == "roma")

# ================================================================ VI. COMBATTIMENTO
func fase_combattimento() -> void:
	S.mod_combattimento = []
	var usati := {}        # numeri D/S già applicati per guerra in questo turno
	var combattute := {}
	var ordine: Array = S.get("ordine_invii", [])
	# guerra civile prima di tutto se c'è un ribelle
	if S.ribelle != "":
		await Combattimento.civile(self)
		if S.fine:
			return
	# Legge Gabinia: i comandanti arruolano a proprie spese
	if "gabinia" in S.leggi:
		for k in vivi():
			var s: Dictionary = S.sen[k]
			if s.dove != "campo" or s.rib or s.f < 0 or not S.guerre.has(s.cmd):
				continue
			var cu := costo_unita()
			var libere: Array = S.leg.filter(func(l): return l.loc == "pool")
			var mx: int = mini(int(s.tes / cu), libere.size())
			if mx <= 0 or S.noreclute:
				continue
			var n: int = await numero(s.f, "gabinia", "Legge Gabinia: arruoli a tue spese?", "%s può arruolare legioni per la %s pagando %d talenti l'una dal suo tesoro (%d)." % [s.n, C[s.cmd].n, cu, s.tes], 0, mx, {"sen": k})
			for i in n:
				libere[i].loc = "g:" + k
			s.tes -= n * cu
			if n > 0:
				nota("%s arruola %d legioni a sue spese (Legge Gabinia)" % [s.n, n], "esercito")
	var fatti := []
	for k in ordine:
		if not S.sen.has(k) or S.sen[k].dove != "campo" or fatti.has(k):
			continue
		var cid: String = S.sen[k].cmd
		for k2 in ordine:
			if S.sen.has(k2) and S.sen[k2].dove == "campo" and S.sen[k2].cmd == cid and not fatti.has(k2):
				fatti.append(k2)
				if S.guerre.has(cid):
					await Combattimento.battaglia(self, k2, cid, usati, combattute)
					if S.fine:
						return
	# anche i proconsoli già sul campo combattono
	for k in vivi():
		var s: Dictionary = S.sen[k]
		if s.dove == "campo" and not fatti.has(k) and S.guerre.has(s.cmd):
			fatti.append(k)
			await Combattimento.battaglia(self, k, s.cmd, usati, combattute)
			if S.fine:
				return
	S.ordine_invii = []
	if avanzate():
		await Province.difese(self, combattute)
		if S.fine:
			return
	# guerre non combattute
	for c in attive():
		if not combattute.get(c, false):
			if S.guerre[c].stato != "nonpers":
				nota("%s: nessuno la combatte" % C[c].n, "guerra")
			S.guerre[c].stato = "nonpers"
		else:
			S.guerre[c].stato = "attiva"
	S.eventi.erase("alleatodiserta")
	S.eventi.erase("nemicodiserta")
	if n_attive() >= 4:
		fine_partita(-1, "Quattro guerre attive alla fine del combattimento: la Repubblica crolla e tutti perdono.")

# ================================================================ VII. RIVOLUZIONE
func fase_rivoluzione() -> void:
	await scambi()
	for f in giro():
		await gioca_carte(f, "rivoluzione")
	for f in giro():
		while S.f[f].mano.size() > 5:
			var o := []
			var solo_leggi: bool = S.f[f].mano.all(func(x): return C[x].t == "legge")
			for c in S.f[f].mano:
				if avanzate() and C[c].t == "legge" and not solo_leggi:
					continue
				o.append({"t": C[c].n, "c": c, "v": c})
			var c: String = await scegli(f, "scarta", "Troppe carte in mano", "Puoi tenere al massimo 5 carte: scegline una da scartare.", o)
			S.f[f].mano.erase(c)
			S.scarti.append(c)
	await Combattimento.dichiarazioni(self)
	if S.cfl != "" and not S.fine and S.sen[S.cfl].dove != "morto":
		fine_partita(S.sen[S.cfl].f, "%s è Console a vita e sopravvive: i %s vincono." % [nome(S.cfl), nome_f(S.sen[S.cfl].f)])

## Scambio di carte (1.11.2): ogni fazione può vendere una carta della mano a un'altra per talenti della sua cassa
func scambi() -> void:
	for f in giro():
		if S.f[f].mano.is_empty() or vivi(f).is_empty():
			continue
		var o := [{"t": "Nessuno scambio", "v": []}]
		for c in S.f[f].mano:
			for g in S.f.size():
				if g == f or vivi(g).is_empty():
					continue
				o.append({"t": "Offri %s ai %s" % [C[c].n, nome_f(g)], "d": "nella loro cassa: %d talenti" % S.f[g].tesoro, "c": c, "v": [c, g]})
		var v: Array = await scegli(f, "scambio", "Scambio di carte", "Puoi offrire una carta della tua mano a un'altra fazione in cambio di talenti della sua cassa.", o)
		if v.is_empty():
			continue
		var c: String = v[0]
		var g: int = v[1]
		var prezzo: int = await numero(f, "scambio_prezzo", "Quanto chiedi?", "Talenti dalla cassa dei %s per %s." % [nome_f(g), C[c].n], 0, maxi(0, int(S.f[g].tesoro)), {"carta": c, "a": g})
		var ok: bool = await si_no(g, "scambio_ok", "I %s ti offrono %s" % [nome_f(f), C[c].n], "Per %d talenti della tua cassa. Accetti?" % prezzo, {"carta": c, "da": f, "prezzo": prezzo})
		if ok and S.f[f].mano.has(c) and int(S.f[g].tesoro) >= prezzo:
			S.f[f].mano.erase(c)
			S.f[g].mano.append(c)
			S.f[g].tesoro -= prezzo
			S.f[f].tesoro += prezzo
			nota("I %s vendono una carta ai %s per %d talenti" % [nome_f(f), nome_f(g), prezzo], "carta")
			IA.ricorda(self, g, f, 1)
			IA.ricorda(self, f, g, 1)
		else:
			nota("I %s rifiutano lo scambio proposto dai %s" % [nome_f(g), nome_f(f)], "carta")
			if not S.has("scambi_no"):
				S.scambi_no = {}
			S.scambi_no["%s|%d" % [c, g]] = S.turno

# ================================================================ guerra civile e fine
func ribellione_fallita() -> void:
	var r: String = S.ribelle
	if r == "":
		return
	S.ribelle = ""
	nota("La rivolta di %s fallisce" % nome(r), "ribelle")
	var pr: String = S.get("ribelle_prov", "")
	S.ribelle_prov = ""
	S.ribelle_eser = 0
	if pr != "":
		foro_obj.crea_provincia(pr)
		if S.prov.has(pr):
			S.prov[pr].svil = bool(C[pr].sempre)
		nota("La provincia %s torna nel Foro, non sviluppata" % C[pr].n, "provincia")
	for l in S.leg:
		if l.loc == "r":
			l.loc = "roma"
	for k in vivi():
		if S.sen[k].rib and k != r:
			await morte(k, "ribelle sconfitto")
	for k in vivi():
		if S.sen[k].dove == "campo" and S.sen[k].cmd == "ribelle":
			S.sen[k].dove = "roma"
			S.sen[k].cmd = ""
			for l in S.leg:
				if l.loc == "g:" + k:
					l.loc = "roma"
	await proscrizione()

## Proscrizione: dopo una guerra civile vinta l'HRAO può eliminare i cavalieri
func proscrizione() -> void:
	var h: String = hrao()
	if h == "" or S.sen[h].f < 0:
		return
	var f: int = S.sen[h].f
	var carta := ""
	for c in S.f[f].mano:
		if C[c].t == "intr" and C[c].k == "proscrizione":
			carta = c
	if carta == "":
		return
	var tot := 0
	for k in vivi():
		tot += S.sen[k].cav
	if tot == 0:
		return
	if not await si_no(f, "proscrizione", "Proscrizione?", "%s può eliminare tutti i %d cavalieri e incassare 1d6 talenti per ciascuno. Da allora la sua fazione non attira più cavalieri, le altre +1." % [nome(h), tot], {"carta": carta}):
		S.f[f].mano.erase(carta)
		S.scarti.append(carta)
		return
	S.f[f].mano.erase(carta)
	S.scarti.append(carta)
	var x := 0
	for k in vivi():
		for i in S.sen[k].cav:
			x += d6()
		if S.sen[k].cav > 0 and S.sen[k].f != f:
			IA.ricorda(self, S.sen[k].f, f, -2 * S.sen[k].cav)
		S.sen[k].cav = 0
	S.sen[h].tes += x
	S.proscritti = f
	nota("Proscrizione: %s elimina i cavalieri e incassa %d talenti" % [nome(h), x], "evento")
## forza del ribelle: legioni (veterane doppie) e, per un governatore, forze provinciali e forza della provincia se vi resta
func forza_ribelle() -> int:
	var r: String = S.ribelle
	var u := 0
	var leg := 0
	for l in S.leg:
		if l.loc == "r":
			u += 2 if l.vet else 1
			leg += 1
	var e: int = int(S.get("ribelle_eser", 0))
	u += e if leg > 0 else (e + 1) / 2
	var p: String = S.get("ribelle_prov", "")
	if p != "":
		u += int(C[p].fu[0] if not S.get("ribelle_svil", false) else C[p].fd[0])
	if r == "" or not S.sen.has(r):
		return u
	return u + mini(S.sen[r].mil, u)
func fine_ribelle(motivo: String) -> void:
	if S.get("ribelle_prov", "") != "":
		# un governatore che resta nella sua provincia non vince così (2.03.8)
		nota(motivo + ": ma il ribelle resta nella sua provincia", "ribelle")
		return
	var r: String = S.ribelle
	fine_partita(S.sen[r].f, motivo + ": %s prende il potere e i %s vincono." % [nome(r), nome_f(S.sen[r].f)])
func fine_partita(f: int, esito: String) -> void:
	if S.fine:
		return
	S.fine = true
	S.vincitore = f
	S.esito = esito
	nota(esito, "fine")
	finito = true
	cambiato.emit()
func fine_era() -> void:
	if S.cfl != "" and S.sen[S.cfl].dove != "morto":
		fine_partita(S.sen[S.cfl].f, "L'era finisce con %s Console a vita: vincono i %s." % [nome(S.cfl), nome_f(S.sen[S.cfl].f)])
		return
	var best := -1
	var bi := -1
	for f in S.f.size():
		var i := influenza_f(f)
		if i > bi or (i == bi and _max_inf(f) > _max_inf(best)):
			bi = i
			best = f
	fine_partita(best, "L'era finisce: la fazione più influente sono i %s con %d Influenza." % [nome_f(best), bi])
func _max_inf(f: int) -> int:
	if f < 0:
		return -1
	var m := 0
	for k in vivi(f):
		if not S.sen[k].rib and not S.sen[k].prig:
			m = maxi(m, S.sen[k].inf)
	return m
func classifica() -> Array:
	var L := range(S.f.size())
	L.sort_custom(func(a, b): return influenza_f(a) > influenza_f(b))
	return L
func _manutenzione_ribelle() -> void:
	var r: String = S.ribelle
	var s: Dictionary = S.sen[r]
	var costo := 0
	for l in S.leg:
		if l.loc == "r" and not (l.vet and l.fed != "" and S.sen.has(l.fed) and S.sen[l.fed].rib):
			costo += 2
	var cassa: int = s.tes + S.f[s.f].tesoro
	if cassa >= costo:
		var da: int = mini(s.tes, costo)
		s.tes -= da
		S.f[s.f].tesoro -= costo - da
	else:
		var tenibili: int = cassa / 2
		s.tes = 0
		S.f[s.f].tesoro = 0
		var n := 0
		for l in S.leg:
			if l.loc == "r":
				n += 1
				if n > tenibili:
					l.loc = "roma"
		nota("%s non può pagare tutte le legioni ribelli: alcune tornano al Senato" % s.n, "ribelle")

# ================================================================ per i controlli
func controlla_cfl_automatico() -> void:
	if S.cfl != "" or "riforme" in S.leggi:
		return
	var best := ""
	for k in in_roma():
		if S.sen[k].inf >= 35 and (best == "" or S.sen[k].inf > S.sen[best].inf):
			best = k
	if best != "":
		S.cfl = best
		nota("%s raggiunge 35 Influenza ed è nominato Console a vita!" % nome(best), "cfl")
