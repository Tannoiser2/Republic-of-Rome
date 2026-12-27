class_name Solitario
extends RefCounted
## Il Senato del solitario e dei due giocatori (regolamento, capitolo IV):
## coalizione di governo, piano militare automatico, divisione delle spoglie. Niente processi.

const COALIZIONI := [[1], [2, 5], [2, 4], [2, 3], [3, 4, 5], [1, 5], [1, 4], [1, 3], [1, 2]]
## linee guida delle schede ufficiali: ordine delle spoglie
const SPOGLIE := {
	"Imperiali": ["console_campo", "console_roma", "governatore", "censore", "concessione", "agraria"],
	"Plutocrati": ["censore", "concessione", "governatore", "console_roma", "console_campo"],
	"Conservatori": ["console_roma", "censore", "console_campo", "governatore", "concessione"],
	"Populisti": ["console_roma", "console_campo", "censore", "concessione", "agraria", "governatore"]}

static func neutrale(m, f: int) -> bool:
	return m.S.f[f].get("neutrale", "") != "" and m.S.f[f].ia

# ================================================================ la fase del Senato
static func senato(m, sen) -> void:
	var S: Dictionary = m.S
	# 1. coalizione di governo
	var coal: Array = await coalizione(m)
	S.coalizione = coal
	m.nota("Coalizione di governo: %s" % ", ".join(coal.map(func(f): return m.nome_f(f))), "senato")
	# 2. piano militare
	var crisi: bool = in_crisi(m)
	for k in m.vivi():
		if S.sen[k].uff in ["dittatore", "magister"]:
			if S.sen[k].uff == "dittatore":
				S.sen[k].exc = true
			S.sen[k].uff = ""
	if crisi:
		m.nota("Roma è in crisi: dittatore e consoli si scelgono fra i migliori generali", "senato")
		uffici_di_crisi(m)
	# 3. spoglie
	await spoglie(m, sen, coal, crisi)
	if S.fine:
		return
	# Console a vita automatico: unica fazione della coalizione con un senatore da 21 Influenza
	if coal.size() == 1:
		for k in m.in_roma(coal[0]):
			if S.sen[k].inf >= 21 and S.cfl == "":
				m.nota("%s ha 21 Influenza e la sua fazione governa da sola: è candidato Console a vita" % m.nome(k), "cfl")
				await assassinio_automatico(m, sen, k)
				if S.sen.has(k) and S.sen[k].dove == "roma":
					S.cfl = k
					m.nota("%s è Console a vita!" % m.nome(k), "cfl")
				break
	# 4. si arruola e si parte secondo il piano
	await esegui_piano(m, sen)
	sen._chiusura()
	await sen._fine_senato()

static func in_crisi(m) -> bool:
	if m.attive().size() >= 3 or m.S.ribelle != "":
		return true
	for c in m.attive():
		if m.forza_terra(c) > 15:
			return true
	return false

## Coalizione di governo (4.05.2): voti a Roma, graduatoria, prima combinazione maggioritaria della lista
static func coalizione(m) -> Array:
	var S: Dictionary = m.S
	var F: Array = range(S.f.size()).filter(func(f): return not m.vivi(f).is_empty())
	var soldi := func(f): return S.f[f].tesoro + m.vivi(f).reduce(func(a, k): return a + S.sen[k].tes, 0)
	F.sort_custom(func(a, b): return m.voti_f(a) > m.voti_f(b) or (m.voti_f(a) == m.voti_f(b) and soldi.call(a) > soldi.call(b)))
	S.dominanza = F.duplicate()
	var tot := 0
	for f in F:
		tot += m.voti_f(f)
	var serve: int = tot / 2 + 1
	var rifiuti := {}
	for combo in COALIZIONI:
		var membri := []
		for r in combo:
			if r <= F.size():
				membri.append(F[r - 1])
		if membri.size() != combo.size():
			continue
		var v := 0
		for f in membri:
			v += m.voti_f(f)
		if v < serve:
			continue
		var ok := true
		for f in membri:
			if not neutrale(m, f) and not rifiuti.has(f):
				var si: bool = await m.si_no(f, "coalizione", "Entri nella coalizione di governo?", "Coalizione proposta: %s (%d voti su %d). Chi governa si divide le cariche e le concessioni." % [", ".join(membri.map(func(x): return m.nome_f(x))), v, tot], {})
				if not si:
					rifiuti[f] = true
			if rifiuti.has(f):
				ok = false
		if ok:
			return membri
	# tutte le neutrali, oppure il giocatore più forte con chi sceglie
	var neu: Array = F.filter(func(f): return neutrale(m, f))
	var vn := 0
	for f in neu:
		vn += m.voti_f(f)
	if vn >= serve or F.all(func(f): return neutrale(m, f)):
		return neu
	var gioc: Array = F.filter(func(f): return not neutrale(m, f))
	return [gioc[0]] + neu

