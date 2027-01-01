class_name Combattimento
extends RefCounted
## VI. Combattimento (1.10) e guerra civile (1.11).

static func battaglia(m, k: String, cid: String, usati: Dictionary, combattute: Dictionary) -> void:
	var S: Dictionary = m.S
	var loc := "g:" + k
	if not S.guerre.has(cid) or S.sen[k].dove != "campo":
		return
	var g: Dictionary = S.guerre[cid]
	if cid == "lr07":
		await cleopatra(m, k)
	if m.n_flo(loc) < m.appoggio(cid):
		m.nota("%s non ha abbastanza flotte di appoggio e non combatte" % m.nome(k))
		return
	if m.forza_mare(cid) > 0:
		if m.n_flo(loc) == 0:
			return
		var e: String = await _scontro(m, k, cid, true, usati)
		combattute[cid] = combattute.get(cid, false) or (S.guerre.has(cid) and (m.n_flo(loc) > 0 or S.guerre[cid].vn))
		if e != "V" or not S.guerre.has(cid) or S.sen[k].dove != "campo":
			return
		if m.n_leg(loc) == 0 or m.n_flo(loc) < m.appoggio(cid):
			return
	if m.n_leg(loc) == 0:
		return
	await _scontro(m, k, cid, false, usati)
	if S.guerre.has(cid):
		combattute[cid] = m.n_leg("g:" + k) > 0 and m.n_flo("g:" + k) >= m.appoggio(cid) and S.sen[k].dove == "campo"
	else:
		combattute[cid] = true

## Cleopatra VII: chi la tiene in mano la gioca prima della battaglia contro la Guerra Alessandrina
static func cleopatra(m, k: String) -> void:
	var S: Dictionary = m.S
	if S.has("cleopatra"):
		return
	for f in m.giro():
		if not S.f[f].mano.has("lr13"):
			continue
		var o := [{"t": "Tienila in mano", "v": ""}, {"t": "Con %s" % m.nome(k), "d": "+3 Militare finché dura la guerra, %s riceve 50 talenti e perde 5 Popolarità" % m.nome(k), "c": "lr13", "v": "roma"}, {"t": "Con l'Egitto", "d": "Cleopatra diventa un capo nemico: +3 alla Guerra Alessandrina", "c": "lr13", "v": "egitto"}]
		var v: String = await m.scegli(f, "cleopatra", "Cleopatra VII", "%s sta per affrontare la Guerra Alessandrina. Puoi giocare Cleopatra." % m.nome(k), o, {"sen": k})
		if v == "":
			continue
		S.f[f].mano.erase("lr13")
		if v == "roma":
			S.cleopatra = k
			S.sen[k].tes += 50
			S.sen[k].pop = maxi(-9, S.sen[k].pop - 5)
			m.nota("Cleopatra si allea con %s: +3 Militare, 50 talenti e uno scandalo a Roma (-5 Popolarità)" % m.nome(k), "guerra")
		else:
			S.cleopatra = "egitto"
			S.guerre.lr07.capi.append("lr13")
			m.nota("Cleopatra guida l'Egitto contro Roma (+3)", "guerra")
		return

static func _annulla(m, k: String, cid: String) -> bool:
	var s: Dictionary = m.S.sen[k]
	if s.sta == "":
		return false
	var dote: String = m.C[s.sta].dote
	var sr: String = m.C[cid].serie
	match dote:
		"punica": return sr == "punica"
		"macedonica": return sr == "macedonica"
		"emiliano": return (sr == "punica" and int(m.C[cid].num) == 3) or sr == "spagnola"
		"mario": return sr == "giugurtina"
	return false

