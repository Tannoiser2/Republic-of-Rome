class_name IA
extends RefCounted
## I senatori artificiali. Ogni fazione ha un carattere (onestà, avidità, prudenza, memoria dei torti)
## e valuta ogni proposta pesando il proprio tornaconto, i rancori e il pericolo che corre Roma:
## quando Roma rischia di cadere tutti cooperano di più, quando è al sicuro ognuno pensa a sé.
## Ispirata alle IA di Diplomacy e dei Principi del Rinascimento: offerte, ricatti, tradimenti di convenienza.

const CARATTERI := [
	{"nome": "leale", "onesta": .95, "avidita": .35, "prudenza": .6, "memoria": 1.0, "audacia": .3},
	{"nome": "opportunista", "onesta": .35, "avidita": .8, "prudenza": .4, "memoria": .6, "audacia": .6},
	{"nome": "vendicativo", "onesta": .7, "avidita": .5, "prudenza": .5, "memoria": 1.8, "audacia": .5},
	{"nome": "prudente", "onesta": .8, "avidita": .4, "prudenza": .9, "memoria": .8, "audacia": .15},
	{"nome": "ambizioso", "onesta": .5, "avidita": .6, "prudenza": .35, "memoria": 1.0, "audacia": .85},
	{"nome": "mercante", "onesta": .65, "avidita": .95, "prudenza": .6, "memoria": .7, "audacia": .3}]

static func carattere(i: int) -> Dictionary:
	return CARATTERI[(i * 7 + randi() % 3) % CARATTERI.size()].duplicate()

const BATTUTE := {
	"tradisce": ["Le promesse sussurrate valgono quanto il vento sul Tevere.", "Roma prima di tutto. E noi prima di Roma.", "Accordo? Non ricordo nessun accordo."],
	"vittoria": ["Il Senato ricorderà questo giorno.", "Che si prepari un trionfo!", "Le legioni hanno fatto il loro dovere."],
	"sconfitta": ["Varo, rendimi le mie legioni...", "Il nemico ha avuto fortuna, non valore."],
	"ribelle": ["Il dado è tratto.", "Roma ha bisogno di un uomo solo al comando."],
	"rancore": ["Non dimenticheremo.", "Ogni torto avrà la sua risposta."]}

static func battuta(m, f: int, tipo: String) -> void:
	if f < 0 or not m.S.f[f].ia or not BATTUTE.has(tipo):
		return
	var L: Array = BATTUTE[tipo]
	m.nota("%s: «%s»" % [m.nome_f(f), L[m.rng.randi() % L.size()]], "voce")

## memoria dei torti e dei favori: chi (da) ricorda cosa ha fatto a (a)
static func ricorda(m, chi: int, a: int, delta: float) -> void:
	if chi < 0 or a < 0 or chi == a:
		return
	var k := "%d>%d" % [chi, a]
	var mem: float = m.S.f[chi].carattere.get("memoria", 1.0)
	m.S.rancori[k] = clampf(float(m.S.rancori.get(k, 0.0)) + delta * mem, -30.0, 15.0)
static func rapporto(m, chi: int, a: int) -> float:
	if chi == a:
		return 20.0
	return float(m.S.rancori.get("%d>%d" % [chi, a], 0.0))
## quanto si fida (1 = si fida, 2 = vuole il doppio)
static func diffidenza(m, f: int, di: int) -> float:
	return clampf(1.2 - rapporto(m, f, di) / 15.0, .8, 3.0)

# ================================================================ valutazioni
static func pericolo(m) -> float:
	var S: Dictionary = m.S
	var p := 0.0
	p += m.n_attive() * 2.5
	for c in m.attive():
		p += maxf(0, (m.forza_terra(c) - 8) / 4.0)
	p += maxf(0, S.disordini - 3) * 1.2
	if S.tesoro < 80: p += (80 - S.tesoro) / 15.0
	if m.n_attive() >= 3: p += 6
	return p
static func capofila(m) -> int:
	var best := 0
	for f in m.S.f.size():
		if m.influenza_f(f) > m.influenza_f(best):
			best = f
	return best
static func peso_rivale(m, f: int, g: int) -> float:
	## quanto f teme g: più g è avanti, più conviene ostacolarlo
	if g < 0 or g == f:
		return 0.0
	var dif: float = m.influenza_f(g) - m.influenza_f(f)
	return clampf(1.0 + dif / 15.0, .4, 2.2) - rapporto(m, f, g) / 20.0
static func val_sen(m, k: String) -> float:
	var s: Dictionary = m.S.sen[k]
	return s.inf + s.ora * 1.5 + s.mil * .5 + s.cav