## nella crisi: dittatore il senatore con più MIL, maestro della cavalleria il successivo
static func uffici_di_crisi(m) -> void:
	var S: Dictionary = m.S
	var L: Array = m.in_roma().filter(func(k): return S.sen[k].f >= 0)
	if L.size() < 2:
		return
	L.sort_custom(func(a, b): return S.sen[a].mil > S.sen[b].mil or (S.sen[a].mil == S.sen[b].mil and S.coalizione.has(S.sen[a].f) and not S.coalizione.has(S.sen[b].f)))
	for k in m.vivi():
		if S.sen[k].uff in ["dittatore", "magister"]:
			S.sen[k].uff = ""
	S.sen[L[0]].uff = "dittatore"
	S.sen[L[0]].inf += 7
	S.sen[L[1]].uff = "magister"
	S.sen[L[1]].inf += 3
	m.nota("%s è Dittatore (+7 Influenza), %s Maestro della cavalleria (+3)" % [m.nome(L[0]), m.nome(L[1])], "ufficio")

# ================================================================ spoglie (4.05.4)
static func spoglie(m, sen, coal: Array, crisi: bool) -> void:
	var S: Dictionary = m.S
	# le vecchie cariche annuali lasciano il posto
	for k in m.vivi():
		var s: Dictionary = S.sen[k]
		if s.uff in ["console_roma", "console_campo", "censore"]:
			if s.uff != "censore":
				s.exc = true
			s.uff = ""
	var vecchi: Array = S.get("ex_consoli_anno", [])
	var da_dare := ["console_roma", "console_campo", "censore"]
	var agraria_obbl := false
	var giri := 0
	var passato := false
	while giri < 40 and not S.fine:
		giri += 1
		for f in coal:
			var resta: Array = da_dare.filter(func(u): return m.ufficio(u) == "")
			# legge agraria obbligatoria se il presidente non è abbastanza popolare
			var pres: String = m.ufficio("dittatore") if m.ufficio("dittatore") != "" else m.ufficio("console_roma")
			agraria_obbl = pres != "" and S.sen[pres].pop < S.disordini and not S.aula.get("agraria_fatta", false) and S.agrarie.filter(func(a): return int(a) == 3).size() < 3
			var voci := _voci(m, f, coal, crisi, vecchi)
			if voci.is_empty():
				if resta.is_empty() and not agraria_obbl:
					passato = true
					break
				continue
			var scelta: Dictionary
			if neutrale(m, f):
				scelta = voci[0]
			else:
				var o := []
				for vv in voci:
					o.append({"t": vv.t, "d": vv.get("d", ""), "c": vv.get("c", ""), "v": vv, "sen": vv.get("k", "")})
				if resta.is_empty() and not agraria_obbl:
					o.append({"t": "Passa (le spoglie finiscono)", "v": {}})
				scelta = await m.scegli(f, "spoglia", "Spoglie della coalizione", "Tocca ai %s scegliere una spoglia." % m.nome_f(f), o)
				if scelta.is_empty():
					passato = true
					break
			await _assegna(m, sen, f, scelta)
		if passato:
			break
		if da_dare.all(func(u): return m.ufficio(u) != "") and S.foro_prov.is_empty() and S.foro_conc.is_empty():
			break
	S.ex_consoli_anno = [m.ufficio("console_roma"), m.ufficio("console_campo")]