## una battaglia: restituisce "S" sconfitta, "D" disastro, "T" stallo, "P" pareggio, "V" vittoria
static func _scontro(m, k: String, cid: String, mare: bool, usati: Dictionary) -> String:
	var S: Dictionary = m.S
	var loc := "g:" + k
	var nemico: int = m.forza_mare(cid) if mare else m.forza_terra(cid)
	var forza: int = m.forza_attacco(k, mare)
	var d: Array = m.dadi(3)
	S.dado = d
	var nat: int = d[0] + d[1] + d[2]
	var mod := 0
	if S.eventi.has("alleatodiserta") and nat % 2 == 0:
		mod -= d[0]
	if S.eventi.has("nemicodiserta") and nat % 2 == 1:
		mod += mini(d[0], nemico)
	var tot: int = nat + forza - nemico + mod - m.presagi()
	var u: Array = usati.get(cid, [])
	var tipo := ""
	var Ds: Array = [] if _annulla(m, k, cid) else m.C[cid].D.duplicate()
	var Ss: Array = [] if _annulla(m, k, cid) else m.C[cid].S.duplicate()
	for l in S.guerre[cid].capi:
		Ds.append_array(m.C[l].D)
		Ss.append_array(m.C[l].S)
	if Ds.has(nat) and not u.has(nat):
		tipo = "D"
	elif Ss.has(nat) and not u.has(nat):
		tipo = "T"
	if tipo != "":
		u.append(nat)
		usati[cid] = u
	var esito: Array
	if tipo == "":
		esito = m.CRT[clampi(tot, 3, 18)]
		tipo = esito[0]
	var nl: int = m.n_leg(loc)
	var nf: int = m.n_flo(loc)
	var pl := 0
	var pf := 0
	match tipo:
		"D":
			pl = (nl + 1) / 2
			pf = (nf + 1) / 2
		"T":
			pl = (nl + 3) / 4
			pf = (nf + 3) / 4
		_:
			pl = mini(nl, esito[1])
			pf = mini(nf, esito[2])
	# il Temporeggiatore dimezza le perdite (non se è Maestro della cavalleria)
	if S.sen[k].sta != "" and m.C[S.sen[k].sta].dote == "fabio" and S.sen[k].uff != "magister":
		pl = (pl + 1) / 2
		pf = (pf + 1) / 2
	var nomi := {"S": "SCONFITTA", "D": "DISASTRO", "T": "STALLO", "P": "PAREGGIO", "V": "VITTORIA"}
	var testo := "%s contro la %s (%s): forza %d contro %d, dadi %d%s = %d: %s" % [m.nome(k), m.C[cid].n, "battaglia navale" if mare else "battaglia", forza, nemico, nat, (" (%+d)" % mod) if mod != 0 else "", tot, nomi[tipo]]
	m.nota(testo, "battaglia")
	m.regia({"k": "battaglia", "cmd": k, "guerra": cid, "mare": mare, "esito": tipo, "forza": forza, "nemico": nemico, "pl": pl})
	S.ultima_battaglia = {"k": k, "c": cid, "mare": mare, "forza": forza, "nemico": nemico, "dadi": d, "tot": tot, "esito": tipo, "pl": pl, "pf": pf, "n": S.log.size()}
	if tipo == "S":
		_perdi(m, loc, pl, pf, true)
		m.nota("Perse %s legioni e %s flotte" % ["tutte le" if pl >= 99 else str(mini(pl, nl)), "tutte le" if pf >= 99 else str(mini(pf, nf))])
		var s: Dictionary = S.sen[k]
		for l in S.leg:
			if l.loc == loc: l.loc = "w:" + cid
		for l in S.flo:
			if l.loc == loc: l.loc = "w:" + cid
		var mh: String = m.ufficio("magister") if s.uff == "dittatore" else ""
		await m.morte(k, "ucciso in battaglia")
		if mh != "" and S.sen.has(mh) and S.sen[mh].dove == "campo":
			await m.morte(mh, "ucciso in battaglia")
		S.disordini += 2
		m.nota("Disordini +2 per la sconfitta: %d" % S.disordini, "disordini")
		IA.battuta(m, S.sen[k].f if S.sen.has(k) else -1, "sconfitta")
		return "S"
	var vere: int = _perdi(m, loc, pl, pf, false)
	if pl > 0 or pf > 0:
		m.nota("Perse %d legioni e %d flotte" % [pl, pf])
	# popolarità: -1 ogni 2 legioni perse
	if pl >= 2:
		S.sen[k].pop = maxi(-9, S.sen[k].pop - pl / 2)
	if tipo == "D":
		S.disordini += 1
	# veterani
	if not mare and tipo in ["T", "P", "V", "D"] and tipo != "D":
		for l in m.leg_a(loc):
			if not l.vet:
				l.vet = true
				l.fed = k
				m.nota("Una legione diventa veterana, fedele a %s" % m.nome(k))
				break
	# il comandante può morire o essere catturato
	var gett: Array = m.estrai_gettoni(pl + pf)
	var colpiti := []
	for x in gett:
		var kk: String = m._sen_con_numero(x)
		if kk != "" and (kk == k or (S.sen[kk].uff == "magister" and S.sen[kk].dove == "campo" and S.sen[k].uff == "dittatore")):
			colpiti.append(kk)
	for kk in colpiti:
		if gett.size() >= 2 and tipo != "V":
			await _cattura(m, kk, cid)
		else:
			await m.morte(kk, "caduto in battaglia")
	if not S.sen.has(k) or S.sen[k].dove == "morto" or S.sen[k].prig:
		for l in S.leg:
			if l.loc == loc: l.loc = "w:" + cid if S.guerre.has(cid) and tipo != "V" else "roma"
		for l in S.flo:
			if l.loc == loc: l.loc = "w:" + cid if S.guerre.has(cid) and tipo != "V" else "roma"
	if tipo != "V":
		if S.sen.has(k) and S.sen[k].dove == "campo":
			S.sen[k].exc = true
		return tipo
	# vittoria
	S.disordini = maxi(0, S.disordini - 1)
	var guad: int = (int(m.C[cid].nav if mare else m.C[cid].land) + 1) / 2
	if S.sen.has(k) and S.sen[k].dove != "morto":
		S.sen[k].inf += guad
		S.sen[k].pop = mini(9, S.sen[k].pop + guad)
		m.nota("%s guadagna %d Influenza e Popolarità" % [m.nome(k), guad])
		IA.battuta(m, S.sen[k].f, "vittoria")
	if mare:
		S.guerre[cid].vn = true
		m.nota("Vittoria navale: la flotta nemica è distrutta", "guerra")
		if m.n_leg(loc) == 0 and S.sen.has(k) and S.sen[k].dove == "campo":
			_torna(m, k)
		return "V"
	await vinci_guerra(m, cid, k)
	return "V"