static func utilita(m, f: int, p: Dictionary) -> float:
	var S: Dictionary = m.S
	var car: Dictionary = S.f[f].carattere
	var bene = 1.0 + pericolo(m) / 6.0 * (0.6 + car.prudenza)       # peso del bene comune
	var prop: int = int(p.get("prop", -1))
	var u := 0.0
	match p.tipo:
		"consoli":
			for k in p.cand:
				var g: int = S.sen[k].f
				if g == f: u += 9 + S.sen[k].mil * .3
				else:
					u -= 2.5 * peso_rivale(m, f, g)
					# chi si avvicina a 21 Influenza può diventare Console a vita: meglio non aiutarlo
					u -= minaccia(m, k, 5)
				u += (S.sen[k].mil - 3) * .5 * bene * .5
		"pontefice_revoca":
			var gp: int = S.sen[p.cand].f
			u += -10.0 if gp == f else peso_rivale(m, f, gp) * 3.0 - 2.0
		"guarnigione":
			u += 2.0 if (m.C[p.prov].get("fr", false) or Province.attaccata(m, p.prov)) else -2.0
			if S.prov.has(p.prov) and S.prov[p.prov].gov != "" and S.sen[S.prov[p.prov].gov].f == f: u += 2
		"rich_guarn":
			u += 1.0 if m.attive().size() >= 2 else -1.0
		"pontefice":
			var g: int = S.sen[p.cand].f
			if g == f: u += 8
			else:
				u -= 1.5 * peso_rivale(m, f, g) + minaccia(m, p.cand, 5)
		"legge":
			u += 1.0
			match m.C[p.legge].k:
				"riforme":
					for k in m.vivi():
						if S.sen[k].f == f and S.sen[k].inf >= 18: u -= 6
				"giulia", "plauzia":
					u += S.disordini * .6
		"censore":
			var g: int = S.sen[p.cand].f
			if g == f: u += 7
			else:
				u -= 1.5 * peso_rivale(m, f, g) + minaccia(m, p.cand, 5)
				if _a_rischio(m, f): u -= 5
		"processo":
			var acc: String = p.accusato
			var g: int = S.sen[acc].f
			var grav := 30.0 if p.grado == "maggiore" else 9.0
			if g == f: u -= grav + val_sen(m, acc) * .5
			else:
				u += grav * .25 * peso_rivale(m, f, g) - rapporto(m, f, g) / 5.0
				if S.sen.has(p.get("accusatore", "")) and S.sen[p.accusatore].f == f: u += 4
		"governatore":
			var k: String = p.cand
			var g: int = S.sen[k].f
			var cp: Dictionary = m.C[p.prov]
			var tab: Array = cp.d if S.prov[p.prov].svil else cp.u
			var sp: float = tab[0][0] * 3.5 + tab[0][1]
			if g == f: u += sp * car.avidita - m.voti(k) * .8 - 1
			elif g >= 0: u += m.voti(k) * .6 * peso_rivale(m, f, g) - maxf(0, sp) * .3
			else: u += 1
		"arruola":
			var pa: Dictionary = piano(m)
			var serve: float = maxf(_forze_mancanti(m), float(int(pa.leg) + int(pa.flo)))
			var scorta: int = 8 + 3 * m.attive().size()
			if S.tesoro - riserva(m) >= 60 + m.costo_unita() * 3:
				serve = maxf(serve, scorta - m.forza_leg("roma"))
			var costo: float = (p.leg + p.flo) * m.costo_unita()
			u += minf(serve, p.leg + p.flo) * 1.5 * bene - maxf(0, (p.leg + p.flo) - serve) * .8
			var dopo: float = S.tesoro - costo - riserva(m)
			if dopo < 0: u += dopo / 8.0
		"congeda":
			u += (p.leg + p.flo) * (1.0 if m.attive().is_empty() else -2.0)
		"guerra", "rinforzo":
			var k: String = p.cand
			var g: int = S.sen[k].f
			var cid: String = p.get("guerra", S.sen[k].cmd)
			var forza: int = p.leg + mini(m.mil_comandante(k), p.leg)
			var nem: int = m.senato_obj._forza_ribelle() if cid == "ribelle" else (m.forza_terra(cid) if S.guerre.has(cid) else 8)
			var margine: float = forza - nem
			u += (4 + clampf(margine, -6, 6)) * bene
			if g == f: u += 4 + car.audacia * 3
			elif g >= 0 and peso_rivale(m, f, g) > 1.4 and m.n_attive() < 2: u -= 3
			if cid == "ribelle" and S.ribelle != "" and S.sen[S.ribelle].f == f: u = -50
		"richiama":
			var g: int = S.sen[p.cand].f
			u += -3 if g == f else (1.5 * peso_rivale(m, f, g) - bene)
		"conc":
			var g: int = S.sen[p.cand].f
			var r: float = m.C[p.conc].r
			if g == f: u += 4 + r
			else: u -= (1 + r * .4) * peso_rivale(m, f, g)
		"agraria":
			var L: Dictionary = m.LEGGI_AGRARIE[int(p.liv)]
			u += S.disordini * .8 * bene * .5 - L.costo * (1 if int(p.liv) == 1 else 3) / 12.0
			for x in [p.a, p.b]:
				if S.sen[x].f == f: u += 2
			if S.disordini >= 5: u += 4
		"abroga":
			u += int(p.liv) * 1.5 - S.disordini * .7
		"cfl":
			u = 100.0 if S.sen[p.cand].f == f else -100.0
		"pergamo":
			u = 4.0
	u -= -rapporto(m, f, prop) / 6.0 if prop >= 0 and prop != f else 0.0
	return u

## quanto è pericoloso far guadagnare influenza a un senatore rivale (Console a vita a 21)
static func minaccia(m, k: String, gain: int) -> float:
	var i: int = m.S.sen[k].inf + gain
	return 0.0 if i < 16 else 4.0 + (i - 16) * 2.5

static func _a_rischio(m, f: int) -> bool:
	for k in m.in_roma(f):
		var s: Dictionary = m.S.sen[k]
		if s.corr or s.magg or not s.corrotte.is_empty():
			return true
	return false
static func bisogno(m) -> Dictionary:
	## legioni e flotte che servirebbero per attaccare con margine le due guerre attive più pericolose
	var S: Dictionary = m.S
	var L = m.attive().filter(func(c): return not m.vivi().any(func(k): return S.sen[k].cmd == c))
	L.sort_custom(func(a, b): return m.forza_terra(a) > m.forza_terra(b))
	var leg := 0
	var flo := 0
	var n := 0
	for c in L:
		if n >= 2:
			break
		var mare: int = m.forza_mare(c)
		var serve_f: int = m.appoggio(c) + (maxi(0, mare + 1) if mare > 0 else 0)
		if serve_f > 18:
			continue
		leg += maxi(0, m.forza_terra(c) + 1)
		flo = maxi(flo, serve_f)
		n += 1
	for c in m.guerre(["inattiva", "imminente"]):
		flo = maxi(flo, mini(m.appoggio(c), 6))
	return {"leg": leg, "flo": flo}
static func riserva(m) -> int:
	var S: Dictionary = m.S
	# quanto serve per non andare in bancarotta il prossimo turno (entrate base 100 più le province)
	var unita: int = m.esistenti_leg() + m.esistenti_flo()
	var uscite: int = 20 * m.attive().size() + 2 * unita
	for a in S.agrarie:
		uscite += m.LEGGI_AGRARIE[int(a)].costo
	var entrate: int = 100 + S.prov.size() * 3
	return clampi(uscite - entrate + 35, 20, 400)
static func _forze_mancanti(m) -> float:
	var b := bisogno(m)
	return maxf(0, b.leg - m.forza_leg("roma")) + maxf(0, b.flo - m.n_flo("roma"))

## voto atteso di tutte le fazioni
static func prevedi(m, p: Dictionary, prop: int) -> Dictionary:
	var si := 0
	var no := 0
	for f in m.S.f.size():
		var v: int = m.voti_f(f) + int(p.get("extra", {}).get(f, 0))
		var u: float = 10.0 if f == prop else utilita(m, f, p)
		if m.S.accordi.any(func(a): return a.a == f and a.firma == p.get("firma", p.get("t", "")) and a.stato == "atteso"):
			u = maxf(u, 1)
		if u > .5: si += v
		elif u < -.5: no += v
	return {"si": si, "no": no}

