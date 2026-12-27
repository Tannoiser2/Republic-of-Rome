class_name Province
extends RefCounted
## Regola avanzata 2.02: guerre provinciali, forze locali, guarnigioni,
## e gli eventi che le riguardano (Incursioni barbariche, Disordini interni, Pretendente).

## [terra, mare, tasse locali, max eserciti, max flotte] del lato in uso
static func dati(m, p: String) -> Array:
	var c: Dictionary = m.C[p]
	return c.fd if m.S.prov[p].svil else c.fu
static func guarnigione(m, p: String) -> int:
	return m.S.leg.filter(func(l): return l.loc == "p:" + p).size()
static func eserciti(m, p: String) -> int:
	return int(m.S.prov[p].get("eser", 0))
static func flotte(m, p: String) -> int:
	return int(m.S.prov[p].get("flot", 0))
## una provincia è attaccata se una guerra attiva la nomina fra quelle che attacca
static func attaccata(m, p: String) -> bool:
	for c in m.attive():
		if p in m.C[c].get("attacca", []):
			return true
	return false
## niente spoglie, tasse e sviluppo: attaccata, saccheggiata dai barbari o in disordine
static func ferma(m, p: String) -> bool:
	var pr: Dictionary = m.S.prov[p]
	return attaccata(m, p) or int(pr.get("ferma", -1)) == m.S.turno
## forza di terra della provincia in battaglia: base + guarnigione + eserciti locali (metà senza guarnigione) + MIL del governatore
static func forza(m, p: String) -> int:
	var g: int = guarnigione(m, p)
	var e: int = eserciti(m, p)
	var f: int = int(dati(m, p)[0]) + g + (e if g > 0 else (e + 1) / 2)
	var gv: String = m.S.prov[p].gov
	if gv != "":
		f += m.S.sen[gv].mil
	return f

# ---------------------------------------------------------------- inizio delle rendite: barbari e disordini
static func inizio_rendite(m) -> void:
	var S: Dictionary = m.S
	var nb: int = int(S.eventi.get("barbari", 0))
	if nb > 0:
		S.eventi.erase("barbari")
		for p in S.prov.keys():
			if not m.C[p].get("fr", false) or S.prov[p].gov == "" or S.sen[S.prov[p].gov].rib:
				continue
			var d: Array = m.dadi(2)
			var gv: String = S.prov[p].gov
			var r: int = d[0] + d[1] + int(dati(m, p)[0]) + 2 * guarnigione(m, p) + S.sen[gv].mil
			var soglia: int = 15 if nb == 1 else 17
			if r > soglia:
				m.nota("Incursioni barbariche: la %s resiste (%d)" % [m.C[p].n, r], "evento")
				continue
			m.nota("Incursioni barbariche: la %s è travolta (%d)! Niente rendite quest'anno" % [m.C[p].n, r], "evento")
			S.prov[p].ferma = S.turno
			if S.prov[p].svil and not m.C[p].sempre:
				S.prov[p].svil = false
				m.nota("La %s torna non sviluppata" % m.C[p].n)
			var nero: int = d[0]
			var persi := 0
			for l in S.leg:
				if l.loc == "p:" + p and persi < nero:
					l.loc = "pool"
					l.vet = false
					l.fed = ""
					persi += 1
			if persi > 0:
				m.nota("La guarnigione perde %d legioni" % persi)
			await m.uccidi_gettoni(nero, "incursione barbarica", func(k): return k == gv)
	var nd: int = int(S.eventi.get("disordini", 0))
	if nd > 0:
		S.eventi.erase("disordini")
		for p in S.prov.keys():
			if S.prov[p].svil or S.prov[p].gov == "" or S.sen[S.prov[p].gov].rib:
				continue
			S.prov[p].ferma = S.turno
			var r: int = m.d6() + guarnigione(m, p)
			if r > (4 if nd == 1 else 5):
				m.nota("Disordini interni: la %s non rende ma resta fedele (%d)" % [m.C[p].n, r], "evento")
			else:
				m.nota("Disordini interni: la %s si ribella (%d)!" % [m.C[p].n, r], "evento")
				await rivolta(m, p, true)