static func _perdi(m, loc: String, pl: int, pf: int, tutto: bool) -> int:
	var L: Array = m.leg_a(loc)
	L.shuffle()
	for i in mini(pl, L.size()):
		L[i].loc = "pool"
		L[i].vet = false
		L[i].fed = ""
	var F: Array = m.flo_a(loc)
	for i in mini(pf, F.size()):
		F[i].loc = "pool"
	return mini(pl, L.size()) + mini(pf, F.size())

static func _cattura(m, k: String, cid: String) -> void:
	var S: Dictionary = m.S
	var s: Dictionary = S.sen[k]
	var riscatto: int = maxi(10, 2 * s.inf)
	m.nota("%s è fatto prigioniero! Riscatto: %d talenti" % [s.n, riscatto], "morte")
	var cassa: int = s.tes + S.f[s.f].tesoro
	if cassa >= riscatto and await m.si_no(s.f, "riscatto", "Paghi il riscatto di %s?" % s.n, "Servono %d talenti dal suo tesoro e dalla cassa della fazione. Se non paghi resta prigioniero e muore quando la guerra finisce." % riscatto, {"sen": k}):
		var da: int = mini(s.tes, riscatto)
		s.tes -= da
		S.f[s.f].tesoro -= riscatto - da
		m.nota("I %s pagano il riscatto: %s torna a Roma" % [m.nome_f(s.f), s.n])
		_torna(m, k)
		return
	s.prig = true
	s.dove = "prigione"
	s.prig_di = cid

static func _torna(m, k: String) -> void:
	var S: Dictionary = m.S
	for l in S.leg:
		if l.loc == "g:" + k: l.loc = "roma"
	for l in S.flo:
		if l.loc == "g:" + k: l.loc = "roma"
	S.sen[k].dove = "roma"
	S.sen[k].cmd = ""
	S.sen[k].prig = false

static func vinci_guerra(m, cid: String, k: String) -> void:
	var S: Dictionary = m.S
	var c: Dictionary = m.C[cid]
	var riv = c.get("riv")
	var e_rivolta: bool = int(c.bottino) == 0 or (riv != null and S.prov.has(riv))
	if not e_rivolta:
		S.tesoro += int(c.bottino)
		m.nota("La %s è vinta! Bottino di guerra: %d talenti" % [c.n, int(c.bottino)], "vittoria")
	else:
		m.nota("La %s è domata" % c.n, "vittoria")
	for l in S.guerre[cid].capi:
		if S.get("rifugio", 0) > 0:
			S.rifugio = 0
			S.capi_curia.append(l)
			m.nota("%s trova rifugio" % m.C[l].n)
		else:
			S.capi_curia.append(l)
	if cid == "lr07":
		S.erase("cleopatra")
		S.capi_curia.erase("lr13")
	Province.libera_alleate(m, cid)
	S.guerre.erase(cid)
	S.ordine_guerre.erase(cid)
	if c.get("x", "") != "rivolta":
		S.scarti.append(cid)
	S.vinte = S.get("vinte", []) + [cid]
	# altri comandanti sulla stessa guerra tornano a Roma
	for x in m.vivi():
		if x != k and S.sen[x].dove == "campo" and S.sen[x].cmd == cid:
			_torna(m, x)
		if S.sen[x].prig and S.sen[x].get("prig_di", "") == cid:
			await m.morte(x, "prigioniero ucciso a fine guerra")
	if S.sen.has(k) and S.sen[k].dove == "campo":
		S.sen[k].vinto = S.turno
		S.sen[k].cmd = "vinta"
	if c.get("x", "") == "bitinia":
		if not S.prov.has("p03"):
			m.foro_obj.crea_provincia("p03")
		if S.prov.has("p03") and not S.prov.p03.svil:
			S.prov.p03.svil = true
			m.nota("La Bithynia diventa una provincia sviluppata", "provincia")
	for p in c.crea:
		if c.get("x", "") == "entrambe":
			var altra := false
			for x in S.ordine_guerre:
				if m.C[x].serie == c.serie:
					altra = true
			if altra or not (S.vinte.filter(func(z): return m.C[z].serie == c.serie).size() >= 2):
				continue
		m.foro_obj.crea_provincia(p)