## le spoglie che la fazione f può prendere ora, nell'ordine della sua linea guida (per un giocatore tutte)
static func _voci(m, f: int, coal: Array, crisi: bool, vecchi: Array) -> Array:
	var S: Dictionary = m.S
	var gruppo: Array = m.in_roma(f)
	if gruppo.is_empty():
		gruppo = []
	var ordine: Array = SPOGLIE.get(S.f[f].get("neutrale", ""), ["console_roma", "console_campo", "censore", "governatore", "concessione", "agraria"])
	var V := []
	var non_consoli: Array = []
	if not "tradizione" in S.leggi:
		non_consoli = vecchi
	for voce in ordine:
		match voce:
			"console_roma", "console_campo":
				if m.ufficio(voce) != "":
					continue
				var el: Array = m.in_roma(f).filter(func(k): return S.sen[k].uff == "" and not non_consoli.has(k))
				if voce == "console_roma":
					var pop: Array = el.filter(func(k): return S.sen[k].pop >= S.disordini)
					if pop.is_empty():
						# nessuno abbastanza popolare: solo il più popolare della coalizione
						var tutti: Array = []
						for g in coal:
							tutti.append_array(m.in_roma(g).filter(func(k): return S.sen[k].uff == "" and not non_consoli.has(k)))
						tutti.sort_custom(func(a, b): return S.sen[a].pop > S.sen[b].pop)
						pop = el.filter(func(k): return not tutti.is_empty() and k == tutti[0])
					el = pop
				if crisi and not el.is_empty():
					# in crisi solo il migliore generale della fazione
					el.sort_custom(func(a, b): return S.sen[a].mil > S.sen[b].mil or (S.sen[a].mil == S.sen[b].mil and S.sen[a].inf < S.sen[b].inf))
					el = [el[0]]
				if el.is_empty():
					continue
				el.sort_custom(func(a, b): return S.sen[a].inf < S.sen[b].inf)
				V.append({"tipo": voce, "k": el[0], "t": "%s: %s" % ["Cons. Roma" if voce == "console_roma" else "Cons. campo", m.nome(el[0])], "d": "della tua fazione", "c": S.sen[el[0]].carta})
			"censore":
				if m.ufficio("censore") != "":
					continue
				var el: Array = m.in_roma(f).filter(func(k): return S.sen[k].exc and S.sen[k].uff == "")
				if el.is_empty():
					continue
				el.sort_custom(func(a, b): return S.sen[a].inf < S.sen[b].inf)
				V.append({"tipo": "censore", "k": el[0], "t": "Censore: %s" % m.nome(el[0]), "c": S.sen[el[0]].carta})
			"governatore":
				if S.foro_prov.is_empty():
					continue
				var el: Array = m.in_roma(f).filter(func(k): return S.sen[k].uff == "")
				if el.is_empty():
					continue
				el.sort_custom(func(a, b): return m.voti(a) < m.voti(b))
				var P: Array = S.foro_prov.duplicate()
				P.sort_custom(func(a, b): return _valore_prov(m, a) > _valore_prov(m, b))
				V.append({"tipo": "governatore", "k": el[0], "p": P[0], "t": "Governo: %s" % m.C[P[0]].n, "d": "a %s" % m.nome(el[0]), "c": P[0]})
			"concessione":
				if S.foro_conc.is_empty() or m.in_roma(f).is_empty():
					continue
				var el: Array = m.in_roma(f)
				el.sort_custom(func(a, b): return S.sen[a].conc.size() < S.sen[b].conc.size() or (S.sen[a].conc.size() == S.sen[b].conc.size() and S.sen[a].inf > S.sen[b].inf))
				var cc: String = S.foro_conc[0]
				for x in S.foro_conc:
					if int(m.C[x].r) > int(m.C[cc].r):
						cc = x
				if cc == "er33" and S.agrarie.is_empty():
					continue
				V.append({"tipo": "concessione", "k": el[0], "conc": cc, "t": m.C[cc].n, "d": "concessione a %s" % m.nome(el[0]), "c": cc})
			"agraria":
				if S.aula.get("agraria_fatta", false) or m.in_roma(f).size() < 1:
					continue
				var t := 3
				while t > 1 and S.agrarie.filter(func(a): return int(a) == t).size() >= t:
					t -= 1
				if t == 1 and S.agrarie.has(1):
					continue
				if S.tesoro < m.LEGGI_AGRARIE[t].costo + 30:
					continue
				var el: Array = m.in_roma(f)
				el.sort_custom(func(a, b): return S.sen[a].pop < S.sen[b].pop)
				V.append({"tipo": "agraria", "k": el[0], "liv": t, "t": "Legge agraria %s" % ["I", "II", "III"][t - 1], "d": "promotore %s" % m.nome(el[0]), "c": S.sen[el[0]].carta})
	# un giocatore può anche dare le spoglie a senatori di altre fazioni: offriamo le alternative principali
	if not neutrale(m, f):
		var extra := []
		for u in ["console_roma", "console_campo", "censore"]:
			if m.ufficio(u) != "":
				continue
			# per ogni altra fazione il suo senatore meno influente che può avere la carica
			for g in S.f.size():
				if g == f:
					continue
				var cand: Array = m.in_roma(g).filter(func(k): return S.sen[k].uff == "" and not (u != "censore" and non_consoli.has(k)) and not (u == "censore" and not S.sen[k].exc))
				if cand.is_empty():
					continue
				cand.sort_custom(func(a, b): return S.sen[a].inf < S.sen[b].inf)
				var k: String = cand[0]
				extra.append({"tipo": u, "k": k, "t": "%s: %s" % [{"console_roma": "Cons. Roma", "console_campo": "Cons. campo", "censore": "Censore"}[u], m.nome(k)], "d": "dei %s" % m.nome_f(g), "c": S.sen[k].carta})
		V.append_array(extra)
	return V