## la provincia si ribella e diventa una guerra attiva con la sua forza stampata
static func rivolta(m, p: String, uccidi: bool) -> void:
	var S: Dictionary = m.S
	if not S.prov.has(p):
		return
	var gv: String = S.prov[p].gov
	for l in S.leg:
		if l.loc == "p:" + p:
			if uccidi:
				l.loc = "pool"
				l.vet = false
				l.fed = ""
			else:
				l.loc = "roma"
	if gv != "" and S.sen.has(gv):
		S.prov[p].gov = ""
		if uccidi:
			await m.morte(gv, "ucciso nella rivolta della provincia")
		elif S.sen[gv].dove != "morto":
			S.sen[gv].dove = "roma" if S.sen[gv].f >= 0 else "foro"
	S.prov.erase(p)
	S.foro_prov.erase(p)
	var cid: String = p + "r"
	m._metti_guerra(cid, "attiva")
	m.nota("La provincia %s in rivolta è ora una guerra attiva" % m.C[p].n, "guerra")

# ---------------------------------------------------------------- tasse locali e forze provinciali
static func tasse_locali(m) -> void:
	await _tasse_locali(m)
static func _tasse_locali(m) -> void:
	var S: Dictionary = m.S
	var riassunto := []
	for p in S.prov.keys():
		var pr: Dictionary = S.prov[p]
		if pr.gov == "" or ferma(m, p) or S.sen[pr.gov].rib:
			continue
		var dt: Array = dati(m, p)
		var n: int = int(dt[2]) / 10
		var e: int = eserciti(m, p)
		var f: int = flotte(m, p)
		var fatte := 0
		var gf: int = S.sen[pr.gov].f
		var posto_e: int = maxi(0, int(dt[3]) - e)
		var posto_f: int = maxi(0, int(dt[4]) - f)
		if gf >= 0 and posto_e > 0 and posto_f > 0 and n > 0:
			# il governatore di una fazione sceglie quanti eserciti; il resto in flotte
			var ne: int = await m.numero(gf, "prov_eserciti", "Forze della %s" % m.C[p].n, "Le tasse locali pagano %d unità: quanti eserciti? Le altre saranno flotte (eserciti %d/%d, flotte %d/%d)." % [mini(n, posto_e + posto_f), e, int(dt[3]), f, int(dt[4])], maxi(0, mini(n, posto_e + posto_f) - posto_f), mini(n, posto_e), {"prov": p})
			var nf: int = mini(posto_f, mini(n, posto_e + posto_f) - ne)
			e += ne
			f += nf
			fatte = ne + nf
			n = 0
		while n > 0 and (e < int(dt[3]) or f < int(dt[4])):
			# eserciti e flotte in parti uguali, gli eserciti per primi
			if e < int(dt[3]) and (e <= f or f >= int(dt[4])):
				e += 1
			else:
				f += 1
			n -= 1
			fatte += 1
		pr.eser = e
		pr.flot = f
		if fatte > 0:
			riassunto.append("%s +%d" % [m.C[p].n, fatte])
	if not riassunto.is_empty():
		m.nota("Forze provinciali armate con le tasse locali: " + ", ".join(riassunto))

# ---------------------------------------------------------------- fine del combattimento: le province attaccate si difendono
static func difese(m, combattute: Dictionary) -> void:
	var S: Dictionary = m.S
	var L: Array = m.attive().filter(func(c): return not m.C[c].get("attacca", []).is_empty() and not combattute.get(c, false))
	m._mescola(L)
	for c in L:
		if not S.guerre.has(c) or S.fine:
			continue
		var p := ""
		for x in m.C[c].attacca:
			if S.prov.has(x) and (S.prov[x].gov == "" or not S.sen[S.prov[x].gov].rib):
				p = x
				break
		if p == "":
			continue
		await _battaglia(m, p, c, combattute)