# ---------------------------------------------------------------- Rivoluzione: deporre il comando o ribellarsi
static func dichiarazioni(m) -> void:
	var S: Dictionary = m.S
	if m.avanzate() and S.ribelle == "":
		await governatori_ribelli(m)
		if S.ribelle != "":
			return
	for f in m.giro():
		for k in m.vivi(f):
			var s: Dictionary = S.sen[k]
			if int(s.get("vinto", -1)) != S.turno or s.dove != "campo":
				continue
			var nl: int = m.n_leg("g:" + k)
			var ok := false
			if S.ribelle == "" and nl > 0 and S.turno > 0:
				ok = await m.si_no(f, "ribellione", "%s marcia su Roma?" % s.n, "%s ha vinto e comanda %d legioni. Può deporre il comando o ribellarsi: le legioni lo seguono con %d o più sul dado (le veterane fedeli sempre). Se il Senato non lo ferma, vince la partita; se perde, muore." % [s.n, nl, m.fedelta()], {"sen": k})
			if not ok and "manilia" in S.leggi and nl > 0 and S.ribelle == "":
				var o := [{"t": "Torna a Roma", "v": ""}]
				for c in m.guerre(["attiva", "nonpers", "inattiva", "imminente"]):
					if m.n_flo("g:" + k) >= m.appoggio(c):
						o.append({"t": "Marcia contro la %s" % m.C[c].n, "d": "forza %d" % m.forza_terra(c), "c": c, "v": c})
				if o.size() > 1:
					var c: String = await m.scegli(f, "manilia", "Legge Manilia", "%s ha vinto: con la Legge Manilia può portare l'esercito contro un'altra guerra senza chiedere al Senato." % s.n, o, {"sen": k})
					if c != "":
						s.cmd = c
						s.erase("vinto")
						if S.guerre[c].stato in ["inattiva", "imminente"]:
							S.guerre[c].stato = "attiva"
						m.nota("%s porta l'esercito contro la %s (Legge Manilia)" % [s.n, m.C[c].n], "guerra")
						continue
			if ok:
				await ribellione(m, k)
			else:
				_torna(m, k)
				s.erase("vinto")
				if nl > 0:
					m.nota("%s depone il comando e torna a Roma" % s.n)

