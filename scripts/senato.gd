class_name Senato
extends RefCounted
## V. Fase del Senato (1.09): consoli, dittatore, censore, processi, governatori, altri affari, assassinii.

var m
var S: Dictionary
var fatte := {}          # proposte già respinte (non si ripetono uguali)

func _init(motore) -> void:
	m = motore

func pres() -> String:
	return S.aula.get("pres", "")
func f_pres() -> int:
	var k := pres()
	return S.sen[k].f if k != "" and S.sen.has(k) else m.f_hrao()
func _nuovo_presidente(escludi := []) -> void:
	var e: Array = S.aula.get("dimessi", []) + escludi
	S.aula.pres = m.hrao(e)
	if S.aula.pres != "":
		m.nota("Presiede il Senato %s" % m.nome(S.aula.pres), "senato")

func fase() -> void:
	S = m.S
	fatte = {}
	S.aula = {"pres": "", "dimessi": [], "fase": "consoli", "voti": {}, "proposta": null, "tribuni_usati": [], "assassinii": [], "vetato_cfl": false, "fatti_uffici": [], "cfl_tentato": false, "agrarie_tipo": [], "abrogata": false, "costruite": false, "congedate": false, "nuovi_cmd": []}
	_nuovo_presidente()
	ripopola()
	if S.aula.pres == "":
		m.nota("Nessun senatore a Roma: il Senato non si riunisce")
		return
	if m.solitario():
		await Solitario.senato(m, self)
		return
	for f in m.giro():
		await m.gioca_carte(f, "senato")
	await consoli()
	if S.fine: return
	if m.avanzate():
		await pontefice()
		await sacerdote()
	await dittatore()
	await assassinii()
	if S.fine: return
	await censore()
	await processi()
	if S.fine: return
	await calpurnia()
	await governatori()
	await altri_affari()
	if S.fine: return
	await assassinii()
	_chiusura()
	await _fine_senato()

func ripopola() -> void:
	while m.in_roma().size() < 8:
		var src: Array = S.curia_sen if not S.curia_sen.is_empty() else S.foro_sen
		if src.is_empty():
			return
		var k: String = src.pop_front()
		var best := 0
		for f in S.f.size():
			if m.vivi(f).size() < m.vivi(best).size() or (m.vivi(f).size() == m.vivi(best).size() and m.influenza_f(f) < m.influenza_f(best)):
				best = f
		S.sen[k].f = best
		S.sen[k].dove = "roma"
		m.nota("Ripopolare Roma: %s entra nei %s" % [m.nome(k), m.nome_f(best)], "senato")

# ================================================================ votazione
## p = {tipo, t, ...}; restituisce true se approvata
func vota(p: Dictionary, proponente: int, tribuno := false) -> bool:
	S.aula.proposta = p
	S.aula.voti = {}
	p.prop = proponente
	m.nota("Proposta: %s" % p.t, "proposta")
	m.regia({"k": "proposta", "pres": pres(), "prop": proponente, "t": p.t, "tipo": p.tipo, "accusato": p.get("accusato", ""), "accusatore": p.get("accusatore", ""), "cand": p.get("cand", "")})
	await Accordi.trattativa(m, p, proponente)
	var si := 0
	var no := 0
	var ordine := []
	for f in m.giro(proponente):
		if f != proponente:
			ordine.append(f)
	ordine.append(proponente)
	var vetabile: bool = p.get("vetabile", true) and S.sen[pres()].uff != "dittatore"
	var unanimi := true
	var altri := 0
	for f in ordine:
		var vf: int = m.voti_f(f)
		var extra: int = int(p.get("extra", {}).get(f, 0))
		if vf + extra == 0 and not _ha_tribuno(f):
			continue
		var o := [{"t": "Sì", "d": "%d voti a favore" % (vf + extra), "v": "si"}, {"t": "No", "d": "%d voti contro" % (vf + extra), "v": "no"}]
		if p.tipo != "agraria":
			o.append({"t": "Astensione", "v": "ast"})
		if vetabile and _ha_tribuno(f) and f != proponente:
			o.append({"t": "Veto con un Tribuno", "d": "La proposta è annullata", "v": "veto"})
		if vetabile and f != proponente and _pontefice_di(f) != "" and p.tipo != "pontefice_revoca":
			o.append({"t": "Veto del Pontefice Massimo", "d": "Una volta per Senato, senza Tribuno", "v": "veto_pm"})
		var soldi := 0
		for k in m.in_roma(f):
			soldi += S.sen[k].tes
		if soldi > 0:
			o.append({"t": "Sì, e compro voti", "d": "1 talento personale = 1 voto", "v": "si+"})
			o.append({"t": "No, e compro voti", "v": "no+"})
		var stato := "Finora %d sì e %d no." % [si, no]
		var impegni: Array = S.accordi.filter(func(a): return a.a == f and a.firma == p.get("firma", p.t) and a.stato == "atteso")
		if not impegni.is_empty() and not S.f[f].ia:
			if impegni.any(func(a): return a.pub):
				o = o.filter(func(x): return x.v in ["si", "si+"])
				stato += " Accordo pubblico con i %s: devi votare sì." % m.nome_f(impegni[0].da)
			else:
				stato += " Hai promesso in privato il sì ai %s: nessuno ti obbliga, ma se ne ricorderanno." % m.nome_f(impegni[0].da)
		var v: String = await m.scegli(f, "voto", p.t, stato + " " + p.get("s", ""), o, {"proposta": p, "si": si, "no": no})
		if v == "veto_pm":
			S.aula.pm_veto = true
			S.aula.voti[f] = "veto"
			m.nota("Il Pontefice Massimo %s pone il veto!" % m.nome(S.pontefice), "veto")
			m.regia({"k": "veto", "f": f, "sen": S.pontefice})
			S.aula.proposta = null
			IA.ricorda(m, proponente, f, -2)
			return false
		if v == "veto":
			_usa_tribuno(f)
			m.nota("I %s pongono il veto con un Tribuno!" % m.nome_f(f), "veto")
			m.regia({"k": "veto", "f": f, "sen": m.capo_f(f)})
			if await _contro_tribuno(f, proponente, "Veto su «%s»" % p.t):
				o = o.filter(func(x): return x.v != "veto")
				v = await m.scegli(f, "voto", p.t, "Il veto è stato annullato: ora votate. " + stato, o, {"proposta": p, "si": si, "no": no})
			else:
				S.aula.voti[f] = "veto"
				S.aula.proposta = null
				IA.ricorda(m, proponente, f, -2)
				return false
		if p.tipo == "processo" and S.sen[p.accusato].f == f and not p.get("appello_fatto", false):
			var app: bool = await m.si_no(f, "appello", "Appello al popolo?", "%s può appellarsi al popolo: 2d6 + Popolarità (%d). Può andare molto bene... o la folla può ucciderlo." % [m.nome(p.accusato), S.sen[p.accusato].pop], {"proposta": p})
			p.appello_fatto = true
			if app:
				var r: int = await _appello(p)
				if r == -99:
					return true
				if r == 99:
					m.nota("Il popolo libera %s!" % m.nome(p.accusato), "processo")
					return false
				if r > 0: no += r
				else: si -= r
		var compra := 0
		if v.ends_with("+"):
			compra = await m.numero(f, "compra", "Quanti voti compri?", "Ogni talento dei tuoi senatori a Roma vale un voto.", 0, soldi)
			_paga_voti(f, compra)
			v = v.trim_suffix("+")
		var tot: int = vf + extra + compra + voti_religiosi(f, p.tipo)
		S.aula.voti[f] = v
		if v == "si":
			si += tot
		elif v == "no":
			no += tot
		if f != proponente and m.voti_f(f) > 0:
			altri += 1
			if v != "no":
				unanimi = false
		m.nota("%s: %s (%d voti)" % [m.nome_f(f), {"si": "sì", "no": "no", "ast": "astensione"}[v], tot])
		m.regia({"k": "voto", "f": f, "v": v, "n": tot})
		Accordi.dopo_voto(m, p, f, v)
		if p.tipo == "agraria" and v == "no":
			var pen: int = m.LEGGI_AGRARIE[int(p.liv)].contro
			for k in m.in_roma(f):
				S.sen[k].pop = maxi(-9, S.sen[k].pop - pen)
	if p.tipo == "processo" and p.get("avvocato", "") != "" and S.sen.has(p.avvocato) and S.sen.has(p.get("accusatore", "")):
		var dd: Array = m.dadi(2)
		S.dado = dd
		var mod: int = S.sen[p.avvocato].ora - S.sen[p.accusatore].ora
		if S.sen[p.avvocato].sta != "" and m.C[S.sen[p.avvocato].sta].dote == "cicerone": mod += 2
		if S.sen[p.accusatore].sta != "" and m.C[S.sen[p.accusatore].sta].dote == "cicerone": mod -= 2
		var r: int = clampi(dd[0] + dd[1] + mod, 2, 12)
		var tv: int = {2: -20, 3: -16, 4: -12, 5: -8, 6: -4, 7: 0, 8: 4, 9: 8, 10: 12, 11: 16, 12: 20}[r]
		if tv > 0: no += tv
		else: si -= tv
		p.dibattuto = true
		m.regia({"k": "dibattito", "avvocato": p.avvocato, "accusatore": p.accusatore, "accusato": p.accusato, "r": tv})
		m.nota("Dibattimento: %s difende contro %s (%d) = %+d voti per l'accusato" % [m.nome(p.avvocato), m.nome(p.accusatore), r, tv], "processo")
	var ok := si > no
	if p.tipo == "pontefice_revoca":
		ok = si * 3 >= (si + no) * 2 and si > 0
	m.nota("%s: %d sì, %d no" % ["Approvata" if ok else "Respinta", si, no], "esito")
	m.regia({"k": "esito", "ok": ok, "si": si, "no": no, "tipo": p.tipo})
	S.aula.proposta = null
	if not ok:
		fatte[p.get("firma", p.t)] = true
		if unanimi and altri > 0 and not tribuno and S.sen.has(pres()) and S.sen[pres()].f == proponente:
			var k := pres()
			if S.sen[k].inf > 0:
				S.sen[k].inf -= 1
				m.nota("%s perde 1 Influenza per la proposta respinta all'unanimità" % m.nome(k))
			else:
				S.aula.dimessi.append(k)
				_nuovo_presidente()
	return ok