# ================================================================ risposte
static func rispondi(m, f: int, d: Dictionary) -> Variant:
	var S: Dictionary = m.S
	var o: Array = d.get("o", [])
	match d.get("q", ""):
		"capo":
			if m.solitario() and S.f[f].get("neutrale", "") != "":
				match S.f[f].neutrale:
					"Imperiali": return _max_idx(o, func(x): return S.sen[x.v].mil * 10 + S.sen[x.v].inf * .1)
					"Populisti": return _max_idx(o, func(x): return S.sen[x.v].inf + S.sen[x.v].pop)
					_: return _max_idx(o, func(x): return S.sen[x.v].inf * 10 + S.sen[x.v].ora * .1)
			return _max_idx(o, func(x): return val_sen(m, x.v) + m.S.sen[x.v].ora * 2)
		"carte":
			for i in o.size():
				if o[i].v[0] == "sta": return i
			for i in o.size():
				var v0: String = o[i].v[0]
				if v0 == "legge":
					var lk: String = m.C[o[i].v[1]].k
					match lk:
						"giulia":
							if S.disordini >= 5 or m.forza_terra("lr40") >= 14: return i
						"plauzia":
							if S.disordini >= 3 or m.forza_terra("lr40") >= 10: return i
						"riforme":
							var mio := 0
							var altrui := 0
							for k in m.vivi():
								if S.sen[k].f == f: mio = maxi(mio, S.sen[k].inf)
								else: altrui = maxi(altrui, S.sen[k].inf)
							if altrui >= 22 and altrui > mio: return i
						_:
							return i
				elif v0 == "abroga_acilia":
					continue
				elif v0 == "sciogli":
					if pericolo(m) < 5: return i
				elif v0 == "richiama_vet":
					if pericolo(m) >= 6 and S.sen[o[i].v[1]].tes + S.f[f].tesoro >= 20: return i
				elif v0 == "guardia":
					var k: String = o[i].v[2]
					if m.capo_f(f) == k or S.sen[k].inf >= 12: return i
				elif v0 == "traffico":
					var g: int = o[i].v[2]
					if S.f[g].mano.size() >= 3 and peso_rivale(m, f, g) >= 1.0: return i
			var best := -1
			var bv := -99.0
			for i in o.size():
				if o[i].v[0] == "conc":
					var k: String = o[i].v[2]
					var v: float = -S.sen[k].conc.size() * 3 + (2 if S.sen[k].dove == "roma" else 0) + S.sen[k].ora * .3
					if v > bv: bv = v; best = i
			return best if best >= 0 else o.size() - 1
		"spoglie" when S.f[f].get("neutrale", "") != "" and m.solitario():
			var st: String = S.sen[d.sen].sta
			if st != "" and m.C[st].get("dote", "") in ["catone", "cicerone"]:
				return 1
			match S.f[f].neutrale:
				"Plutocrati": return 0
				"Conservatori": return 1
				"Imperiali": return 0 if m.d6() >= 4 else 1
				_: return 0 if m.d6() >= 3 else 1
		"spoglie":
			var car: Dictionary = S.f[f].carattere
			var cen: String = m.ufficio("censore")
			var rischio := 0.4 if cen != "" and S.sen[cen].f != f else 0.0
			return 0 if m.rng.randf() < car.avidita - rischio + .15 else 1
		"persuadi":
			var best := o.size() - 1
			var bv := 0.0
			var cassa: int = S.f[f].tesoro
			for i in o.size() - 1:
				var t: String = o[i].v
				var chi: String = o[i].chi
				var base: int = o[i].base + mini(S.sen[chi].tes, 6)
				var difesa := 0
				var g: int = S.sen[t].f
				if g >= 0: difesa = mini(S.f[g].tesoro, 8)
				var pr := _prob2d6(mini(base - difesa, 9))
				var v: float = pr * (val_sen(m, t) + (4 if g >= 0 else 0) * peso_rivale(m, f, g))
				if v > bv and pr >= .17: bv = v; best = i
			return best
		"persuasore":
			return _max_idx(o, func(x): return m.foro_obj.base_persuasione(x.v, d.bersaglio, f) + S.sen[x.v].tes * .5)
		"seduzione":
			return 0
		"corrompi":
			var b: int = d.base
			var mx: int = d.max
			var vuole: int = clampi(8 - b, 0, mx)
			if b + mx < 5: return 0
			return mini(vuole, int(mx * .7))
		"controcorrompi":
			var t: String = d.bersaglio
			var b: int = d.base
			if b < 3: return 0
			var mio: bool = S.sen[t].f == f
			var nemico: float = peso_rivale(m, f, int(d.chi))
			if not mio and nemico < 1.3 and m.rng.randf() > .25: return 0
			var vuole: int = b - (2 if mio else 5)
			if vuole <= 0: return 0
			return mini(vuole, int(d.max * (.9 if mio else .3)))
		"cavalieri":
			var best := o.size() - 1
			var bt := 4
			for i in o.size():
				if o[i].v[0] == "attira" and S.sen[o[i].v[1]].tes > bt:
					bt = S.sen[o[i].v[1]].tes; best = i
			if best == o.size() - 1 and o.any(func(x): return x.v[0] == "spremi") and S.f[f].tesoro < 3 and m.rng.randf() < .15:
				for i in o.size():
					if o[i].v[0] == "spremi": return i
			return best
		"talenti_cav":
			if m.solitario() and S.f[f].get("neutrale", "") != "":
				return mini(d.max, {"Imperiali": 1, "Plutocrati": 2, "Conservatori": 0, "Populisti": 1}.get(S.f[f].neutrale, 1))
			return mini(d.max, 2 + int(S.f[f].carattere.avidita * 2))
		"giochi" when m.solitario() and S.f[f].get("neutrale", "") != "":
			if S.f[f].neutrale == "Conservatori":
				return o.size() - 1
			# i giochi più costosi che si può permettere, se i disordini superano la sua Popolarità
			var mg := o.size() - 1
			var mc := -1
			for i in o.size() - 1:
				var g2: Array = m.GIOCHI[o[i].v[1]]
				var sk: Dictionary = S.sen[o[i].v[0]]
				if S.disordini > sk.pop and sk.tes >= g2[1] and g2[1] > mc:
					mc = g2[1]
					mg = i
			return mg
		"giochi":
			if S.disordini < 2 or (S.disordini < 3 and m.rng.randf() > .6): return o.size() - 1
			if S.disordini >= 3:
				var mg := o.size() - 1
				var mv := -1
				for i in o.size() - 1:
					var g2: Array = m.GIOCHI[o[i].v[1]]
					if S.sen[o[i].v[0]].tes >= g2[1] and g2[2] > mv: mv = g2[2]; mg = i
				return mg
			var best := o.size() - 1
			var bv := 0.0
			for i in o.size() - 1:
				var s: Dictionary = S.sen[o[i].v[0]]
				var g: Array = m.GIOCHI[o[i].v[1]]
				var v: float = (g[2] * (2.0 if s.uff == "console_roma" else 1.0) * (S.disordini / 3.0)) - g[1] / 6.0 + (2 if s.pop < 0 else 0) + (3.0 if S.disordini >= 7 else 0.0)
				if s.tes - g[1] < 3: v -= 2
				if v > bv: bv = v; best = i
			return best
		"asta":
			var lim: int = mini(d.max, S.turno + 1 + int(S.f[f].carattere.audacia * 3))
			return lim if lim > d.offerta else 0
		"capomuore", "alleanza":
			return _max_idx(o, func(x): return m.C[x.v[0] if x.v is Array else x.v].get("f", 0) + int(m.C[x.v[0] if x.v is Array else x.v].get("land", 0)))
		"consoli":
			return _consoli(m, f, d)
		"roma_campo":
			var a: String = d.cand[0]
			var b: String = d.cand[1]
			var roma_a: float = S.sen[a].pop - S.sen[a].mil + (6 if S.sen[a].f == f else 0)
			var roma_b: float = S.sen[b].pop - S.sen[b].mil + (6 if S.sen[b].f == f else 0)
			return 0 if roma_a >= roma_b else 1
		"dittatore":
			var best := 0
			var bv := -99.0
			for i in o.size():
				if o[i].v == "": continue
				var k: String = o[i].v
				var v: float = S.sen[k].mil * 2 + pericolo(m) * .4 + (8 if S.sen[k].f == f else -peso_rivale(m, f, S.sen[k].f) * 3 - minaccia(m, k, 7))
				if v > bv: bv = v; best = i
			return best if bv > 4 else 0
		"dittatore_ok":
			var k: String = d.cand
			return 0 if S.sen[k].f == f or (pericolo(m) > 10 and minaccia(m, k, 7) < 8) or (peso_rivale(m, f, S.sen[k].f) < 1.2 and minaccia(m, k, 7) == 0) else 1
		"magister":
			return _max_idx(o, func(x): return S.sen[x.v].mil + (5 if S.sen[x.v].f == f else 0))
		"sacerdote":
			return _max_idx(o, func(x): return -1.0 if x.v == "" else (5.0 if S.sen[x.v].f == f else -peso_rivale(m, f, S.sen[x.v].f)))
		"avvocato":
			return _max_idx(o, func(x): return float(S.sen[x.v].ora) + (0.0 if x.v == d.accusato else .5) + (3.0 if S.sen[x.v].f == f else (rapporto(m, S.sen[x.v].f, f) / 3.0 - 3.0)))
		"promotori_legge":
			var idx := range(o.size())
			idx.sort_custom(func(a, b): return S.sen[o[a].v].ora > S.sen[o[b].v].ora)
			return idx.slice(0, 2)
		"censore", "governatore", "conc_a", "abroga_chi", "pontefice":
			var best := 0
			var bv := -999.0
			for i in o.size():
				var k: String = o[i].v
				var p := {"tipo": {"censore": "censore", "governatore": "governatore", "conc_a": "conc", "abroga_chi": "abroga", "pontefice": "pontefice"}[d.q], "cand": k, "prov": d.get("prov", ""), "conc": d.get("conc", ""), "prop": f, "liv": 2, "firma": ""}
				var mia: float = utilita(m, f, p) if p.tipo != "abroga" else -S.sen[k].pop
				# armamenti e cantieri pagano quando si arruola: meglio a chi partirà con un grande esercito
				if p.tipo == "conc" and m.C[p.conc].get("x", "") in ["armamenti", "cantieri"] and S.sen[k].uff in ["console_campo", "dittatore"]:
					mia += 3
				var pv: Dictionary = prevedi(m, p, f) if p.tipo != "abroga" else {"si": 1, "no": 0}
				var v: float = mia + (6 if pv.si > pv.no else 0)
				if v > bv: bv = v; best = i
			return best
		"processo":
			var best := 0
			var bv := 3.0
			for i in range(1, o.size()):
				var v: Array = o[i].v
				var k: String = v[1]
				var g: int = S.sen[k].f
				if g == f: continue
				var p := {"tipo": "processo", "accusato": k, "grado": v[0], "extra": {g: S.sen[k].inf}, "prop": f, "firma": ""}
				var pv: Dictionary = prevedi(m, p, f)
				var val: float = (20.0 if v[0] == "maggiore" else 7.0) * peso_rivale(m, f, g) - rapporto(m, f, g) / 4.0
				if pv.si <= pv.no: val -= 12
				if val > bv: bv = val; best = i
			return best
		"accusatore":
			return _max_idx(o, func(x): return (10 if S.sen[x.v].f == f else -rapporto(m, S.sen[x.v].f, S.sen[d.accusato].f)) + S.sen[x.v].ora)
		"accusa_ok":
			var g: int = S.sen[d.accusato].f
			return 0 if g != f and rapporto(m, f, g) < 3 else 1
		"appello":
			var p: Dictionary = d.proposta
			return 0 if S.sen[p.accusato].pop >= 1 or p.grado == "maggiore" else 1
		"voto":
			return _voto(m, f, d)
		"compra":
			return mini(d.max, int(S.f[f].get("_compra", 0)))
		"affari", "tribuno_proposta":
			return _affari(m, f, d)
		"invia_leg", "invia_flo":
			var pp: Dictionary = piano(m)
			for a in pp.attacchi:
				if a.k == d.get("sen", "") and a.c == d.get("guerra", ""):
					return clampi(int(a.leg if d.q == "invia_leg" else a.flo), int(d.get("min", 0)), int(d.max))
			return _quante_leg(m, f, d) if d.q == "invia_leg" else _quante_flo(m, f, d)
		"rinforzo_leg":
			return _quante_leg(m, f, d)
		"rinforzo_flo":
			return _quante_flo(m, f, d)
		"arruola_leg":
			return clampi(int(piano(m).leg), 0, int(d.max))
		"arruola_flo":
			return clampi(int(piano(m).flo), 0, int(d.max))
		"congeda_leg", "congeda_flo":
			return 0
		"promotori":
			var L := []
			for i in o.size():
				L.append(i)
			L.sort_custom(func(a, b): return (10 if S.sen[o[a].v].f == f else 0) + S.sen[o[a].v].pop > (10 if S.sen[o[b].v].f == f else 0) + S.sen[o[b].v].pop)
			# promotore e co-promotore di fazioni diverse, se possibile (così niente assassinii)
			var a: int = L[0]
			for j in range(1, L.size()):
				if S.sen[o[L[j]].v].f != S.sen[o[a].v].f:
					return [a, L[j]]
			return [L[0], L[1]]
		"promotore_ok":
			return 0
		"consenso":
			return 0 if pericolo(m) > 6 or m.rng.randf() < .6 else 1
		"assassinio":
			var car: Dictionary = S.f[f].carattere
			var tot := 0
			for g in S.f.size():
				tot += m.voti_f(g)
			var best := 0
			var bv := 0.0
			for i in range(1, o.size()):
				var k: String = o[i].v[0]
				var g: int = S.sen[k].f
				var v := 0.0
				# minaccia di vittoria: un senatore vicino al Consolato a vita in una fazione quasi maggioritaria
				if S.sen[k].inf >= 19 and (m.voti_f(g) + S.sen[k].inf) * 2 >= (tot + S.sen[k].inf) * .85:
					v = 40.0 + S.sen[k].inf
					if S.sen[k].mil >= 4 and pericolo(m) >= 6 and S.sen[k].inf < 24 and not d.get("cfl", false):
						v = 0.0
				# davanti al voto per il Console a vita si colpisce sempre il candidato di un'altra fazione
				if d.get("cfl", false):
					v = maxf(v, 60.0 + S.sen[k].inf)
				elif rapporto(m, f, g) < -14 and m.rng.randf() < car.audacia * .25:
					v = val_sen(m, k)
				if v > bv: bv = v; best = i
			return best
		"assassino":
			return _max_idx(o, func(x): return -val_sen(m, x.v) + (- 99 if m.capo_f(f) == x.v else 0))
		"scarta":
			return _max_idx(o, func(x): return {"intr": 2, "legge": 1, "conc": 0, "sta": -3}.get(m.C[x.v].t, 0) + (3 if m.C[x.v].get("k", "") in ["traffico", "ricatto"] else 0))
		"riscatto":
			return 0
		"scambio":
			# si vende uno statista che solo un altro può giocare, o una carta che a noi non serve
			var best := 0
			var bv := 0.0
			for i in range(1, o.size()):
				var c: String = o[i].v[0]
				var g: int = o[i].v[1]
				var val_g: float = valore_carta(m, g, c)
				var val_f: float = valore_carta(m, f, c)
				if S.get("scambi_no", {}).has("%s|%d" % [c, g]):
					continue
				var v: float = minf(val_g, float(S.f[g].tesoro) - 5.0) - val_f - peso_rivale(m, f, g) * 4.0
				if v > bv: bv = v; best = i
			if best > 0:
				var g2: int = o[best].v[1]
				S.f[f]._prezzo = clampi(int(minf(valore_carta(m, g2, o[best].v[0]) * .7, S.f[g2].tesoro - 5)), 3, 40)
			return best
		"scambio_prezzo":
			return clampi(int(S.f[f].get("_prezzo", 10)), int(d.get("min", 0)), int(d.max))
		"scambio_ok":
			var val: float = valore_carta(m, f, d.carta)
			return 0 if val >= float(d.prezzo) * diffidenza(m, f, int(d.da)) and S.f[f].tesoro - int(d.prezzo) >= 5 else 1
		"spoglia":
			return 0
		"gov_ribelle":
			# solo con una provincia forte, un buon generale e Roma debole
			var best := 0
			for i in range(1, o.size()):
				var pk: String = o[i].v
				var fz: int = Province.forza(m, pk) + Province.flotte(m, pk)
				if fz >= 14 and fz > m.forza_leg("roma") + 4 and S.f[f].carattere.audacia > .55 and S.turno >= 4:
					best = i
			return best
		"gov_marcia":
			return 0 if m.forza_ribelle() > m.forza_leg("roma") + 6 else 1
		"avvocato_ok":
			return 0 if S.sen[d.accusato].f == f or rapporto(m, f, S.sen[d.accusato].f) > -2 else 1
		"prov_eserciti":
			var pk: String = d.prov
			var minaccia_mare := false
			for c in m.attive():
				if pk in m.C[c].get("attacca", []) and m.forza_mare(c) > 0:
					minaccia_mare = true
			return int(d.min) if minaccia_mare else int(d.max)
		"richiama_vet_n":
			return int(d.max) if pericolo(m) >= 6 else 0
		"coalizione":
			return 0
		"cleopatra":
			var gk: int = S.sen[d.sen].f
			if gk == f: return 1
			if pericolo(m) < 5 and peso_rivale(m, f, gk) > 1.6: return 2
			return 0
		"catilina":
			return _max_idx(o, func(x): return peso_rivale(m, f, int(x.v)) * 10 + m.influenza_f(int(x.v)) * .2)
		"calpurnia":
			return _max_idx(o, func(x): return 0.0 if x.v == "" else 1.0 + peso_rivale(m, f, S.sen[x.v].f) + S.sen[x.v].tes * .1)
		"legato":
			return 0
		"manilia":
			var k: String = d.sen
			return _max_idx(o, func(x): return 0.0 if x.v == "" else (5.0 if m.forza_attacco(k, false) >= m.forza_terra(x.v) + 3 and (m.forza_mare(x.v) == 0 or m.forza_attacco(k, true) >= m.forza_mare(x.v) + 3) else -5.0))
		"proscrizione":
			return 0 if S.f[f].carattere.audacia > .4 else 1
		"contro_tribuno":
			var p = S.aula.get("proposta")
			var vale: float = utilita(m, f, p) if p is Dictionary else peso_rivale(m, f, int(d.contro)) * 4.0 - 4.0
			if vale < 5.0:
				return 0
			var best := 0
			var bv := 0.0
			for i in range(1, o.size()):
				var k: String = o[i].sen
				var v: float = (3.0 if S.sen[k].tes >= 6 else -9.0) if m.C[o[i].c].k == "graft" else 1.0 + S.sen[k].pop * .2
				if v > bv: bv = v; best = i
			return best
		"folla":
			return 0 if peso_rivale(m, f, int(d.contro)) > 1.2 or rapporto(m, f, int(d.contro)) < -4 else 1
		"ribellione":
			var k: String = d.sen
			var tot: int = m.esistenti_leg()
			var mie: int = m.n_leg("g:" + k)
			var vet = m.leg_a("g:" + k).filter(func(l): return l.vet and l.fed == k).size()
			var attese: float = vet + (mie - vet) * (7 - m.fedelta()) / 6.0
			return 0 if attese >= tot * .6 and S.f[f].carattere.audacia > .5 and S.turno >= 3 else 1
		"offerta":
			var p: Dictionary = d.proposta
			var u: float = utilita(m, f, p)
			var val: float = float(d.talenti) if d.get("cosa", "talenti") == "talenti" else Accordi.valore_patto(m, d.cosa, int(d.da))
			return 0 if u >= 0 or val >= -u * diffidenza(m, f, int(d.da)) else 1
		"richiesta":
			var p: Dictionary = d.proposta
			var u: float = utilita(m, f, p)
			var costo: float = float(d.talenti) if d.get("cosa", "talenti") == "talenti" else 5.0
			return 0 if u >= costo else 1
	if d.get("q", "") == "guarn_leg":
		return mini(2, int(d.max))
	if d.get("q", "") == "gabinia":
		var k: String = d.sen
		var serve: int = m.forza_terra(S.sen[k].cmd) + 3 - m.forza_attacco(k, false)
		return clampi(serve, 0, int(d.get("max", 0)))
	if d.k == "numero":
		return d.get("min", 0)
	if d.k == "multi":
		return range(int(d.get("min", 0)))
	return 0