static func _battaglia(m, p: String, c: String, combattute: Dictionary) -> void:
	var S: Dictionary = m.S
	var gv: String = S.prov[p].gov
	var dt: Array = dati(m, p)
	var mare: int = m.forza_mare(c)
	var navale_ok: bool = mare == 0 or int(dt[1]) + flotte(m, p) >= m.appoggio(c)
	var fz: int = forza(m, p)
	var nem: int = m.forza_terra(c)
	if mare > 0 and int(dt[1]) + flotte(m, p) == 0:
		m.nota("La %s non ha flotte per difendersi dalla %s" % [m.C[p].n, m.C[c].n], "battaglia")
		await _sconfitta(m, p, c, gv)
		return
	if mare > 0 and not S.guerre[c].vn:
		# prima la battaglia navale: flotte della provincia + forza navale stampata + MIL del governatore
		var fn: int = int(dt[1]) + flotte(m, p) + (S.sen[gv].mil if gv != "" else 0)
		var dn: Array = m.dadi(3)
		S.dado = dn
		var tn: int = dn[0] + dn[1] + dn[2] + fn - mare - m.presagi()
		var en: String = m.CRT[clampi(tn, 3, 18)][0]
		m.nota("Battaglia navale della %s contro la %s: forza %d contro %d = %d: %s" % [m.C[p].n, m.C[c].n, fn, mare, tn, {"S": "SCONFITTA", "P": "PAREGGIO", "V": "VITTORIA"}[en]], "battaglia")
		var pn: int = int(m.CRT[clampi(tn, 3, 18)][2]) if en != "V" else 0
		S.prov[p].flot = maxi(0, flotte(m, p) - pn)
		if en == "S":
			await _sconfitta(m, p, c, gv)
			return
		if en == "V":
			S.guerre[c].vn = true
			combattute[c] = true
			m.nota("Vittoria navale della provincia: la guerra è combattuta per quest'anno")
		return
	var d: Array = m.dadi(3)
	S.dado = d
	var nat: int = d[0] + d[1] + d[2]
	var tot: int = nat + fz - nem - m.presagi()
	var tipo: String = m.CRT[clampi(tot, 3, 18)][0]
	if m.C[c].D.has(nat): tipo = "D"
	elif m.C[c].S.has(nat): tipo = "T"
	if tipo == "V" and not navale_ok:
		tipo = "P"
	var nomi := {"S": "SCONFITTA", "D": "DISASTRO", "T": "STALLO", "P": "PAREGGIO", "V": "VITTORIA"}
	m.nota("La %s si difende dalla %s: forza %d contro %d, dadi %d = %d: %s" % [m.C[p].n, m.C[c].n, fz, nem, nat, tot, nomi[tipo]], "battaglia")
	var perdite: int = 0 if tipo == "V" else (int(m.CRT[clampi(tot, 3, 18)][1]) if tipo in ["S", "P"] else (eserciti(m, p) + guarnigione(m, p) + 1) / 2)
	_perdite(m, p, mini(perdite, 40))
	if tipo in ["S", "D"]:
		await _sconfitta(m, p, c, gv)
		return
	if gv != "" and S.sen.has(gv) and perdite > 0:
		await m.uccidi_gettoni(mini(perdite, 6), "battaglia nella provincia", func(k): return k == gv)
	if tipo == "V" and S.guerre.has(c):
		combattute[c] = true
		var matching := false
		for x in m.attive():
			if x != c and m.C[x].serie == m.C[c].serie:
				matching = true
		if gv != "" and S.sen.has(gv) and S.sen[gv].dove != "morto":
			var g: int = int(m.C[c].land) / 2
			S.sen[gv].inf += g
			S.sen[gv].pop = mini(9, S.sen[gv].pop + g)
			m.nota("%s respinge la %s (+%d Influenza e Popolarità)" % [m.nome(gv), m.C[c].n, g], "vittoria")
		if matching or not S.guerre[c].capi.is_empty():
			# torna fra le prime sei carte del mazzo
			S.guerre.erase(c)
			S.ordine_guerre.erase(c)
			var pos: int = maxi(0, S.mazzo.size() - 1 - m.rng.randi_range(0, 5))
			S.mazzo.insert(pos, c)
			m.nota("La %s si ritira e tornerà fra le prossime carte" % m.C[c].n, "guerra")
		else:
			S.guerre[c].stato = "inattiva"
			m.nota("La %s torna inattiva" % m.C[c].n, "guerra")