func _appello(p: Dictionary) -> int:
	var k: String = p.accusato
	var d: Array = m.dadi(2)
	S.dado = d
	var r: int = d[0] + d[1] + int(p.get("mod_appello", S.sen[k].pop)) - m.presagi()
	var esito: int = m.APPELLO[clampi(r, 2, 12)]
	m.nota("Appello al popolo di %s: %d = %s" % [m.nome(k), r, "ucciso dalla folla" if esito == -99 else ("liberato" if esito == 99 else "%+d voti" % esito)], "processo")
	if esito == -99:
		await m.morte(k, "linciato dalla folla")
		_premia_accusatore(p, S.sen[k].inf)
	if r > 11:
		await m.uccidi_gettoni(r - 11, "la folla contro il processo", func(x): return x == p.get("accusatore", "") or x == S.aula.get("censore_k", ""))
	return esito

func _ha_tribuno(f: int) -> bool:
	for c in S.f[f].mano:
		if m.C[c].t == "intr" and m.C[c].k == "tribuno":
			return true
	for k in m.vivi(f):
		if S.sen[k].sta != "" and m.C[S.sen[k].sta].dote == "catone" and not S.aula.tribuni_usati.has(k):
			return true
	return false
func _usa_tribuno(f: int) -> void:
	for k in m.vivi(f):
		if S.sen[k].sta != "" and m.C[S.sen[k].sta].dote == "catone" and not S.aula.tribuni_usati.has(k):
			S.aula.tribuni_usati.append(k)
			return
	for c in S.f[f].mano:
		if m.C[c].t == "intr" and m.C[c].k == "tribuno":
			S.f[f].mano.erase(c)
			S.scarti.append(c)
			return
func _paga_voti(f: int, n: int) -> void:
	for k in m.in_roma(f):
		var x: int = mini(n, S.sen[k].tes)
		S.sen[k].tes -= x
		n -= x

# ================================================================ consoli (1.09.2)
func eleggibili_consoli() -> Array:
	var vecchi := []
	if not "tradizione" in S.leggi:
		for u in ["console_roma", "console_campo", "dittatore"]:
			var k: String = m.ufficio(u)
			if k != "":
				vecchi.append(k)
	return m.in_roma().filter(func(k): return not vecchi.has(k))
func consoli() -> void:
	var el := eleggibili_consoli()
	var coppie := []
	for i in el.size():
		for j in range(i + 1, el.size()):
			coppie.append([el[i], el[j]])
	var tentativi := 0
	var eletti := []
	while eletti.is_empty() and not S.fine:
		var libere := coppie.filter(func(c): return not fatte.has(_firma_coppia(c)))
		if libere.size() <= 1 or tentativi >= 10:
			if libere.is_empty():
				libere = coppie
			if libere.is_empty():
				m.nota("Non ci sono candidati per il consolato")
				return
			if tentativi >= 10:
				libere.sort_custom(func(a, b): return S.sen[a[0]].inf + S.sen[a[1]].inf > S.sen[b[0]].inf + S.sen[b[1]].inf)
			eletti = libere[0]
			m.nota("Restano solo %s e %s: sono nominati consoli" % [m.nome(eletti[0]), m.nome(eletti[1])], "senato")
			break
		tentativi += 1
		var f := f_pres()
		var o := []
		for k in el:
			var s: Dictionary = S.sen[k]
			o.append({"t": s.n, "d": "%s · INF %d ORA %d MIL %d POP %d" % [m.nome_f(s.f), s.inf, s.ora, s.mil, s.pop], "c": s.carta, "v": k, "sen": k})
		var cd: Dictionary = Accordi.carica_dovuta(m, f, el)
		var sc: Array = await m.chiedi(f, {"q": "consoli", "k": "multi", "min": 2, "max": 2, "t": "Proponi i due consoli", "s": "Presiedi il Senato: scegli la coppia di candidati da mettere ai voti. Una coppia respinta non si può ripresentare." + Accordi.avviso_carica(m, cd), "o": o, "coppie": libere})
		if sc.size() != 2:
			sc = [0, 1]
		var c := [o[sc[0]].v, o[sc[1]].v]
		if fatte.has(_firma_coppia(c)):
			c = libere[0]
		if not cd.is_empty():
			var ha := c.any(func(k): return S.sen[k].f == cd.patto.cred)
			if not ha and cd.obbligo:
				# l'accordo impone un loro senatore: entra al posto del candidato più debole che non sia della fazione di chi presiede
				var cand: Array = cd.cand.duplicate()
				cand.sort_custom(func(a, b): return S.sen[a].inf > S.sen[b].inf)
				var via: int = 1 if S.sen[c[0]].f == f and S.sen[c[1]].f != f else (0 if S.sen[c[1]].f == f and S.sen[c[0]].f != f else (0 if S.sen[c[0]].inf < S.sen[c[1]].inf else 1))
				for k in cand:
					var c2 := c.duplicate()
					c2[via] = k
					if c2[0] != c2[1] and not fatte.has(_firma_coppia(c2)):
						m.nota("Per l'accordo con i %s, %s prende il posto di %s" % [m.nome_f(cd.patto.cred), m.nome(k), m.nome(c[via])], "accordo")
						c = c2
						ha = true
						break
			Accordi.esito_carica(m, cd, ha)
		var p := {"tipo": "consoli", "t": "Consoli: %s e %s" % [m.nome(c[0]), m.nome(c[1])], "cand": c, "firma": _firma_coppia(c)}
		if await vota(p, f):
			eletti = c
	if eletti.is_empty():
		return
	# Roma o campo
	var a: Dictionary = S.sen[eletti[0]]
	var b: Dictionary = S.sen[eletti[1]]
	var chi: int = a.f
	if a.f != b.f:
		var da: Array = m.dadi(2)
		var db: Array = m.dadi(2)
		chi = a.f if da[0] + da[1] >= db[0] + db[1] else b.f
	var o2 := [{"t": "%s a Roma, %s sul campo" % [a.n, b.n], "v": 0}, {"t": "%s a Roma, %s sul campo" % [b.n, a.n], "v": 1}]
	var v: int = await m.scegli(chi, "roma_campo", "Chi resta a Roma?", "Il Console di Roma presiede il Senato; il Console sul campo va in guerra per primo.", o2, {"cand": eletti})
	var roma: String = eletti[v]
	var campo: String = eletti[1 - v]
	for k in m.vivi():
		var s: Dictionary = S.sen[k]
		if s.uff in ["console_roma", "console_campo", "dittatore"]:
			s.exc = true
		if s.uff in ["console_roma", "console_campo", "dittatore", "magister"]:
			s.uff = ""
	S.sen[roma].uff = "console_roma"
	S.sen[campo].uff = "console_campo"
	S.sen[roma].inf += 5
	S.sen[campo].inf += 5
	S.aula.fatti_uffici.append_array(["console_roma", "console_campo"])
	m.nota("Eletti i consoli: %s a Roma e %s sul campo (+5 Influenza)" % [m.nome(roma), m.nome(campo)], "ufficio")
	S.aula.pres = roma
	S.aula.dimessi = []
	m.controlla_cfl_automatico()
func _firma_coppia(c: Array) -> String:
	var x := c.duplicate()
	x.sort()
	return "consoli|" + "|".join(x)

# ================================================================ dittatore (1.09.3)
func serve_dittatore() -> bool:
	var A: Array = m.attive()
	if A.size() >= 3:
		return true
	for c in A:
		if m.forza_terra(c) + m.forza_mare(c) >= 20:
			return true
	return S.ribelle != ""