static func _max_idx(o: Array, f: Callable) -> int:
	var best := 0
	var bv := -INF
	for i in o.size():
		var v: float = f.call(o[i])
		if v > bv:
			bv = v
			best = i
	return best
static func _prob2d6(n: int) -> float:
	var c := [0, 0, 1, 3, 6, 10, 15, 21, 26, 30, 33, 35, 36]
	if n < 2: return 0.0
	if n >= 9: return 30.0 / 36.0
	return c[n] / 36.0

static func _consoli(m, f: int, d: Dictionary) -> Array:
	var S: Dictionary = m.S
	var o: Array = d.o
	var idx := {}
	for i in o.size():
		idx[o[i].v] = i
	var best: Array = []
	var bv := -INF
	for c in d.get("coppie", []):
		var p := {"tipo": "consoli", "cand": c, "prop": f, "firma": m.senato_obj._firma_coppia(c)}
		var mia: float = utilita(m, f, p)
		var pv: Dictionary = prevedi(m, p, f)
		var v: float = mia + (15 if pv.si > pv.no else (pv.si - pv.no) * .5)
		if v > bv:
			bv = v
			best = c
	if best.is_empty() or not idx.has(best[0]) or not idx.has(best[1]):
		return [0, 1]
	return [idx[best[0]], idx[best[1]]]

