class_name Vista
## Quello che vedono tavolo, telefoni e ospiti: tutto è pubblico tranne le mani e le casse di fazione.

static func fai(m: Motore) -> Dictionary:
	var S: Dictionary = m.S
	var v := {"turno": S.turno, "fase": S.fase, "tesoro": S.tesoro, "disordini": S.disordini, "siccita": m.siccita(), "carenza": S.carenza, "costo": m.costo_unita(),
		"noreclute": S.noreclute, "leg_roma": m.n_leg("roma"), "flo_roma": m.n_flo("roma"), "vet_roma": m.leg_a("roma").filter(func(l): return l.vet).size(),
		"leg": m.esistenti_leg(), "flo": m.esistenti_flo(), "eventi": S.eventi, "leggi": S.leggi, "agrarie": S.agrarie, "fine": S.fine, "esito": S.esito, "vincitore": S.vincitore,
		"cfl": S.cfl, "ribelle": S.ribelle, "hrao": m.hrao(), "pres": S.aula.get("pres", "") if S.fase == "senato" else "", "mazzo": S.mazzo.size(), "era_finita": S.era_finita,
		"dado": S.dado, "battaglia": S.get("ultima_battaglia", {}), "ultimo": S.ultimo, "presagi": S.presagi, "ultimo_evento": S.get("ultimo_evento", {})}
	v.log = S.log.slice(-80)
	var p: Variant = S.aula.get("proposta") if S.fase == "senato" else null
	v.proposta = {"t": p.t, "voti": S.aula.voti} if p is Dictionary else null
	v.f = []
	for i in S.f.size():
		var g: Dictionary = S.f[i]
		var chi := ""
		if g.pend != null:
			chi = g.pend.get("t", "")
		v.f.append({"nome": g.nome, "col": g.col, "ia": g.ia, "uid": g.uid, "voti": m.voti_f(i), "inf": m.influenza_f(i), "carte": g.mano.size(), "capo": m.capo_f(i), "pensa": g.pend != null, "cosa": chi, "car": g.carattere.nome if g.ia else ""})
	v.sen = []
	for k in m.vivi():
		var s: Dictionary = S.sen[k]
		var luogo := ""
		match s.dove:
			"via":
				for pk in S.prov:
					if S.prov[pk].gov == k:
						luogo = "governa " + Motore.C[pk].n
			"campo":
				luogo = "in guerra" if not S.guerre.has(s.cmd) else "contro " + Motore.C[s.cmd].n
				if str(s.cmd).begins_with("con:"):
					luogo = "con il dittatore"
			"prigione": luogo = "prigioniero"
			"ribelle": luogo = "RIBELLE"
		if luogo == "" and k == S.get("pontefice", ""):
			luogo = "Pontefice"
		elif luogo == "" and s.get("sacerdote", false):
			luogo = "sacerdote"
		v.sen.append({"k": k, "n": s.n, "carta": s.carta, "fam": s.fam, "f": s.f, "dove": s.dove, "luogo": luogo, "uff": s.uff, "mil": s.mil, "ora": s.ora, "lea": s.lea, "inf": s.inf, "pop": s.pop,
			"cav": s.cav, "tes": s.tes, "exc": s.exc, "corr": s.corr or not s.corrotte.is_empty(), "conc": s.conc, "leg": m.n_leg("g:" + k), "flo": m.n_flo("g:" + k), "voti": m.voti(k)})
	v.foro_sen = S.foro_sen.map(func(k): return {"k": k, "n": S.sen[k].n, "carta": S.sen[k].carta, "f": -1, "dove": "roma", "luogo": "", "uff": "", "mil": S.sen[k].mil, "inf": S.sen[k].inf, "ora": S.sen[k].ora, "lea": S.sen[k].lea, "pop": S.sen[k].pop, "cav": S.sen[k].cav, "tes": S.sen[k].tes, "voti": 0, "exc": false, "corr": false, "conc": [], "leg": 0, "flo": 0})
	v.curia_sen = S.curia_sen.map(func(k): return S.sen[k].carta)
	v.curia_conc = S.curia_conc.duplicate()
	v.scarti = S.scarti.size()
	v.eventi_c = []
	for e in S.eventi:
		if int(S.eventi[e]) <= 0:
			continue
		for cid in Motore.C:
			if Motore.C[cid].t == "evento" and Motore.C[cid].k == e:
				v.eventi_c.append(cid + ("b" if int(S.eventi[e]) >= 2 else ""))
				break
	v.foro_conc = S.foro_conc
	v.curia = S.curia_sen.map(func(k): return S.sen[k].carta) + S.curia_conc
	v.capi_curia = S.capi_curia
	v.prov = []
	for pk in S.prov:
		var pr: Dictionary = S.prov[pk]
		v.prov.append({"k": pk, "c": pk + ("s" if pr.svil else ""), "n": Motore.C[pk].n, "gov": m.nome(pr.gov) if pr.gov != "" else "", "gov_f": int(S.sen[pr.gov].f) if pr.gov != "" and S.sen.has(pr.gov) else -1, "term": pr.term, "svil": pr.svil})
	v.guerre = []
	for c in S.ordine_guerre:
		if not S.guerre.has(c):
			continue
		var g: Dictionary = S.guerre[c]
		var cmd := []
		var leg := 0
		var flo := 0
		for k in m.vivi():
			if S.sen[k].cmd == c:
				cmd.append(S.sen[k].n)
				leg += m.n_leg("g:" + k)
				flo += m.n_flo("g:" + k)
		v.guerre.append({"c": c, "n": Motore.C[c].n, "stato": g.stato, "terra": m.forza_terra(c), "mare": m.forza_mare(c), "app": m.appoggio(c), "vn": g.vn, "capi": g.capi, "cmd": cmd, "leg": leg, "flo": flo, "molt": m.molt(c)})
	v.leggi_c = []
	for k in S.leggi:
		for cid in Motore.C:
			if Motore.C[cid].t == "legge" and Motore.C[cid].k == k:
				v.leggi_c.append(cid)
				break
	v.era = m.era()
	v.mani = {}
	for i in S.f.size():
		var g: Dictionary = S.f[i]
		var u: String = g.uid if g.uid != "" else ("io" if not g.ia else "")
		if u == "":
			continue
		v.mani[u] = {"i": i, "pend": g.pend, "mano": g.mano, "cassa": g.tesoro}
	return v