func dittatore() -> void:
	if not serve_dittatore():
		return
	var el = m.in_roma().filter(func(k): return S.sen[k].uff in ["", "censore"])
	if el.is_empty():
		return
	var cr: String = m.ufficio("console_roma")
	var cc: String = m.ufficio("console_campo")
	var nominato := ""
	var o := [{"t": "Nessun dittatore", "v": ""}]
	for k in el:
		o.append({"t": m.nome(k), "d": "%s · MIL %d INF %d" % [m.nome_f(S.sen[k].f), S.sen[k].mil, S.sen[k].inf], "c": S.sen[k].carta, "v": k, "sen": k})
	if cr != "":
		var k: String = await m.scegli(S.sen[cr].f, "dittatore", "Nominare un dittatore?", "Roma è in pericolo: i consoli insieme possono nominare un dittatore (+7 Influenza, comanda con il Maestro della cavalleria, le sue proposte non hanno veto).", o)
		if k != "":
			var ok := true
			if cc != "" and S.sen[cc].f != S.sen[cr].f:
				ok = await m.si_no(S.sen[cc].f, "dittatore_ok", "Approvi %s dittatore?" % m.nome(k), "Il Console di Roma propone di nominare dittatore %s. Serve l'accordo di entrambi i consoli." % m.nome(k), {"cand": k})
			if ok:
				nominato = k
	if nominato == "":
		return
	S.sen[nominato].uff = "dittatore"
	S.sen[nominato].inf += 7
	m.nota("%s è nominato Dittatore (+7 Influenza)" % m.nome(nominato), "ufficio")
	S.aula.pres = nominato
	var el2 = m.in_roma().filter(func(k): return S.sen[k].uff in ["", "censore"] and k != nominato)
	var o2 := []
	for k in el2:
		o2.append({"t": m.nome(k), "d": "MIL %d" % S.sen[k].mil, "c": S.sen[k].carta, "v": k, "sen": k})
	if not o2.is_empty():
		var mh: String = await m.scegli(S.sen[nominato].f, "magister", "Maestro della cavalleria", "Il dittatore sceglie chi lo accompagna in guerra: somma il suo MIL a quello del dittatore (+3 Influenza).", o2)
		S.sen[mh].uff = "magister"
		S.sen[mh].inf += 3
		m.nota("%s è Maestro della cavalleria (+3 Influenza)" % m.nome(mh), "ufficio")

# ================================================================ censore (1.09.4)
func censore() -> void:
	var el = m.in_roma().filter(func(k): return S.sen[k].exc and S.sen[k].uff in ["", "censore"])
	if el.is_empty():
		el = m.in_roma().filter(func(k): return S.sen[k].uff in ["", "censore"])
	if el.is_empty():
		return
	var eletto := ""
	var tentativi := 0
	while eletto == "":
		var lib = el.filter(func(k): return not fatte.has("censore|" + k))
		if lib.size() <= 1 or tentativi >= 6:
			eletto = (lib if not lib.is_empty() else el)[0]
			m.nota("%s è nominato Censore" % m.nome(eletto))
			break
		tentativi += 1
		var cd: Dictionary = Accordi.carica_dovuta(m, f_pres(), lib)
		if not cd.is_empty() and cd.obbligo:
			lib = cd.cand
		var o := []
		for k in lib:
			o.append({"t": m.nome(k), "d": "%s · INF %d ORA %d" % [m.nome_f(S.sen[k].f), S.sen[k].inf, S.sen[k].ora], "c": S.sen[k].carta, "v": k, "sen": k})
		var k: String = await m.scegli(f_pres(), "censore", "Proponi il Censore", "Il Censore conduce i processi. Deve essere un ex console." + Accordi.avviso_carica(m, cd), o)
		Accordi.esito_carica(m, cd, S.sen[k].f == (cd.patto.cred if not cd.is_empty() else -9))
		if await vota({"tipo": "censore", "t": "Censore: %s" % m.nome(k), "cand": k, "firma": "censore|" + k}, f_pres()):
			eletto = k
	for x in m.vivi():
		if S.sen[x].uff == "censore":
			S.sen[x].uff = ""
	S.sen[eletto].uff = "censore"
	S.sen[eletto].inf += 5
	m.nota("%s è Censore (+5 Influenza)" % m.nome(eletto), "ufficio")
	m.controlla_cfl_automatico()

# ================================================================ Pontefice Massimo (2.01, regola avanzata)
func pontefice() -> void:
	var pm: String = S.get("pontefice", "")
	if pm != "" and S.sen.has(pm) and S.sen[pm].dove != "morto" and not S.sen[pm].rib:
		return
	var el = m.in_roma().filter(func(k): return S.sen[k].f >= 0)
	if el.is_empty():
		return
	var eletto := ""
	for prova in 4:
		var lib = el.filter(func(k): return not fatte.has("pontefice|" + k))
		if lib.is_empty():
			break
		var o := []
		for k in lib:
			o.append({"t": m.nome(k), "d": "%s · INF %d ORA %d" % [m.nome_f(S.sen[k].f), S.sen[k].inf, S.sen[k].ora], "c": S.sen[k].carta, "v": k, "sen": k})
		var k: String = await m.scegli(f_pres(), "pontefice", "Proponi il Pontefice Massimo", "Carica a vita: +5 Influenza, nomina i sacerdoti, un veto a ogni Senato senza Tribuno e voti doppi sulle proposte di guerra.", o)
		if await vota({"tipo": "pontefice", "t": "Pontefice Massimo: %s" % m.nome(k), "cand": k, "firma": "pontefice|" + k}, f_pres()):
			eletto = k
			break
	if eletto == "":
		return
	S.pontefice = eletto
	S.sen[eletto].inf += 5
	m.nota("%s è Pontefice Massimo (+5 Influenza)" % m.nome(eletto), "ufficio")
	m.controlla_cfl_automatico()
## ogni Senato il Pontefice nomina un sacerdote (+1 Influenza, +1 voto sulle proposte di guerra)
func sacerdote() -> void:
	var pm: String = S.get("pontefice", "")
	if pm == "" or not S.sen.has(pm) or S.sen[pm].dove != "roma":
		return
	var o := [{"t": "Nessuna nomina", "v": ""}]
	for k in m.in_roma():
		if k != pm and not S.sen[k].get("sacerdote", false):
			o.append({"t": m.nome(k), "d": m.nome_f(S.sen[k].f), "c": S.sen[k].carta, "v": k, "sen": k})
	if o.size() == 1:
		return
	var k: String = await m.scegli(S.sen[pm].f, "sacerdote", "Un nuovo sacerdote", "Il Pontefice Massimo nomina un sacerdote: +1 Influenza e un voto in più sulle proposte di guerra.", o)
	if k == "":
		return
	S.sen[k].sacerdote = true
	S.sen[k].inf += 1
	m.nota("%s diventa sacerdote (+1 Influenza)" % m.nome(k), "ufficio")
## voti in più sulle proposte di guerra: il Pontefice raddoppia i suoi, ogni sacerdote +1
func voti_religiosi(f: int, tipo: String) -> int:
	if not m.avanzate() or not tipo in ["guerra", "rinforzo", "richiama"]:
		return 0
	var t := 0
	for k in m.in_roma(f):
		if k == S.get("pontefice", ""):
			t += m.voti(k)
		if S.sen[k].get("sacerdote", false):
			t += 1
	return t
func _pontefice_di(f: int) -> String:
	var pm: String = S.get("pontefice", "")
	if m.avanzate() and pm != "" and S.sen.has(pm) and S.sen[pm].f == f and S.sen[pm].dove == "roma" and not S.aula.get("pm_veto", false):
		return pm
	return ""