static func _valore_prov(m, p: String) -> float:
	var tab: Array = m.C[p].d if m.S.prov[p].svil else m.C[p].u
	return float(tab[0][0]) * 3.5 + float(tab[0][1])

static func _assegna(m, sen, f: int, v: Dictionary) -> void:
	var S: Dictionary = m.S
	var k: String = v.k
	match v.tipo:
		"console_roma", "console_campo", "censore":
			S.sen[k].uff = v.tipo
			S.sen[k].inf += 5
			m.nota("%s è %s (+5 Influenza)" % [m.nome(k), {"console_roma": "Console di Roma", "console_campo": "Console sul campo", "censore": "Censore"}[v.tipo]], "ufficio")
		"governatore":
			await sen._manda_governatore(k, v.p)
		"concessione":
			S.foro_conc.erase(v.conc)
			S.sen[k].conc.append(v.conc)
			m.nota("%s riceve la concessione %s" % [m.nome(k), m.C[v.conc].n], "concessione")
		"agraria":
			var L: Dictionary = m.LEGGI_AGRARIE[int(v.liv)]
			S.aula.agraria_fatta = true
			S.agrarie.append(int(v.liv))
			S.disordini = maxi(0, S.disordini - L.dis)
			S.sen[k].pop = mini(9, S.sen[k].pop + L.pro)
			m.nota("%s promuove una legge agraria di tipo %s: disordini %d" % [m.nome(k), ["I", "II", "III"][int(v.liv) - 1], S.disordini], "agraria")
	m.controlla_cfl_automatico()