static func _perdite(m, p: String, n: int) -> void:
	var S: Dictionary = m.S
	var pr: Dictionary = S.prov[p]
	var g: int = guarnigione(m, p)
	while n > 0 and (int(pr.get("eser", 0)) > 0 or g > 0):
		# due eserciti locali per perdita, poi una legione della guarnigione (con guarnigione valgono uno)
		var e: int = int(pr.get("eser", 0))
		if e > 0:
			pr.eser = maxi(0, e - (1 if g > 0 else 2))
		elif g > 0:
			for l in S.leg:
				if l.loc == "p:" + p:
					l.loc = "pool"
					l.vet = false
					l.fed = ""
					break
			g -= 1
		n -= 1

static func _sconfitta(m, p: String, c: String, gv: String) -> void:
	var S: Dictionary = m.S
	var forze: int = eserciti(m, p) + flotte(m, p)
	var base: int = int(dati(m, p)[0])
	for l in S.leg:
		if l.loc == "p:" + p:
			l.loc = "roma"
	S.prov[p].gov = ""
	S.prov.erase(p)
	S.foro_prov.erase(p)
	var g: Dictionary = S.guerre[c]
	if not g.has("alleate"):
		g.alleate = []
	g.alleate.append({"p": p, "forza": base + forze})
	m.nota("La %s passa con il nemico: la %s guadagna %d di forza" % [m.C[p].n, m.C[c].n, base + forze], "guerra")
	if gv != "" and S.sen.has(gv) and S.sen[gv].dove != "morto":
		await m.morte(gv, "ucciso difendendo la provincia")

## le province alleate tornano nel Foro, non sviluppate, quando la guerra è vinta da un comandante romano
static func libera_alleate(m, c: String) -> void:
	var S: Dictionary = m.S
	if not S.guerre.has(c):
		return
	for a in S.guerre[c].get("alleate", []):
		m.foro_obj.crea_provincia(a.p)
		if S.prov.has(a.p):
			S.prov[a.p].svil = bool(m.C[a.p].sempre)

# ---------------------------------------------------------------- Pretendente
## quando arriva la prossima guerra attiva, una provincia a caso si ribella
static func pretendente(m) -> void:
	var S: Dictionary = m.S
	var n: int = int(S.eventi.get("pretendente", 0))
	if n == 0:
		return
	var L: Array = S.prov.keys().filter(func(p): return S.prov[p].gov != "" and not S.sen[S.prov[p].gov].rib)
	if L.is_empty():
		return
	S.eventi.erase("pretendente")
	var p: String = L[m.rng.randi_range(0, L.size() - 1)]
	m.nota("Un pretendente si leva nella %s!" % m.C[p].n, "evento")
	if n >= 2:
		await rivolta(m, p, true)
		return
	var gv: String = S.prov[p].gov
	var d: Array = m.dadi(3)
	S.dado = d
	var fz: int = guarnigione(m, p) + S.sen[gv].mil
	var dt: Array = dati(m, p)
	var tot: int = d[0] + d[1] + d[2] + fz - int(dt[0]) - int(dt[1]) - m.presagi()
	var tipo: String = m.CRT[clampi(tot, 3, 18)][0]
	m.nota("%s affronta il pretendente: forza %d contro %d, risultato %d" % [m.nome(gv), fz, int(dt[0]) + int(dt[1]), tot], "battaglia")
	if tipo == "V":
		m.nota("Il pretendente è sconfitto: la %s resta romana" % m.C[p].n, "vittoria")
		return
	for l in S.leg:
		if l.loc == "p:" + p:
			l.loc = "roma"
	S.prov[p].gov = ""
	await m.morte(gv, "ucciso dal pretendente")
	await rivolta(m, p, false)