# ================================================================ processi (1.09.41)
func processi() -> void:
	var cen: String = m.ufficio("censore")
	if cen == "" or S.sen[cen].dove != "roma":
		return
	S.aula.censore_k = cen
	var minori := 0
	var maggiore := false
	var assolti := {}
	while minori < 2 and not maggiore and not S.fine:
		if S.sen[cen].dove != "roma":
			break
		var o := [{"t": "Nessun processo", "v": []}]
		for k in m.in_roma():
			if k == cen:
				continue
			var s: Dictionary = S.sen[k]
			var motivi := []
			if s.corr: motivi.append("corrotto")
			if s.magg: motivi.append("ufficio")
			for c in s.corrotte:
				if s.conc.has(c): motivi.append(c)
			for mo in motivi:
				if assolti.has(k + mo):
					continue
				var d: String = "governatore corrotto" if mo == "corrotto" else ("ha avuto una carica maggiore" if mo == "ufficio" else "concessione " + m.C[mo].n)
				o.append({"t": "Processo minore a %s" % s.n, "d": "%s · %s · INF %d" % [d, m.nome_f(s.f), s.inf], "c": s.carta, "v": ["minore", k, mo], "sen": k})
			if s.magg and minori == 0 and not assolti.has(k + "magg"):
				o.append({"t": "Processo maggiore a %s" % s.n, "d": "Se condannato è giustiziato · %s · INF %d" % [m.nome_f(s.f), s.inf], "c": s.carta, "v": ["maggiore", k, "magg"], "sen": k})
		if o.size() == 1:
			break
		var v: Array = await m.scegli(S.sen[cen].f, "processo", "Processi", "Come Censore puoi fare due processi minori o uno maggiore. Il condannato in un processo minore perde 5 Popolarità, 5 Influenza e le concessioni; in un maggiore è giustiziato.", o)
		if v.is_empty():
			break
		var acc: String = v[1]
		# accusatore consenziente
		var oo := []
		for k in m.in_roma():
			if k != cen and k != acc:
				oo.append({"t": m.nome(k), "d": "%s · ORA %d" % [m.nome_f(S.sen[k].f), S.sen[k].ora], "c": S.sen[k].carta, "v": k, "sen": k})
		var accusatore := ""
		for prova in 3:
			if oo.is_empty():
				break
			var k: String = await m.scegli(S.sen[cen].f, "accusatore", "Chi accusa %s?" % m.nome(acc), "Serve un accusatore consenziente: se vince prende metà dell'Influenza persa dall'accusato.", oo, {"accusato": acc})
			var okk: bool = S.sen[k].f == S.sen[cen].f or await m.si_no(S.sen[k].f, "accusa_ok", "%s accusa %s?" % [m.nome(k), m.nome(acc)], "Il Censore chiede al tuo senatore di fare da accusatore.", {"accusato": acc, "accusatore": k})
			if okk:
				accusatore = k
				break
			oo = oo.filter(func(x): return x.v != k)
		if accusatore == "":
			m.nota("Nessuno accetta di accusare %s" % m.nome(acc))
			break
		if v[0] == "minore": minori += 1
		else: maggiore = true
		var p := {"tipo": "processo", "t": "%s processo a %s" % ["Grande" if v[0] == "maggiore" else "Piccolo", m.nome(acc)], "accusato": acc, "accusatore": accusatore, "grado": v[0], "extra": {S.sen[acc].f: S.sen[acc].inf}, "firma": "proc|" + acc + v[2]}
		if m.avanzate():
			var oa := [{"t": "Si difende da solo", "c": S.sen[acc].carta, "v": acc, "sen": acc}]
			for x in m.in_roma():
				if x != acc and x != cen and x != accusatore and S.sen[x].f >= 0:
					oa.append({"t": m.nome(x), "d": "ORA %d contro %d dell'accusatore" % [S.sen[x].ora, S.sen[accusatore].ora], "c": S.sen[x].carta, "v": x, "sen": x})
			p.avvocato = await m.scegli(S.sen[acc].f, "avvocato", "Chi difende %s?" % m.nome(acc), "L'avvocato tira 2d6 + la sua Oratoria - quella dell'accusatore: da -20 a +20 voti per l'accusato. Se vince guadagna 3 Influenza, se perde ne perde 3. Un senatore di un'altra fazione deve accettare.", oa, {"accusato": acc})
			if S.sen[p.avvocato].f != S.sen[acc].f and not await m.si_no(S.sen[p.avvocato].f, "avvocato_ok", "%s difende %s?" % [m.nome(p.avvocato), m.nome(acc)], "Ti chiedono di fare da avvocato in un processo: +3 Influenza se l'accusato è assolto, -3 se è condannato.", {"sen": p.avvocato, "accusato": acc}):
				m.nota("%s rifiuta di fare da avvocato: %s si difende da solo" % [m.nome(p.avvocato), m.nome(acc)])
				p.avvocato = acc
		var colpevole: bool = await vota(p, S.sen[cen].f, true)
		if m.avanzate() and p.get("dibattuto", false) and S.sen.has(p.avvocato) and p.avvocato != acc:
			if colpevole:
				S.sen[p.avvocato].inf = maxi(0, S.sen[p.avvocato].inf - 3)
				m.nota("L'avvocato %s perde 3 Influenza" % m.nome(p.avvocato))
			else:
				S.sen[p.avvocato].inf += 3
				m.nota("L'avvocato %s guadagna 3 Influenza" % m.nome(p.avvocato))
		if m.avanzate() and p.get("dibattuto", false) and not colpevole and S.sen.has(accusatore):
			S.sen[accusatore].inf = maxi(0, S.sen[accusatore].inf - 3)
		if not S.sen.has(acc) or S.sen[acc].dove == "morto":
			continue
		if colpevole:
			var s: Dictionary = S.sen[acc]
			if v[0] == "maggiore":
				var inf: int = s.inf
				_premia_accusatore(p, inf)
				await m.morte(acc, "condannato a morte")
			else:
				var persa: int = mini(5, s.inf)
				s.inf -= persa
				s.pop = maxi(-9, s.pop - 5)
				if s.exc and accusatore != "":
					S.sen[accusatore].exc = true
				s.exc = false
				for c in s.conc:
					S.foro_conc.append(c)
				s.conc = []
				s.corrotte = []
				_premia_accusatore(p, persa)
				m.nota("%s è condannato: -5 Influenza, -5 Popolarità, perde le concessioni" % s.n, "processo")
			IA.ricorda(m, S.sen[acc].f if S.sen.has(acc) else -1, S.sen[cen].f, -4)
		else:
			assolti[acc + v[2]] = true
	for k in m.in_roma():
		S.sen[k].corr = false
		S.sen[k].magg = false
		S.sen[k].corrotte = []
func _premia_accusatore(p: Dictionary, persa: int) -> void:
	var a: String = p.get("accusatore", "")
	if a != "" and S.sen.has(a) and S.sen[a].dove != "morto":
		var g: int = (persa + 1) / 2
		S.sen[a].inf += g
		if p.get("grado", "") != "" and S.sen.has(p.accusato) and S.sen[p.accusato].exc:
			S.sen[a].exc = true
		m.nota("%s guadagna %d Influenza come accusatore" % [m.nome(a), g])

## Legge Calpurnia (e Acilia): multa di 1d6 a un governatore corrotto tornato a Roma
func calpurnia() -> void:
	if not "calpurnia" in S.leggi:
		return
	var chi := -1
	if "acilia" in S.leggi:
		var best := -1
		for f in S.f.size():
			var cav := 0
			for k in m.vivi(f):
				cav += S.sen[k].cav
			if cav > best:
				best = cav
				chi = f
	else:
		var cen: String = m.ufficio("censore")
		if cen != "" and S.sen[cen].dove == "roma":
			chi = S.sen[cen].f
	if chi < 0:
		return
	var o := [{"t": "Nessuna multa", "v": ""}]
	for k in m.in_roma():
		if S.sen[k].corr and S.sen[k].f != chi and S.sen[k].f >= 0:
			o.append({"t": "Multa %s" % m.nome(k), "d": "%s · ha %d talenti" % [m.nome_f(S.sen[k].f), S.sen[k].tes], "c": S.sen[k].carta, "v": k, "sen": k})
	if o.size() == 1:
		return
	var k: String = await m.scegli(chi, "calpurnia", "Legge Calpurnia", "Puoi multare di 1d6 talenti un governatore corrotto tornato a Roma.", o)
	if k == "":
		return
	var x: int = mini(m.d6(), S.sen[k].tes)
	S.sen[k].tes -= x
	m.nota("Legge Calpurnia: %s paga %d talenti di multa" % [m.nome(k), x], "processo")
	IA.ricorda(m, S.sen[k].f, chi, -2)

# ================================================================ governatori (1.09.5)
func eleggibili_gov() -> Array:
	var vat: bool = "vatinia" in S.leggi
	var L = m.in_roma().filter(func(k): return (S.sen[k].uff == "" or vat) and int(S.sen[k].get("torna", -1)) != S.turno and not _governa(k))
	if L.is_empty():
		L = m.in_roma().filter(func(k): return (S.sen[k].uff == "" or vat) and not _governa(k))
	return L + S.foro_sen
func _governa(k: String) -> bool:
	for p in S.prov:
		if S.prov[p].gov == k:
			return true
	return false
func governatori() -> void:
	for p in S.foro_prov.duplicate():
		var el := eleggibili_gov()
		if el.is_empty():
			break
		var eletto := ""
		var tent := 0
		while eletto == "":
			var lib := el.filter(func(k): return not fatte.has("gov|%s|%s" % [p, k]))
			if lib.size() <= 1 or tent >= 6:
				eletto = (lib if not lib.is_empty() else el)[0]
				break
			tent += 1
			var cd: Dictionary = Accordi.carica_dovuta(m, f_pres(), lib)
			if not cd.is_empty() and cd.obbligo:
				lib = cd.cand
			var o := []
			for k in lib:
				var s: Dictionary = S.sen[k]
				o.append({"t": s.n, "d": "%s · %d voti a Roma" % [m.nome_f(s.f) if s.f >= 0 else "del Foro", m.voti(k)], "c": s.carta, "v": k, "sen": k})
			var cp: Dictionary = m.C[p]
			var tab: Array = cp.d if S.prov[p].svil else cp.u
			var k: String = await m.scegli(f_pres(), "governatore", "Governatore della %s" % cp.n, "Il governatore lascia Roma per 3 turni (niente voti in Senato). Spoglie %s, entrate per lo Stato %s." % [m._espr(tab[0]), m._espr(tab[1])] + Accordi.avviso_carica(m, cd), o, {"prov": p})
			Accordi.esito_carica(m, cd, S.sen[k].f == (cd.patto.cred if not cd.is_empty() else -9))
			if await vota({"tipo": "governatore", "t": "%s governatore della %s" % [m.nome(k), cp.n], "cand": k, "prov": p, "firma": "gov|%s|%s" % [p, k]}, f_pres()):
				eletto = k
		await _manda_governatore(eletto, p)