## 2.03: un governatore può ribellarsi con la guarnigione e le forze della sua provincia
static func governatori_ribelli(m) -> void:
	var S: Dictionary = m.S
	if S.turno < 2:
		return
	for f in m.giro():
		var o := [{"t": "Nessuna rivolta", "v": ""}]
		for p in S.prov:
			var gv: String = S.prov[p].gov
			if gv == "" or S.sen[gv].f != f or S.sen[gv].rib:
				continue
			var fz: int = Province.forza(m, p) + Province.flotte(m, p)
			o.append({"t": "%s si ribella nella %s" % [m.nome(gv), m.C[p].n], "d": "guarnigione %d, eserciti %d, flotte %d: forza %d" % [Province.guarnigione(m, p), Province.eserciti(m, p), Province.flotte(m, p), fz], "c": S.sen[gv].carta, "v": p, "sen": gv})
		if o.size() == 1:
			continue
		var p: String = await m.scegli(f, "gov_ribelle", "Un governatore ribelle?", "Un governatore può ribellarsi: prende con sé guarnigione e forze provinciali. Può marciare su Roma (vince se batte il Senato) o restare nella provincia (vince solo se il popolo si ribella o lo Stato fallisce).", o)
		if p == "":
			continue
		var gv: String = S.prov[p].gov
		var marcia: bool = await m.si_no(f, "gov_marcia", "%s marcia su Roma?" % m.nome(gv), "Marciando lascia la forza della provincia; restando conta anche quella, ma non può vincere sconfiggendo il Senato.", {"sen": gv})
		for l in S.leg:
			if l.loc == "p:" + p:
				l.loc = "r"
		S.ribelle_eser = Province.eserciti(m, p) + Province.flotte(m, p)
		S.ribelle_svil = S.prov[p].svil
		S.ribelle_prov = "" if marcia else p
		var s: Dictionary = S.sen[gv]
		S.ribelle = gv
		s.rib = true
		s.dove = "ribelle"
		s.uff = ""
		s.cav = 0
		for c in s.conc:
			S.foro_conc.append(c)
		s.conc = []
		S.prov.erase(p)
		S.foro_prov.erase(p)
		m.nota("%s si ribella nella %s %s con forza %d!" % [s.n, m.C[p].n, "e marcia su Roma" if marcia else "e resta nella provincia", m.forza_ribelle()], "ribelle")
		IA.battuta(m, f, "ribelle")
		return

static func ribellione(m, k: String) -> void:
	var S: Dictionary = m.S
	var s: Dictionary = S.sen[k]
	var seguono := 0
	for l in m.leg_a("g:" + k):
		if l.vet and l.fed == k:
			l.loc = "r"
			seguono += 1
		elif m.d6() >= m.fedelta():
			l.loc = "r"
			seguono += 1
		else:
			l.loc = "roma"
	for l in m.flo_a("g:" + k):
		l.loc = "roma"
	S.ribelle = k
	s.rib = true
	s.dove = "ribelle"
	s.cmd = ""
	s.uff = ""
	s.cav = 0
	for c in s.conc:
		S.foro_conc.append(c)
	s.conc = []
	s.erase("vinto")
	m.nota("%s si ribella e marcia su Roma con %d legioni!" % [s.n, seguono], "ribelle")
	IA.battuta(m, s.f, "ribelle")
	if seguono == 0:
		await m.ribellione_fallita()

static func civile(m) -> void:
	var S: Dictionary = m.S
	var r: String = S.ribelle
	var contro := []
	for k in m.vivi():
		if S.sen[k].dove == "campo" and S.sen[k].cmd == "ribelle":
			contro.append(k)
	if contro.is_empty():
		if S.get("ribelle_prov", "") != "":
			m.nota("Nessuno attacca la provincia ribelle di %s" % m.nome(r), "ribelle")
			return
		await m.fine_ribelle("Il Senato non manda nessuno contro %s" % m.nome(r))
		return
	for k in contro:
		if S.ribelle == "":
			return
		var fr: int = m.forza_ribelle()
		S.ribelle_attaccato = true
		var fs: int = m.forza_attacco(k, false)
		var d: Array = m.dadi(3)
		S.dado = d
		var tot: int = d[0] + d[1] + d[2] + fs - fr - m.presagi()
		var e: Array = m.CRT[clampi(tot, 3, 18)]
		m.nota("Guerra civile: %s (%d) contro %s (%d): %d = %s" % [m.nome(k), fs, m.nome(r), fr, tot, {"S": "il ribelle vince", "P": "stallo", "V": "il Senato vince"}[e[0]]], "battaglia")
		if e[0] == "S":
			await m.morte(k, "ucciso dal ribelle")
			for l in S.leg:
				if l.loc == "g:" + k: l.loc = "roma"
			await m.fine_ribelle("%s sconfigge l'esercito del Senato" % m.nome(r))
			if S.get("ribelle_prov", "") != "":
				continue
			return
		_perdi(m, "g:" + k, e[1], 0, false)
		_perdi(m, "r", e[1], 0, false)
		S.ribelle_eser = maxi(0, int(S.get("ribelle_eser", 0)) - int(e[1]))
		if e[0] == "V" or (m.n_leg("r") == 0 and int(S.get("ribelle_eser", 0)) == 0 and S.get("ribelle_prov", "") == ""):
			var g: int = (fr + 1) / 2
			S.sen[k].inf += g
			S.sen[k].pop = mini(9, S.sen[k].pop + g)
			S.disordini = maxi(0, S.disordini - 1)
			await m.morte(r, "sconfitto nella guerra civile")
			_torna(m, k)
			return