static func _voto(m, f: int, d: Dictionary) -> int:
	var S: Dictionary = m.S
	var p: Dictionary = d.proposta
	var o: Array = d.o
	var u: float = 10.0 if int(p.get("prop", -1)) == f else utilita(m, f, p)
	var acc = S.accordi.filter(func(a): return a.a == f and a.firma == p.get("firma", p.get("t", "")) and a.stato == "atteso")
	if not acc.is_empty():
		var a: Dictionary = acc[0]
		var car: Dictionary = S.f[f].carattere
		# tradire conviene solo se l'accordo è privato, il prezzo è basso e il carattere lo permette
		if a.pub or u + a.t * 1.2 > -4 or m.rng.randf() < car.onesta:
			u = maxf(u, 1.0)
		else:
			u = minf(u, -1.0)
	var vals := o.map(func(x): return x.v)
	if u < -10 and vals.has("veto"):
		var mine: int = m.voti_f(f)
		if d.si > d.no + mine or p.tipo in ["processo", "cfl"]:
			return vals.find("veto")
	# contro un Console a vita si comprano tutti i voti che servono, contando anche quelli che il candidato porterà
	S.f[f]._compra = 0
	if p.tipo == "cfl" and u < 0 and vals.has("no+"):
		var gc: int = S.sen[p.cand].f
		var attesi: int = d.si
		if not S.aula.voti.has(gc):
			attesi += m.voti_f(gc) + S.sen[p.cand].inf
		var serve_cfl: int = attesi - d.no - m.voti_f(f) + 1
		if serve_cfl > 0:
			S.f[f]._compra = serve_cfl
			return vals.find("no+")
	# comprare voti quando conta molto e il margine è stretto
	if absf(u) > 15 and (vals.has("si+")):
		var margine: int = d.si - d.no
		var serve: int = (-margine + 1 - m.voti_f(f)) if u > 0 else (margine + 1 - m.voti_f(f))
		if serve > 0 and serve <= 12:
			S.f[f]._compra = serve
			return vals.find("si+" if u > 0 else "no+")
	if u > .5 or (p.tipo == "agraria" and u >= 0):
		return vals.find("si")
	if u < -.5 or not vals.has("ast"):
		return vals.find("no")
	return vals.find("ast")