func _manda_governatore(k: String, p: String) -> void:
	var s: Dictionary = S.sen[k]
	S.foro_prov.erase(p)
	if s.f < 0:
		S.foro_sen.erase(k)
	S.prov[p].gov = k
	S.prov[p].term = 3
	if "vatinia" in S.leggi and s.f >= 0 and s.dove == "roma":
		var leg: bool = s.uff != "" or await m.si_no(s.f, "legato", "Governare tramite un legato?", "Con la Legge Vatinia %s può restare a Roma e governare la %s tramite un legato." % [s.n, m.C[p].n], {"sen": k})
		if leg:
			m.nota("%s governa la %s tramite un legato e resta a Roma" % [s.n, m.C[p].n], "provincia")
			return
	s.dove = "via"
	m.nota("%s parte come governatore della %s" % [s.n, m.C[p].n], "provincia")

# ================================================================ altri affari (1.09.6)
func altri_affari() -> void:
	var giri := 0
	while not S.fine and giri < 30:
		giri += 1
		# chi ha un tribuno può fare una proposta
		var f := f_pres()
		var o := _menu_affari(f)
		var v: Array = await m.scegli(f, "affari", "Altri affari del Senato", "Proponi una legge, arruola, manda i consoli in guerra... oppure chiudi la seduta. Mandare in guerra chi presiede chiude il Senato.", o)
		if v[0] == "chiudi":
			var t: bool = await _tribuni_finali()
			if not t:
				return
			continue
		var fine: bool = await esegui(v, f)
		if fine:
			return
func _tribuni_finali() -> bool:
	for g in m.giro():
		if g == f_pres() or not _ha_tribuno(g):
			continue
		var o := _menu_affari(g).filter(func(x): return x.v[0] != "chiudi")
		if o.is_empty():
			continue
		o.push_front({"t": "Lascia chiudere il Senato", "v": ["chiudi"]})
		var v: Array = await m.scegli(g, "tribuno_proposta", "Il Senato sta per chiudere", "Hai un Tribuno: puoi giocarlo per fare tu una proposta.", o)
		if v[0] != "chiudi":
			_usa_tribuno(g)
			m.nota("I %s usano un Tribuno per fare una proposta" % m.nome_f(g), "veto")
			if await _contro_tribuno(g, f_pres(), "Proposta dei %s con un Tribuno" % m.nome_f(g)):
				return true
			await esegui(v, g, true)
			return true
	return false
func _menu_affari(f: int) -> Array:
	var o := []
	# guerra
	for u in ["console_campo", "console_roma", "dittatore"]:
		var k: String = m.ufficio(u)
		if k == "" or S.sen[k].dove != "roma":
			continue
		if u == "console_roma" and m.ufficio("console_campo") != "" and S.sen[m.ufficio("console_campo")].dove == "roma":
			continue
		for c in m.guerre(["attiva", "nonpers", "inattiva", "imminente"]):
			if m.guerra_attaccabile(c):
				o.append({"t": "Manda %s contro la %s" % [m.nome(k), m.C[c].n], "d": "forza nemica %d terra%s, servono %d flotte di appoggio" % [m.forza_terra(c), (", %d mare" % m.forza_mare(c)) if m.forza_mare(c) > 0 else "", m.appoggio(c)], "c": c, "v": ["guerra", k, c], "sen": k})
		if S.ribelle != "":
			o.append({"t": "Manda %s contro il ribelle %s" % [m.nome(k), m.nome(S.ribelle)], "v": ["guerra", k, "ribelle"], "sen": k})
	# rinforzi e richiami
	for k in m.vivi():
		if S.sen[k].dove == "campo" and not S.aula.nuovi_cmd.has(k):
			o.append({"t": "Richiama il proconsole %s" % m.nome(k), "d": "torna a Roma con le sue forze", "c": S.sen[k].carta, "v": ["richiama", k], "sen": k})
			o.append({"t": "Rinforza %s" % m.nome(k), "d": "manda legioni e flotte da Roma", "c": S.sen[k].carta, "v": ["rinforza", k], "sen": k})
	if not S.noreclute and S.tesoro >= m.costo_unita() and not S.aula.congedate:
		o.append({"t": "Arruola legioni e flotte", "d": "%d talenti l'una, tesoro %d" % [m.costo_unita(), S.tesoro], "v": ["arruola"]})
	if m.n_leg("roma") + m.n_flo("roma") > 0 and not S.aula.costruite:
		o.append({"t": "Congeda legioni o flotte", "d": "risparmi 2 talenti l'una a turno", "v": ["congeda"]})
	if m.avanzate() and S.get("pontefice", "") != "" and S.sen.has(S.pontefice) and not fatte.has("revoca_pm"):
		o.append({"t": "Revoca il Pontefice Massimo %s" % m.nome(S.pontefice), "d": "servono i due terzi dei voti; perde 5 Influenza", "c": S.sen[S.pontefice].carta, "v": ["revoca_pm"]})
	if m.avanzate() and S.ribelle != "" and S.get("ribelle_prov", "") != "":
		for u in ["console_campo", "dittatore", "console_roma"]:
			var kc: String = m.ufficio(u)
			if kc != "" and S.sen[kc].dove == "roma" and not o.any(func(x): return x.v[0] == "guerra" and x.v[1] == kc and x.v[2] == "ribelle"):
				o.append({"t": "Manda %s contro la provincia ribelle" % m.nome(kc), "d": "forza ribelle %d" % m.forza_ribelle(), "v": ["guerra", kc, "ribelle"], "sen": kc})
	if m.avanzate():
		for p in S.prov:
			if S.prov[p].gov != "" and S.sen[S.prov[p].gov].rib:
				continue
			if m.n_leg("roma") > 0 and not fatte.has("guarn|" + p):
				o.append({"t": "Guarnigione nella %s" % m.C[p].n, "d": "ora %d legioni%s" % [Province.guarnigione(m, p), ", frontiera" if m.C[p].get("fr", false) else ""], "c": p, "v": ["guarnigione", p]})
			if Province.guarnigione(m, p) > 0 and int(S.prov[p].get("guarn_t", -1)) != S.turno and not fatte.has("rguarn|" + p):
				o.append({"t": "Richiama la guarnigione della %s" % m.C[p].n, "c": p, "v": ["rich_guarn", p]})
	for c in S.foro_conc:
		if not fatte.has("conc|" + c) and not (c == "er33" and S.agrarie.is_empty()):
			o.append({"t": "Assegna la concessione %s" % m.C[c].n, "c": c, "v": ["conc", c]})
	for t in [1, 2, 3]:
		var gia: int = S.agrarie.filter(func(a): return int(a) == t).size()
		if not S.aula.agrarie_tipo.has(t) and gia < t:
			var L: Dictionary = m.LEGGI_AGRARIE[t]
			o.append({"t": "Legge agraria di tipo %s" % ["I", "II", "III"][t - 1], "d": "costo %d%s · disordini -%d · promotori +%d/+%d Popolarità, chi vota contro -%d" % [L.costo, "" if t == 1 else " a turno", L.dis, L.pro, L.co, L.contro], "v": ["agraria", t]})
	if not S.aula.abrogata:
		for t in S.agrarie:
			if int(t) > 1:
				o.append({"t": "Abroga una legge agraria di tipo %s" % ["I", "II", "III"][int(t) - 1], "v": ["abroga", int(t)]})
				break
	if not S.aula.cfl_tentato:
		for k in m.in_roma():
			if S.sen[k].inf >= 21:
				o.append({"t": "Console a vita: %s" % m.nome(k), "d": "INF %d: se eletto e sopravvive alla Rivoluzione, i %s vincono" % [S.sen[k].inf, m.nome_f(S.sen[k].f)], "c": S.sen[k].carta, "v": ["cfl", k], "sen": k})
	for las in [["pergamo", "Pergamo", 50, "d'Asia"], ["bitinia", "Bitinia", 35, "di Bithynia"]]:
		if S.eventi.has(las[0]):
			var cc: String = m.ufficio("console_campo")
			if cc != "" and S.sen[cc].dove == "roma" and m.n_leg("roma") >= 3 and m.n_flo("roma") >= 3:
				o.append({"t": "Ritira il lascito di %s" % las[1], "d": "il Console sul campo parte con 3 legioni e 3 flotte: %d talenti e la provincia %s" % [las[2], las[3]], "v": ["pergamo", cc, las[0]]})
	o.append({"t": "Chiudi il Senato", "v": ["chiudi"]})
	return o