## 4.07.3: tutte le altre fazioni tirano 1d6 (+1 per Assassino delle neutrali), il più alto tenta
static func assassinio_automatico(m, sen, k: String) -> void:
	var S: Dictionary = m.S
	var best := -1
	var bv := -1
	for f in S.f.size():
		if f == S.sen[k].f or m.in_roma(f).is_empty():
			continue
		var r: int = m.d6()
		if neutrale(m, f):
			r += S.f[f].mano.filter(func(c): return m.C[c].t == "intr" and m.C[c].k == "assassino").size()
		if r > bv:
			bv = r
			best = f
	if best < 0:
		return
	if not neutrale(m, best):
		if not await m.si_no(best, "assassinio_cfl", "Tenti l'assassinio di %s?" % m.nome(k), "Sta per diventare Console a vita. Tocca alla tua fazione tentare l'assassinio.", {"sen": k}):
			return
	var ass: String = m.in_roma(best)[0]
	await sen._assassinio(best, ass, k)

# ================================================================ piano militare (4.05.3)
static func esegui_piano(m, sen) -> void:
	var S: Dictionary = m.S
	var crisi: bool = in_crisi(m)
	var cmd: Array = []
	for u in ["dittatore", "console_campo", "console_roma"]:
		var k: String = m.ufficio(u)
		if k != "" and S.sen[k].dove == "roma":
			cmd.append(k)
	var attive: Array = m.attive().filter(func(c): return m.guerra_attaccabile(c) and not m.vivi().any(func(k): return S.sen[k].cmd == c))
	attive.sort_custom(func(a, b): return _pericolo(m, a) > _pericolo(m, b))
	var bersagli := []
	if crisi:
		if m.attive().size() >= 4:
			var piu_deboli: Array = attive.duplicate()
			piu_deboli.sort_custom(func(a, b): return m.forza_terra(a) < m.forza_terra(b))
			bersagli = piu_deboli.slice(0, m.attive().size() - 3)
		elif S.ribelle != "":
			bersagli = ["ribelle"]
		elif _adeguato(m, attive.slice(0, 3)):
			bersagli = attive.slice(0, 3)
		elif _adeguato(m, attive.slice(0, 2)):
			bersagli = attive.slice(0, 2)
		elif not attive.is_empty():
			var pd: Array = attive.duplicate()
			pd.sort_custom(func(a, b): return m.forza_terra(a) < m.forza_terra(b))
			bersagli = [pd[0]]
	else:
		var pericolose: Array = attive.filter(func(c): return _matching_nel_mazzo(m, c))
		if attive.size() >= 2 and _adeguato(m, attive.slice(0, 2)):
			bersagli = attive.slice(0, 2)
		elif not pericolose.is_empty() and _adeguato(m, [pericolose[0]]):
			bersagli = [pericolose[0]]
		elif not attive.is_empty() and _adeguato(m, [attive[0]]):
			bersagli = [attive[0]]
		else:
			var inatt: Array = m.guerre(["inattiva"]).filter(func(c): return m.guerra_attaccabile(c))
			inatt.sort_custom(func(a, b): return _pericolo(m, a) > _pericolo(m, b))
			if not inatt.is_empty() and _adeguato(m, [inatt[0]]):
				bersagli = [inatt[0]]
	bersagli = bersagli.slice(0, cmd.size())
	# arruolamento: quanto serve al piano, altrimenti 10 legioni e 5 flotte senza guerre
	var serve_l := 0
	var serve_f := 0
	for c in bersagli:
		var a: Dictionary = _adeguata(m, c)
		serve_l += a.leg
		serve_f += a.flo
	if bersagli.is_empty() and m.attive().is_empty():
		serve_l = 10
		serve_f = 5
	var dl: int = maxi(0, serve_l - m.n_leg("roma"))
	var df: int = maxi(0, serve_f - m.n_flo("roma"))
	var puo: bool = not S.noreclute and (S.carenza == 0 or crisi)
	if puo and dl + df > 0:
		var cu: int = m.costo_unita()
		# senza rischiare la bancarotta l'anno dopo (guerre, mantenimento, leggi agrarie)
		var fisse: int = 20 * (m.attive().size() + bersagli.filter(func(c): return c != "ribelle" and S.guerre[c].stato == "inattiva").size())
		for x in S.agrarie:
			fisse += m.LEGGI_AGRARIE[int(x)].costo
		var unita: int = m.esistenti_leg() + m.esistenti_flo()
		var deficit: int = maxi(0, fisse + 2 * unita - (100 + 3 * S.prov.size()))
		var max_u: int = maxi(0, (S.tesoro - deficit - 25) / (cu + 2))
		var nf: int = mini(df, max_u)
		var nl: int = mini(dl, max_u - nf)
		if nl + nf > 0:
			sen.arruola(nl, nf)
	# partenze: il comandante più forte contro la guerra più grande; le legioni in più metà con lui
	var liberi_l: int = m.n_leg("roma")
	var assegnate := 0
	for c in bersagli:
		var a: Dictionary = _adeguata(m, c)
		assegnate += a.leg
	var avanzo: int = maxi(0, liberi_l - assegnate) / 2
	cmd.sort_custom(func(a, b): return m.mil_comandante(a) > m.mil_comandante(b))
	for i in bersagli.size():
		var c: String = bersagli[i]
		var k: String = cmd[i]
		var a: Dictionary = _adeguata(m, c)
		var nl: int = mini(m.n_leg("roma"), a.leg + (avanzo if i == 0 else 0))
		var nf: int = mini(m.n_flo("roma"), a.flo)
		if nl == 0 and c == "ribelle":
			continue
		if nf < (0 if c == "ribelle" else m.appoggio(c)):
			continue
		_parti(m, sen, k, c, nl, nf)