# ---------------------------------------------------------------- piano militare e altri affari
static func _affari(m, f: int, d: Dictionary) -> int:
	var S: Dictionary = m.S
	var o: Array = d.o
	var trova := func(pred: Callable) -> int:
		for i in o.size():
			if pred.call(o[i].v):
				return i
		return -1
	var tribuno: bool = d.q == "tribuno_proposta"
	# 1. il piano di guerra: prima si arruola quello che serve, poi partono i comandanti (chi presiede per ultimo)
	var pi: Dictionary = piano(m)
	if int(pi.leg) + int(pi.flo) > 0 and not S.aula.get("piano_arruolato", false):
		var i: int = trova.call(func(v): return v[0] == "arruola")
		if i >= 0:
			S.aula.piano_arruolato = true
			return i
	var pres: String = m.senato_obj.pres()
	var amico_ribelle: bool = S.ribelle != "" and S.sen[S.ribelle].f == f
	for a in pi.attacchi:
		if a.k == pres or (a.c == "ribelle" and amico_ribelle):
			continue
		var i: int = trova.call(func(v): return v[0] == "guerra" and v[1] == a.k and v[2] == a.c)
		if i >= 0: return i
	# 3. rinforzi a proconsoli in difficoltà
	for k in m.vivi():
		if S.sen[k].dove == "campo" and S.guerre.has(S.sen[k].cmd) and not S.aula.get("ia_rinf", []).has(k):
			if m.forza_attacco(k, false) < m.forza_terra(S.sen[k].cmd) + 1 and m.n_leg("roma") > 0:
				var i: int = trova.call(func(v): return v[0] == "rinforza" and v[1] == k)
				if i >= 0:
					S.aula.ia_rinf = S.aula.get("ia_rinf", []) + [k]
					return i
	# 3b. regole avanzate: guarnigioni nelle province minacciate, con le legioni che il piano non usa
	if m.avanzate() and pi.attacchi.is_empty() and m.forza_leg("roma") >= 4 and int(S.aula.get("ia_guarn", 0)) < 3:
		for p in S.prov:
			var minacciata: bool = Province.attaccata(m, p) or (m.C[p].get("fr", false) and S.eventi.has("barbari")) or (not S.prov[p].svil and S.eventi.has("disordini"))
			if minacciata and Province.guarnigione(m, p) < 2:
				var i: int = trova.call(func(v): return v[0] == "guarnigione" and v[1] == p)
				if i >= 0:
					S.aula.ia_guarn = int(S.aula.get("ia_guarn", 0)) + 1
					return i
	# 4. concessioni nel Foro
	var ic: int = trova.call(func(v): return v[0] == "conc")
	if ic >= 0: return ic
	# 5. legge agraria se il popolo è inquieto
	var gia_agr: int = S.aula.get("agrarie_tipo", []).size()
	var scoperte: int = m.attive().filter(func(c): return not m.vivi().any(func(k): return S.sen[k].cmd == c)).size()
	if S.disordini >= 2 and (gia_agr == 0 or (gia_agr == 1 and S.disordini >= 4) or S.disordini >= 6) and (scoperte == 0 or S.disordini >= 4):
		for t in ([3, 2, 1] if S.disordini >= 6 else [2, 1, 3]):
			var costo: int = m.LEGGI_AGRARIE[t].costo * (1 if t == 1 else 3)
			if S.tesoro < riserva(m) + costo + 30:
				continue
			var ia: int = trova.call(func(v): return v[0] == "agraria" and v[1] == t)
			if ia >= 0: return ia
	# 6. console a vita per sé
	var icfl: int = trova.call(func(v): return v[0] == "cfl" and m.S.sen[v[1]].f == f)
	if icfl >= 0:
		var pv: Dictionary = prevedi(m, {"tipo": "cfl", "cand": o[icfl].v[1], "prop": f, "extra": {f: S.sen[o[icfl].v[1]].inf}}, f)
		if pv.si > pv.no: return icfl
	if trova.call(func(v): return v[0] == "pergamo") >= 0:
		return trova.call(func(v): return v[0] == "pergamo")
	# 7. ultimo: parte chi presiede (chiude il Senato)
	for a in pi.attacchi:
		if a.k != pres or (a.c == "ribelle" and amico_ribelle):
			continue
		var i: int = trova.call(func(v): return v[0] == "guerra" and v[1] == a.k and v[2] == a.c)
		if i >= 0: return i
	return o.size() - 1 if not tribuno else 0