## restituisce true se il Senato si chiude (chi presiede parte per la guerra)
func esegui(v: Array, f: int, tribuno := false) -> bool:
	match v[0]:
		"guerra":
			return await _manda_in_guerra(v[1], v[2], f, tribuno)
		"richiama":
			var k: String = v[1]
			if await vota({"tipo": "richiama", "t": "Richiamare %s a Roma" % m.nome(k), "cand": k, "firma": "rich|" + k}, f, tribuno):
				_rientra(k)
		"rinforza":
			var k: String = v[1]
			var nl: int = await m.numero(f, "rinforzo_leg", "Quante legioni mandi a %s?" % m.nome(k), "A Roma ci sono %d legioni." % m.n_leg("roma"), 0, m.n_leg("roma"), {"sen": k})
			var nf: int = await m.numero(f, "rinforzo_flo", "Quante flotte?", "A Roma ci sono %d flotte." % m.n_flo("roma"), 0, m.n_flo("roma"), {"sen": k})
			if nl + nf > 0 and await vota({"tipo": "rinforzo", "t": "Rinforzare %s con %d legioni e %d flotte" % [m.nome(k), nl, nf], "cand": k, "leg": nl, "flo": nf, "firma": "rinf|%s|%d|%d" % [k, nl, nf]}, f, tribuno):
				_sposta(nl, nf, "roma", "g:" + k)
				S.aula.nuovi_cmd.append(k)
		"arruola":
			var mx: int = S.tesoro / m.costo_unita()
			var nl: int = await m.numero(f, "arruola_leg", "Quante legioni arruoli?", "Ogni unità costa %d talenti (tesoro %d). Esistono %d legioni su 25." % [m.costo_unita(), S.tesoro, m.esistenti_leg()], 0, mini(mx, 25 - m.esistenti_leg()))
			var nf: int = await m.numero(f, "arruola_flo", "Quante flotte arruoli?", "Esistono %d flotte su 25." % m.esistenti_flo(), 0, mini(mx - nl, 25 - m.esistenti_flo()))
			if nl + nf > 0 and await vota({"tipo": "arruola", "t": "Arruolare %d legioni e %d flotte (%d talenti)" % [nl, nf, (nl + nf) * m.costo_unita()], "leg": nl, "flo": nf, "firma": "arr|%d|%d" % [nl, nf]}, f, tribuno):
				arruola(nl, nf)
		"congeda":
			var nl: int = await m.numero(f, "congeda_leg", "Quante legioni congedi?", "A Roma: %d legioni." % m.n_leg("roma"), 0, m.n_leg("roma"))
			var nf: int = await m.numero(f, "congeda_flo", "Quante flotte congedi?", "A Roma: %d flotte." % m.n_flo("roma"), 0, m.n_flo("roma"))
			if nl + nf > 0 and await vota({"tipo": "congeda", "t": "Congedare %d legioni e %d flotte" % [nl, nf], "leg": nl, "flo": nf, "firma": "cong|%d|%d" % [nl, nf]}, f, tribuno):
				_sposta(nl, nf, "roma", "pool")
				S.aula.congedate = true
		"conc":
			var c: String = v[1]
			var lib: Array = m.in_roma()
			var cd: Dictionary = Accordi.carica_dovuta(m, f, lib)
			if not cd.is_empty() and cd.obbligo:
				lib = cd.cand
			var o := []
			for k in lib:
				o.append({"t": m.nome(k), "d": "%s · %d concessioni" % [m.nome_f(S.sen[k].f), S.sen[k].conc.size()], "c": S.sen[k].carta, "v": k, "sen": k})
			var k: String = await m.scegli(f, "conc_a", "A chi va %s?" % m.C[c].n, "La proposta si vota una sola volta per turno." + Accordi.avviso_carica(m, cd), o, {"conc": c})
			Accordi.esito_carica(m, cd, S.sen[k].f == (cd.patto.cred if not cd.is_empty() else -9))
			fatte["conc|" + c] = true
			if await vota({"tipo": "conc", "t": "Concessione %s a %s" % [m.C[c].n, m.nome(k)], "conc": c, "cand": k, "firma": "conc|" + c}, f, tribuno):
				S.foro_conc.erase(c)
				S.sen[k].conc.append(c)
				m.nota("%s riceve la concessione %s" % [m.nome(k), m.C[c].n], "concessione")
		"revoca_pm":
			if await vota({"tipo": "pontefice_revoca", "t": "Revocare il Pontefice Massimo %s" % m.nome(S.pontefice), "cand": S.pontefice, "firma": "revoca_pm"}, f, tribuno):
				var pm: String = S.pontefice
				S.pontefice = ""
				S.sen[pm].inf = maxi(0, S.sen[pm].inf - 5)
				m.nota("%s non è più Pontefice Massimo (-5 Influenza)" % m.nome(pm), "ufficio")
			else:
				fatte["revoca_pm"] = true
		"guarnigione":
			var p: String = v[1]
			var n: int = await m.numero(f, "guarn_leg", "Quante legioni nella %s?" % m.C[p].n, "Le legioni di guarnigione difendono la provincia (raddoppiano gli eserciti locali, +2 contro i barbari) e le paga lo Stato.", 0, m.n_leg("roma"), {"prov": p})
			if n > 0 and await vota({"tipo": "guarnigione", "t": "Mandare %d legioni di guarnigione nella %s" % [n, m.C[p].n], "prov": p, "leg": n, "firma": "guarn|" + p}, f, tribuno):
				_sposta(n, 0, "roma", "p:" + p)
				S.prov[p].guarn_t = S.turno
			else:
				fatte["guarn|" + p] = true
		"rich_guarn":
			var p: String = v[1]
			if await vota({"tipo": "rich_guarn", "t": "Richiamare la guarnigione della %s" % m.C[p].n, "prov": p, "firma": "rguarn|" + p}, f, tribuno):
				for l in S.leg:
					if l.loc == "p:" + p:
						l.loc = "roma"
		"agraria":
			await _agraria(v[1], f, tribuno)
		"abroga":
			await _abroga(v[1], f, tribuno)
		"cfl":
			S.aula.cfl_tentato = true
			var k: String = v[1]
			await assassinii(k)
			if not S.sen.has(k) or S.sen[k].dove != "roma":
				return false
			if await vota({"tipo": "cfl", "t": "%s Console a vita" % m.nome(k), "cand": k, "vetabile": false, "extra": {S.sen[k].f: S.sen[k].inf}}, f, tribuno):
				S.cfl = k
				m.nota("%s è eletto Console a vita!" % m.nome(k), "cfl")
		"pergamo":
			var qual: String = v[2] if v.size() > 2 else "pergamo"
			var nomel: String = "Pergamo" if qual == "pergamo" else "Bitinia"
			if await vota({"tipo": "pergamo", "t": "Mandare %s a ritirare il lascito di %s" % [m.nome(v[1]), nomel], "firma": qual}, f, tribuno):
				S.eventi.erase(qual)
				S.eventi["pergamo_raccolto"] = int(S.eventi.get("pergamo_raccolto", 0)) + (50 if qual == "pergamo" else 35)
				m.foro_obj.crea_provincia("p02" if qual == "pergamo" else "p03")
				m.nota("Il lascito di %s è raccolto: talenti alle prossime rendite e nasce la provincia" % nomel, "provincia")
	return false

func _sposta(nl: int, nf: int, da: String, a: String) -> void:
	var L: Array = m.leg_a(da)
	L.sort_custom(func(x, y): return int(x.vet) < int(y.vet))
	for i in mini(nl, L.size()):
		L[i].loc = a
	var F: Array = m.flo_a(da)
	for i in mini(nf, F.size()):
		F[i].loc = a
func arruola(nl: int, nf: int) -> void:
	var c: int = m.costo_unita()
	var fatte_l := 0
	var fatte_f := 0
	for l in S.leg:
		if l.loc == "pool" and fatte_l < nl and S.tesoro >= c:
			l.loc = "roma"
			l.vet = false
			l.fed = ""
			S.tesoro -= c
			fatte_l += 1
	# finite le legioni disponibili si arruolano quelle sciolte, che perdono esperienza e fedeltà (2.04.3)
	for l in S.leg:
		if l.loc == "banca" and fatte_l < nl and S.tesoro >= c:
			l.loc = "roma"
			l.vet = false
			l.fed = ""
			S.tesoro -= c
			fatte_l += 1
	for l in S.flo:
		if l.loc == "pool" and fatte_f < nf and S.tesoro >= c:
			l.loc = "roma"
			S.tesoro -= c
			fatte_f += 1
	S.aula.costruite = true
	m.nota("Arruolate %d legioni e %d flotte. Tesoro %d" % [fatte_l, fatte_f, S.tesoro], "arruola")
	for k in m.vivi():
		for cc in S.sen[k].conc:
			if m.C[cc].get("x", "") == "armamenti" and fatte_l > 0:
				S.sen[k].tes += 2 * fatte_l
				if not S.sen[k].corrotte.has(cc): S.sen[k].corrotte.append(cc)
				m.nota("%s incassa %d talenti dagli armamenti" % [m.nome(k), 2 * fatte_l])
			if m.C[cc].get("x", "") == "cantieri" and fatte_f > 0:
				S.sen[k].tes += 3 * fatte_f
				if not S.sen[k].corrotte.has(cc): S.sen[k].corrotte.append(cc)
				m.nota("%s incassa %d talenti dai cantieri navali" % [m.nome(k), 3 * fatte_f])