static func _pericolo(m, c: String) -> float:
	var v: float = m.forza_terra(c) + m.forza_mare(c)
	if _matching_nel_mazzo(m, c):
		v += 10
	return v
static func _matching_nel_mazzo(m, c: String) -> bool:
	for x in m.S.mazzo:
		if m.C[x].t in ["guerra", "capo"] and m.C[x].get("serie", "") == m.C[c].serie:
			return true
	return false
## forza adeguata: legioni pari alla forza di terra, flotte per l'appoggio (o pari alla forza navale)
static func _adeguata(m, c: String) -> Dictionary:
	if c == "ribelle":
		return {"leg": m.senato_obj._forza_ribelle(), "flo": 0}
	var mare: int = m.forza_mare(c)
	return {"leg": m.forza_terra(c), "flo": maxi(m.appoggio(c), mare)}
static func _adeguato(m, L: Array) -> bool:
	if L.is_empty():
		return false
	var l := 0
	var f := 0
	for c in L:
		var a: Dictionary = _adeguata(m, c)
		l += a.leg
		f += a.flo
	var cu: int = m.costo_unita()
	var mancano: int = maxi(0, l - m.n_leg("roma")) + maxi(0, f - m.n_flo("roma"))
	return mancano * (cu + 2) <= m.S.tesoro - 40 and (mancano == 0 or not m.S.noreclute)

static func _parti(m, sen, k: String, c: String, nl: int, nf: int) -> void:
	var S: Dictionary = m.S
	sen._sposta(nl, nf, "roma", "g:" + k)
	var s: Dictionary = S.sen[k]
	s.dove = "campo"
	s.cmd = c
	if c != "ribelle" and S.guerre[c].stato in ["inattiva", "imminente"]:
		S.guerre[c].stato = "attiva"
	if s.uff == "dittatore":
		var mh: String = m.ufficio("magister")
		if mh != "":
			S.sen[mh].dove = "campo"
			S.sen[mh].cmd = "con:" + k
	if not S.has("ordine_invii"):
		S.ordine_invii = []
	S.ordine_invii.append(k)
	S.aula.nuovi_cmd.append(k)
	m.nota("Piano militare: %s parte contro %s con %d legioni e %d flotte" % [m.nome(k), "il ribelle" if c == "ribelle" else "la " + m.C[c].n, nl, nf], "guerra")