# ================================================================ piano di guerra su più turni
## Ogni Senato si guarda il quadro intero: quali guerre attaccare subito e con quali forze,
## quanto arruolare senza rischiare la bancarotta l'anno dopo, e quale guerra preparare per il turno
## successivo comprando già ora le unità che mancano (le flotte per le guerre puniche, per esempio).
static func piano(m) -> Dictionary:
	var S: Dictionary = m.S
	var chiave := "%d|%d|%d|%d|%d|%s" % [S.turno, S.tesoro, m.forza_leg("roma"), m.n_flo("roma"), m.costo_unita(), ",".join(comandanti_liberi(m))]
	if S.aula.get("piano_k", "") == chiave:
		return S.aula.piano
	var cu: int = m.costo_unita()
	var leg: int = m.forza_leg("roma")
	var flo: int = m.n_flo("roma")
	var unita: int = m.esistenti_leg() + m.esistenti_flo()
	var entrate: int = 100 + 3 * S.prov.size()
	var fisse: int = 20 * m.attive().size()
	for x in S.agrarie:
		fisse += m.LEGGI_AGRARIE[int(x)].costo
	# si spende ciò che non serve a pagare il prossimo anno (con le nuove unità comprese)
	var budget: int = S.tesoro - maxi(0, fisse + 2 * unita - entrate) - 25
	if S.noreclute:
		budget = -1
	var cmd: Array = comandanti_liberi(m)
	var urgente: bool = S.disordini >= 5 or m.n_attive() >= 3
	var guerre: Array = m.attive().filter(func(c): return m.guerra_attaccabile(c) and not m.vivi().any(func(k): return S.sen[k].cmd == c))
	if m.n_attive() >= 3:
		# con tre guerre aperte la quarta fa crollare Roma: prima si chiudono quelle più facili da vincere
		guerre.sort_custom(func(a, b): return _facilita(m, a) > _facilita(m, b))
	else:
		guerre.sort_custom(func(a, b): return _priorita(m, a) > _priorita(m, b))
	var attacchi := []
	var compra_l := 0
	var compra_f := 0
	var rimandate := []
	# un ribelle che marcia su Roma viene prima di tutto: se nessuno lo affronta vince la partita
	if S.ribelle != "" and not cmd.is_empty() and not m.vivi().any(func(k): return S.sen[k].cmd == "ribelle"):
		var kr: String = cmd[0]
		for x in cmd:
			if S.sen[x].f != S.sen[S.ribelle].f:
				kr = x
				break
		var fb: Dictionary = fabbisogno(m, "ribelle", m.mil_comandante(kr), 4)
		var dl: int = maxi(0, fb.leg - leg)
		if not S.noreclute:
			dl = mini(dl, maxi(0, (S.tesoro - 10) / (cu + 2)))
		attacchi.append({"c": "ribelle", "k": kr, "leg": mini(fb.leg, leg + dl), "flo": 0})
		compra_l += dl if not S.noreclute else 0
		budget -= dl * (cu + 2)
		leg = maxi(0, leg + dl - fb.leg)
		cmd.erase(kr)
	for c in guerre:
		if cmd.is_empty():
			rimandate.append(c)
			continue
		# l'ordine conta: il console di Roma può partire solo dopo quello sul campo
		var k: String = cmd[0]
		var mil: int = m.mil_comandante(k)
		var fatto := false
		for marg in ([7, 5, 3] if urgente else [7, 5]):
			var fb: Dictionary = fabbisogno(m, c, mil, marg)
			var dl: int = maxi(0, fb.leg - leg)
			var df: int = maxi(0, fb.flo - flo)
			var costo: int = (dl + df) * (cu + 2)
			if dl + df == 0 or (budget >= 0 and costo <= budget):
				attacchi.append({"c": c, "k": k, "leg": fb.leg, "flo": fb.flo})
				leg = maxi(0, leg + dl - fb.leg)
				flo = maxi(0, flo + df - fb.flo)
				compra_l += dl
				compra_f += df
				budget -= costo
				unita += dl + df
				cmd.erase(k)
				fatto = true
				break
		if not fatto:
			rimandate.append(c)
	# guerre inattive pericolose (siccità o serie che può raddoppiare): si attaccano solo con forze già pronte e margine largo
	for c in m.guerre(["inattiva"]):
		if cmd.is_empty():
			break
		if not m.guerra_attaccabile(c) or not (m.C[c].sic or _priorita(m, c) > m.forza_terra(c) + m.forza_mare(c) + 5):
			continue
		if m.n_attive() >= 2 or S.tesoro < 150:
			continue
		var k: String = cmd[0]
		var fb: Dictionary = fabbisogno(m, c, m.mil_comandante(k), 7)
		if fb.leg <= leg and fb.flo <= flo:
			attacchi.append({"c": c, "k": k, "leg": fb.leg, "flo": fb.flo})
			leg -= fb.leg
			flo -= fb.flo
			cmd.erase(k)
	# preparazione: la guerra più urgente rimasta senza attacco si prepara per il prossimo turno
	var prepara := ""
	if not rimandate.is_empty() and budget > cu:
		var c: String = rimandate[0]
		var fb: Dictionary = fabbisogno(m, c, 3, 5)
		var dl: int = maxi(0, fb.leg - leg)
		var df: int = maxi(0, fb.flo - flo)
		var avanzo: int = entrate - (fisse + 20 + 2 * (unita + dl + df))
		# ha senso solo se fra quest'anno e il prossimo i soldi bastano
		if (dl + df) * cu <= budget + maxi(0, avanzo):
			prepara = c
			var n: int = budget / (cu + 2)
			var nf: int = mini(df, n)
			var nl: int = mini(dl, n - nf)
			compra_f += nf
			compra_l += nl
	var p := {"attacchi": attacchi, "leg": compra_l, "flo": compra_f, "prepara": prepara, "rimandate": rimandate}
	S.aula.piano = p
	S.aula.piano_k = chiave
	return p
static func comandanti_liberi(m) -> Array:
	var L := []
	for u in ["dittatore", "console_campo", "console_roma"]:
		var k: String = m.ufficio(u)
		if k != "" and m.S.sen[k].dove == "roma" and not L.has(k):
			L.append(k)
	# il console di Roma parte solo se il console sul campo non c'è più
	# fra dittatore e console sul campo va per primo il più capace (il console di Roma resta ultimo)
	if L.size() >= 2 and m.S.sen[L[0]].uff == "dittatore" and m.S.sen[L[1]].uff == "console_campo" and m.mil_comandante(L[1]) > m.mil_comandante(L[0]):
		var t: String = L[0]
		L[0] = L[1]
		L[1] = t
	return L
## legioni e flotte per battere una guerra con un dato margine (forza + MIL fino al numero di unità)
static func fabbisogno(m, c: String, mil: int, margine: int) -> Dictionary:
	if c == "ribelle":
		var nem: int = m.senato_obj._forza_ribelle()
		var lr := 0
		while lr + mini(mil, lr) - nem < margine and lr < 40:
			lr += 1
		return {"leg": lr, "flo": 0}
	var mare: int = m.forza_mare(c)
	var fl: int = m.appoggio(c)
	if mare > 0:
		var n := 0
		while n + mini(mil, n) - mare < margine and n < 30:
			n += 1
		fl = maxi(fl, n)
	var terra: int = m.forza_terra(c)
	var l := 0
	while l + mini(mil, l) - terra < margine and l < 40:
		l += 1
	return {"leg": l, "flo": fl}

static func _facilita(m, c: String) -> float:
	var fb: Dictionary = fabbisogno(m, c, 3, 5)
	return -float(maxi(0, fb.leg - m.forza_leg("roma")) + maxi(0, fb.flo - m.n_flo("roma")) * 1.2) + _priorita(m, c) * .05

## quanto vale una carta della mano per una fazione, in talenti
static func valore_carta(m, f: int, c: String) -> float:
	var S: Dictionary = m.S
	var k: Dictionary = m.C[c]
	match k.t:
		"sta":
			if not m.statista_giocabile(f, c):
				return 0.0
			var num: int = str(k.id).to_int()
			var ha_famiglia: bool = m.vivi(f).any(func(x): return S.sen[x].num == num)
			return (12.0 if ha_famiglia else 6.0) + int(k.inf) * 1.5 + int(k.mil) + int(k.ora)
		"conc":
			return 5.0 + int(k.r) * 3.0
		"intr":
			return {"tribuno": 8.0, "assassino": 4.0, "guardia": 5.0, "seduzione": 9.0, "ricatto": 8.0, "traffico": 6.0}.get(k.k, 5.0)
		"legge":
			return 3.0
	return 2.0

static func _priorita(m, c: String) -> float:
	var S: Dictionary = m.S
	var v: float = m.forza_terra(c) + m.forza_mare(c) * .7
	for x in S.ordine_guerre:
		if x != c and S.guerre.has(x) and m.C[x].serie == m.C[c].serie:
			v += 6
	if m.C[c].sic:
		v += 3
	return v