func _manda_in_guerra(k: String, cid: String, f: int, tribuno: bool) -> bool:
	var ribelle: bool = cid == "ribelle"
	var na: int = 0 if ribelle else m.appoggio(cid)
	var mare: int = 0 if ribelle else m.forza_mare(cid)
	var terra: int = _forza_ribelle() if ribelle else m.forza_terra(cid)
	var nl: int = await m.numero(f, "invia_leg", "Quante legioni con %s?" % m.nome(k), "Forza nemica %d%s. A Roma ci sono %d legioni (MIL di %s: %d, conta al massimo quanto le legioni)." % [terra, (" e %d in mare" % mare) if mare > 0 else "", m.n_leg("roma"), m.nome(k), m.mil_comandante(k)], 0, m.n_leg("roma"), {"sen": k, "guerra": cid})
	var nf := 0
	if not ribelle:
		nf = await m.numero(f, "invia_flo", "Quante flotte?", "Servono almeno %d flotte di appoggio%s. A Roma ci sono %d flotte." % [na, (" e altre per battere %d navi nemiche" % mare) if mare > 0 else "", m.n_flo("roma")], mini(na, m.n_flo("roma")), m.n_flo("roma"), {"sen": k, "guerra": cid})
		if nf < na:
			m.nota("Non ci sono abbastanza flotte di appoggio per la %s" % m.C[cid].n)
			return false
	if nl == 0 and (ribelle or mare == 0):
		return false
	# forza minima: senza consenso non si manda un comandante più debole del nemico
	var forza: int = nl + mini(m.mil_comandante(k), nl)
	var serve: int = mare if mare > 0 else terra
	if mare > 0:
		forza = nf + mini(m.mil_comandante(k), nf)
	if forza < serve and S.sen[k].f != f:
		var ok: bool = await m.si_no(S.sen[k].f, "consenso", "%s accetta di partire?" % m.nome(k), "Le forze proposte (%d) sono inferiori al nemico (%d): serve il consenso del comandante." % [forza, serve], {"sen": k, "guerra": cid})
		if not ok:
			fatte["guerra|%s|%s|%d" % [k, cid, nl]] = true
			return false
	var p := {"tipo": "guerra", "t": "Mandare %s contro %s con %d legioni e %d flotte" % [m.nome(k), "il ribelle" if ribelle else "la " + m.C[cid].n, nl, nf], "cand": k, "guerra": cid, "leg": nl, "flo": nf, "firma": "guerra|%s|%s|%d|%d" % [k, cid, nl, nf]}
	if fatte.has(p.firma):
		return false
	if not await vota(p, f, tribuno):
		return false
	_sposta(nl, nf, "roma", "g:" + k)
	var s: Dictionary = S.sen[k]
	s.dove = "campo"
	s.cmd = cid
	if not ribelle and S.guerre[cid].stato in ["inattiva", "imminente"]:
		S.guerre[cid].stato = "attiva"
	# forze già sulla guerra senza comandante si uniscono
	for l in S.leg:
		if l.loc == "w:" + cid:
			l.loc = "g:" + k
	for l in S.flo:
		if l.loc == "w:" + cid:
			l.loc = "g:" + k
	if s.uff == "dittatore":
		var mh: String = m.ufficio("magister")
		if mh != "":
			S.sen[mh].dove = "campo"
			S.sen[mh].cmd = "con:" + k
	if not S.has("ordine_invii"):
		S.ordine_invii = []
	S.ordine_invii.append(k)
	S.aula.nuovi_cmd.append(k)
	m.nota("%s parte per la guerra" % s.n, "guerra")
	if k == pres():
		m.nota("Chi presiedeva è partito: il Senato si chiude", "senato")
		return true
	return false
func _forza_ribelle() -> int:
	return m.forza_ribelle()
func _forza_ribelle_vecchia() -> int:
	var r: String = S.ribelle
	var u := 0
	for l in S.leg:
		if l.loc == "r":
			u += 2 if l.vet else 1
	return u + mini(S.sen[r].mil, u)
func _rientra(k: String) -> void:
	var s: Dictionary = S.sen[k]
	for l in S.leg:
		if l.loc == "g:" + k:
			l.loc = "roma"
	for l in S.flo:
		if l.loc == "g:" + k:
			l.loc = "roma"
	s.dove = "roma"
	s.cmd = ""
	m.nota("%s torna a Roma" % s.n)

func _agraria(t: int, f: int, tribuno: bool) -> void:
	S.aula.agrarie_tipo.append(t)
	var L: Dictionary = m.LEGGI_AGRARIE[t]
	var o := []
	for k in m.in_roma():
		o.append({"t": m.nome(k), "d": "%s · POP %d" % [m.nome_f(S.sen[k].f), S.sen[k].pop], "c": S.sen[k].carta, "v": k, "sen": k})
	if o.size() < 2:
		return
	var sc: Array = await m.chiedi(f, {"q": "promotori", "k": "multi", "min": 2, "max": 2, "t": "Promotore e co-promotore", "s": "Il primo scelto è il promotore (+%d Popolarità), il secondo il co-promotore (+%d). Se sono della stessa fazione rischiano l'assassinio." % [L.pro, L.co], "o": o, "liv": t})
	if sc.size() != 2:
		return
	var a: String = o[sc[0]].v
	var b: String = o[sc[1]].v
	for x in [a, b]:
		if S.sen[x].f != f:
			if not await m.si_no(S.sen[x].f, "promotore_ok", "%s promuove la legge agraria?" % m.nome(x), "Ti chiedono di fare da promotore di una legge agraria di tipo %d." % t, {"sen": x, "liv": t}):
				m.nota("%s rifiuta di promuovere la legge" % m.nome(x))
				return
	if not tribuno:
		# Lenate può porre il veto a una legge agraria a turno senza Tribuno
		pass
	if await vota({"tipo": "agraria", "t": "Legge agraria di tipo %s (promotori %s e %s)" % [["I", "II", "III"][t - 1], m.nome(a), m.nome(b)], "liv": t, "a": a, "b": b, "firma": "agr|%d" % t}, f, tribuno):
		S.agrarie.append(t)
		S.disordini = maxi(0, S.disordini - L.dis)
		S.sen[a].pop = mini(9, S.sen[a].pop + L.pro)
		S.sen[b].pop = mini(9, S.sen[b].pop + L.co)
		m.nota("Passa la legge agraria: disordini %d" % S.disordini, "agraria")
func _abroga(t: int, f: int, tribuno: bool) -> void:
	S.aula.abrogata = true
	var L: Dictionary = m.LEGGI_AGRARIE[t]
	var pen: Dictionary = {2: [2, 1, 1], 3: [4, 2, 3]}
	var o := []
	for k in m.in_roma(f):
		if S.sen[k].pop >= pen[t][0] + pen[t][1]:
			o.append({"t": m.nome(k), "c": S.sen[k].carta, "v": k, "sen": k})
	if o.is_empty():
		m.nota("Nessuno ha abbastanza popolarità per proporre l'abrogazione")
		return
	var k: String = await m.scegli(f, "abroga_chi", "Chi propone l'abrogazione?", "Il promotore perde Popolarità.", o)
	S.sen[k].pop -= pen[t][0]
	if await vota({"tipo": "abroga", "t": "Abrogare la legge agraria di tipo %s" % ["I", "II", "III"][t - 1], "liv": t, "firma": "abr|%d" % t}, f, tribuno):
		S.agrarie.erase(t)
		S.disordini += pen[t][2]
		for g in S.aula.voti:
			if S.aula.voti[g] == "si":
				for x in m.in_roma(g):
					S.sen[x].pop = maxi(-9, S.sen[x].pop - pen[t][1])
		m.nota("La legge agraria è abrogata: disordini %d" % S.disordini, "agraria")

# ================================================================ contro i Tribuni
## fv ha appena usato un Tribuno: chi ha Concussione o Assassinio di un Tribuno può annullarlo
func _contro_tribuno(fv: int, da: int, cosa: String) -> bool:
	for g in m.giro(maxi(da, 0)):
		if g == fv:
			continue
		var carte: Array = S.f[g].mano.filter(func(c): return m.C[c].t == "intr" and m.C[c].k in ["graft", "omicidio"])
		if carte.is_empty() or m.in_roma(g).is_empty():
			continue
		var o := [{"t": "Lascia stare", "v": []}]
		for c in carte:
			for k in m.in_roma(g):
				if m.C[c].k == "graft":
					o.append({"t": "Concussione: paga %s" % m.nome(k), "d": "1d6 talenti dal suo tesoro (ne ha %d)" % S.sen[k].tes, "c": c, "v": [c, k], "sen": k})
				else:
					o.append({"t": "Assassinio del Tribuno: %s" % m.nome(k), "d": "Con un pari sul dado il Tribuno è annullato; perde Popolarità pari al dado", "c": c, "v": [c, k], "sen": k})
		var v: Array = await m.scegli(g, "contro_tribuno", "Annullare il Tribuno?", "%s: i %s hanno usato un Tribuno. Puoi annullarlo con una carta." % [cosa, m.nome_f(fv)], o, {"contro": fv})
		if v.is_empty():
			continue
		S.f[g].mano.erase(v[0])
		S.scarti.append(v[0])
		var k: String = v[1]
		var d: int = m.d6()
		S.dado = [d]
		var ok := false
		if m.C[v[0]].k == "graft":
			if S.sen[k].tes >= d:
				S.sen[k].tes -= d
				ok = true
				m.nota("Concussione: %s paga %d talenti e il Tribuno dei %s non vale" % [m.nome(k), d, m.nome_f(fv)], "veto")
			else:
				m.nota("Concussione fallita: %s non ha %d talenti" % [m.nome(k), d], "veto")
		else:
			ok = d % 2 == 0
			S.sen[k].pop = maxi(-9, S.sen[k].pop - d)
			m.nota("%s fa assassinare il Tribuno (dado %d): %s. Perde %d Popolarità" % [m.nome(k), d, "il Tribuno non vale" if ok else "fallito", d], "veto")
		IA.ricorda(m, fv, g, -3)
		await _folla(g)
		return ok
	return false
func _folla(g: int) -> void:
	for h in m.giro():
		if h == g or m.in_roma(h).is_empty():
			continue
		var c := ""
		for x in S.f[h].mano:
			if m.C[x].t == "intr" and m.C[x].k == "folla":
				c = x
		if c == "":
			continue
		var ora := 0
		for k in m.in_roma(h):
			ora = maxi(ora, S.sen[k].ora)
		if not await m.si_no(h, "folla", "Folla incitata alla violenza?", "I %s hanno appena colpito un Tribuno. Puoi aizzare la folla: si pescano 1d6 + %d gettoni Mortalità e muoiono i loro senatori a Roma." % [m.nome_f(g), ora], {"contro": g, "carta": c}):
			continue
		S.f[h].mano.erase(c)
		S.scarti.append(c)
		var n: int = m.d6() + ora
		m.nota("I %s aizzano la folla contro i %s: %d gettoni" % [m.nome_f(h), m.nome_f(g), n], "evento")
		IA.ricorda(m, g, h, -5)
		await m.uccidi_gettoni(n, "folla incitata", func(x): return S.sen[x].f == g and S.sen[x].dove == "roma")
		return

# ================================================================ assassinii (1.09.7)
func assassinii(solo := "") -> void:
	for f in m.giro():
		if solo != "" and (not S.sen.has(solo) or S.sen[solo].dove != "roma" or S.sen[solo].f == f):
			continue
		if S.aula.assassinii.has(f) or m.in_roma(f).is_empty():
			continue
		var o := [{"t": "Nessun assassinio", "v": []}]
		for k in m.in_roma():
			var g: int = S.sen[k].f
			if g == f or g < 0 or S.aula.get("bersagli", []).has(g) or k == S.cfl or (solo != "" and k != solo):
				continue
			o.append({"t": "Assassina %s" % m.nome(k), "d": "%s · INF %d · POP %d" % [m.nome_f(g), S.sen[k].inf, S.sen[k].pop], "c": S.sen[k].carta, "v": [k], "sen": k})
		if o.size() == 1:
			continue
		var v: Array = await m.scegli(f, "assassinio", "Un assassinio?", "Puoi tentare un solo assassinio per turno. 1d6 (+1 per ogni carta Assassino): 5 o più ucciso, 3-4 niente, 2 o meno l'assassino è preso, ucciso, e il tuo capo rischia un processo.", o, {"cfl": solo != ""})
		if v.is_empty():
			continue
		var tgt: String = v[0]
		var oo := []
		for k in m.in_roma(f):
			oo.append({"t": m.nome(k), "c": S.sen[k].carta, "v": k, "sen": k})
		var ass: String = await m.scegli(f, "assassino", "Chi colpisce?", "Scegli il tuo senatore assassino.", oo, {"bersaglio": tgt})
		S.aula.assassinii.append(f)
		if not S.aula.has("bersagli"):
			S.aula.bersagli = []
		S.aula.bersagli.append(S.sen[tgt].f)
		await _assassinio(f, ass, tgt)
		if S.fine:
			return
func _assassinio(f: int, ass: String, tgt: String) -> void:
	var mod := 0
	for c in S.f[f].mano.duplicate():
		if m.C[c].t == "intr" and m.C[c].k == "assassino":
			S.f[f].mano.erase(c)
			S.scarti.append(c)
			mod += 1
	var g: int = S.sen[tgt].f
	var guardie := 0
	for c in S.f[g].mano.duplicate():
		if m.C[c].t == "intr" and m.C[c].k == "guardia":
			S.f[g].mano.erase(c)
			S.scarti.append(c)
			guardie += 1
	var pal := 0
	if S.sen[tgt].get("guardia", false):
		pal = 2
		guardie += 1
		m.nota("%s ha una guardia del corpo palese (-2)" % m.nome(tgt))
	var r: int = m.d6() + mod - guardie + (1 if pal > 0 else 0) - pal - m.presagi()
	m.nota("%s (%s) tenta di assassinare %s: risultato %d" % [m.nome(ass), m.nome_f(f), m.nome(tgt), r], "assassinio")
	m.regia({"k": "assassinio", "ass": ass, "vittima": tgt, "riuscito": r >= 5, "preso": r <= 2})
	IA.ricorda(m, g, f, -6)
	var preso := r <= 2
	if r >= 5:
		var pop: int = S.sen[tgt].pop
		await m.morte(tgt, "assassinato")
	for i in guardie:
		if not preso and m.d6() + mod - m.presagi() <= 2:
			preso = true
	if preso:
		m.nota("L'assassino %s è preso!" % m.nome(ass), "assassinio")
		var pop_t: int = S.sen[tgt].pop if S.sen.has(tgt) else 0
		var capo: String = m.capo_f(f)
		var era_capo: bool = capo == ass
		await m.morte(ass, "assassino catturato")
		if capo != "" and not era_capo and S.sen[capo].dove != "morto":
			S.sen[capo].inf = maxi(0, S.sen[capo].inf - 5)
			if S.sen[capo].dove == "roma":
				var p := {"tipo": "processo", "t": "Processo speciale a %s per l'assassinio" % m.nome(capo), "accusato": capo, "grado": "maggiore", "vetabile": false, "extra": {f: S.sen[capo].inf}, "mod_appello": -pop_t, "firma": "spec|" + capo}
				if await vota(p, f_pres(), true):
					await m.morte(capo, "condannato per l'assassinio")
					if pop_t > 0:
						await m.uccidi_gettoni(pop_t, "complice dell'assassinio", func(x): return S.sen[x].f == f and S.sen[x].dove == "roma")
		elif era_capo and pop_t > 0:
			await m.uccidi_gettoni(pop_t, "complice dell'assassinio", func(x): return S.sen[x].f == f and S.sen[x].dove == "roma")

# ================================================================ chiusura
func _chiusura() -> void:
	# richiami automatici
	for k in m.vivi():
		var s: Dictionary = S.sen[k]
		if s.dove != "campo" or not S.guerre.has(s.cmd):
			continue
		var c: String = s.cmd
		var poco: bool = m.n_flo("g:" + k) < m.appoggio(c)
		if m.forza_mare(c) > 0:
			poco = poco or m.n_flo("g:" + k) == 0
		elif m.n_leg("g:" + k) == 0:
			poco = true
		if poco:
			m.nota("%s non ha forze sufficienti ed è richiamato" % s.n)
			_rientra(k)
	for l in S.leg:
		if l.loc.begins_with("w:"):
			l.loc = "roma"
	for l in S.flo:
		if l.loc.begins_with("w:"):
			l.loc = "roma"
	for k in m.in_roma():
		S.sen[k].corr = false
		S.sen[k].magg = false
	m.nota("Il Senato è chiuso", "senato")

func _fine_senato() -> void:
	if S.get("alleanza", 0) > 0:
		var n: int = S.alleanza
		S.alleanza = 0
		var L = m.guerre(["attiva", "nonpers", "inattiva", "imminente"])
		if not L.is_empty():
			var o := []
			for c in L:
				o.append({"t": m.C[c].n, "d": "bottino %d" % int(m.C[c].bottino), "c": c, "v": c})
			var c: String = await m.scegli(m.f_hrao(), "alleanza", "Nuova alleanza", "Un popolo alleato fa chiedere la pace a un nemico: scegli quale guerra esce di scena. Lo Stato incassa %s del bottino." % ("metà" if n == 1 else "tutto"), o)
			var b: int = int(m.C[c].bottino)
			S.tesoro += b / 2 if n == 1 else b
			for l in S.leg:
				if l.loc.begins_with("g:") and S.sen.has(l.loc.substr(2)) and S.sen[l.loc.substr(2)].cmd == c:
					l.loc = "roma"
			for k in m.vivi():
				if S.sen[k].cmd == c:
					_rientra(k)
			S.guerre.erase(c)
			S.ordine_guerre.erase(c)
			if n == 1:
				var pos: int = maxi(0, S.mazzo.size() - 6)
				S.mazzo.insert(pos + m.rng.randi_range(0, mini(6, S.mazzo.size() - pos)), c)
			else:
				for p in m.C[c].crea:
					m.foro_obj.crea_provincia(p)
			m.nota("La %s chiede la pace" % m.C[c].n, "guerra")