static func _vincibile(m, k: String, c: String, abbondante: bool, margine := -1) -> bool:
	if c == "ribelle":
		return true
	var leg: int = m.forza_leg("roma")
	var flo: int = m.n_flo("roma")
	if flo < m.appoggio(c):
		return false
	var mare: int = m.forza_mare(c)
	if mare > 0 and flo - 0 + mini(m.mil_comandante(k), flo) < mare + (2 if abbondante else (0 if margine == 0 else 1)):
		return false
	var forza: int = leg + mini(m.mil_comandante(k), leg)
	if margine >= 0:
		return forza - m.forza_terra(c) >= margine
	return forza - m.forza_terra(c) >= (4 if abbondante else 2)

static func _quante_leg(m, f: int, d: Dictionary) -> int:
	var S: Dictionary = m.S
	var c: String = d.get("guerra", "")
	var k: String = d.sen
	if c == "" and S.sen[k].cmd != "":
		c = S.sen[k].cmd
	var nem: int = m.senato_obj._forza_ribelle() if c == "ribelle" else (m.forza_terra(c) if S.guerre.has(c) else 6)
	var mil: int = m.mil_comandante(k)
	# obiettivo: forza modificata +5 sul nemico (la vittoria arriva con 14+ sui 3d6)
	var vuole: int = 0
	for n in range(0, d.max + 1):
		vuole = n
		if n + mini(mil, n) - nem >= 5:
			break
	if S.guerre.has(c) and m.forza_mare(c) > 0 and m.forza_terra(c) > 0:
		vuole = mini(d.max, vuole)
	return clampi(vuole, d.get("min", 0), d.max)

static func _quante_flo(m, f: int, d: Dictionary) -> int:
	var S: Dictionary = m.S
	var c: String = d.get("guerra", "")
	var k: String = d.sen
	if c == "" or not S.guerre.has(c):
		return d.get("min", 0)
	var mare: int = m.forza_mare(c)
	var vuole: int = m.appoggio(c)
	if mare > 0:
		for n in range(0, d.max + 1):
			vuole = n
			if n + mini(m.mil_comandante(k), n) - mare >= 4:
				break
		vuole = maxi(vuole, m.appoggio(c))
	return clampi(vuole, d.get("min", 0), d.max)

# ---------------------------------------------------------------- denaro
## linee guida delle schede ufficiali delle neutrali: le entrate dell'anno si mettono insieme e si dividono così
static func redistribuisci_neutrale(m, f: int) -> void:
	var S: Dictionary = m.S
	var L: Array = m.vivi(f).filter(func(k): return not S.sen[k].rib and not S.sen[k].prig)
	if L.is_empty():
		return
	var monte := 0
	for k in L:
		var e: int = mini(int(S.sen[k].get("entr_turno", 0)), S.sen[k].tes)
		S.sen[k].tes -= e
		S.sen[k].entr_turno = 0
		monte += e
	var capo: String = m.capo_f(f)
	if capo == "" or not L.has(capo):
		capo = L[0]
	match S.f[f].neutrale:
		"Imperiali":
			var x: int = mini(m.d6(), monte)
			S.f[f].tesoro += x
			S.sen[capo].tes += monte - x
		"Plutocrati":
			var q: int = monte / L.size()
			for k in L:
				S.sen[k].tes += q
			S.f[f].tesoro += monte - q * L.size()
		"Conservatori":
			S.f[f].tesoro += monte / 2
			S.sen[capo].tes += monte - monte / 2
		_:
			var dati := 0
			for k in L:
				if dati < monte:
					S.sen[k].tes += 1
					dati += 1
			if dati < monte:
				S.f[f].tesoro += 1
				dati += 1
			S.sen[capo].tes += monte - dati
	# contributo: sempre se porta un senatore a 35 Influenza; i Conservatori e gli Imperiali danno allo Stato quanto hanno dato i giocatori
	for k in L:
		var s: Dictionary = S.sen[k]
		for t in [50, 25, 10]:
			var gain: int = {50: 7, 25: 3, 10: 1}[t]
			if s.inf < 35 and s.inf + gain >= 35 and s.tes >= t:
				m.contributo(k, t)
				break
	if S.f[f].neutrale in ["Conservatori", "Imperiali"]:
		var dato: int = int(S.get("contributi_giocatori", 0))
		var ricco: String = L[0]
		for k in L:
			if S.sen[k].tes > S.sen[ricco].tes:
				ricco = k
		if dato >= 10 and S.sen[ricco].tes >= dato:
			m.contributo(ricco, dato)

static func redistribuisci(m, f: int) -> void:
	var S: Dictionary = m.S
	var car: Dictionary = S.f[f].carattere
	var L = m.vivi(f).filter(func(k): return not S.sen[k].rib and not S.sen[k].prig)
	if L.is_empty():
		return
	var tot: int = S.f[f].tesoro
	for k in L:
		tot += S.sen[k].tes
	# metà circa in cassa (difende dalle persuasioni), il resto ai senatori a Roma che spendono
	var cassa: int = int(tot * (.35 + car.prudenza * .3))
	# se un altro si avvicina al Consolato a vita servono talenti personali a Roma per comprare voti contro
	if m.vivi().any(func(k): return S.sen[k].f != f and S.sen[k].f >= 0 and S.sen[k].inf >= 18):
		cassa = int(tot * .15)
	var resto: int = tot - cassa
	var nuovo := {}
	for k in L:
		nuovo[k] = 0
	var ord = L.duplicate()
	ord.sort_custom(func(a, b): return val_sen(m, a) > val_sen(m, b))
	var i := 0
	while resto > 0:
		nuovo[ord[i % ord.size()]] += 1
		resto -= 1
		i += 1
		if i > 2000: break
	var dona := {}
	# un dono allo Stato quando il tesoro è in pericolo, o per scalare l'influenza
	var proiez: int = S.tesoro + S.prev_rendite.entrate - S.prev_rendite.uscite
	var scoperte: int = m.attive().filter(func(c): return not m.vivi().any(func(x): return S.sen[x].cmd == c)).size()
	var soglia: int = 30 + 30 * scoperte
	for k in ord:
		var t: int = nuovo[k]
		if proiez < soglia and cassa >= 10:
			var x: int = 25 if cassa >= 25 else 10
			nuovo[k] += x
			cassa -= x
			dona[k] = x
			proiez += x
			break
		if S.sen[k].inf >= 28 and cassa + t >= 50 and car.audacia > .4:
			var x: int = 50 - t
			nuovo[k] += x
			cassa -= x
			dona[k] = 50
			break
	# con il popolo inquieto il senatore più popolare a Roma riceve i talenti per offrire i giochi
	if S.disordini >= 2:
		var roma: Array = ord.filter(func(k): return S.sen[k].dove == "roma")
		if not roma.is_empty():
			roma.sort_custom(func(a, b): return (10 if S.sen[a].uff == "console_roma" else 0) + int(S.sen[a].pop) > (10 if S.sen[b].uff == "console_roma" else 0) + int(S.sen[b].pop))
			var g: String = roma[0]
			var serve: int = (18 if S.disordini >= 7 else 13 if S.disordini >= 5 else 7) + 3
			while nuovo[g] < serve and cassa > 4:
				nuovo[g] += 1
				cassa -= 1
	m.applica_tesoro(f, {"tes": nuovo, "cassa": cassa, "dona": dona})
