class_name Foro
extends RefCounted
## III. Fase del Foro: iniziative, carte, eventi, persuasioni, cavalieri, giochi. (1.07)

var m

func _init(motore) -> void:
	m = motore

func fase() -> void:
	var S: Dictionary = m.S
	# il tempo passa: gli eventi del turno scorso escono (tranne quelli che restano)
	for e in S.eventi.keys():
		if e in ["presagi_turno", "tempesta", "epidemia", "folla", "disastro", "capomuore"]:
			S.eventi.erase(e)
	S.presagi = 0
	var fatte := 0
	for f in m.giro():
		await iniziativa(f)
		fatte += 1
		if S.fine:
			return
	while fatte < 6 and not S.fine:
		var f: int = await asta()
		await iniziativa(f)
		fatte += 1
	if S.fine:
		return
	await rimetti_ordine()
	if S.era_finita and not S.fine:
		m.fine_era()

# ---------------------------------------------------------------- un'iniziativa
func iniziativa(f: int) -> void:
	var S: Dictionary = m.S
	m.nota("Iniziativa dei %s" % m.nome_f(f), "iniziativa")
	var t: Array = m.dadi(2)
	S.dado = t
	if t[0] + t[1] == 7:
		var e: Array = m.dadi(3)
		S.dado = e
		await evento(m.tabella_eventi()[e[0] + e[1] + e[2]])
	elif not S.mazzo.is_empty():
		await pesca(f, S.mazzo.pop_back())
	if S.fine:
		return
	# persuasione
	await persuasione(f)
	if S.fine:
		return
	await cavalieri(f)
	await giochi(f)
	if not S.f[f].ia or m.capo_f(f) == "":
		pass
	if m.capo_f(f) == "" and not m.vivi(f).is_empty():
		await m.scegli_capo(f)

func pesca(f: int, cid: String) -> void:
	var S: Dictionary = m.S
	var c: Dictionary = m.C[cid]
	m.controlla_era(cid)
	if m.carta_fazione(cid):
		S.f[f].mano.append(cid)
		m.nota("I %s pescano una carta fazione" % m.nome_f(f), "carta")
		return
	match c.t:
		"fam":
			var k := cid
			# uno statista della stessa famiglia già in gioco la prende sotto di sé
			for x in m.vivi():
				var s: Dictionary = S.sen[x]
				if s.sta != "" and s.fam == "" and s.num == int(c.id):
					s.fam = cid
					s.inf = maxi(s.inf, int(c.inf))
					m.nota("La famiglia %s va sotto lo statista %s" % [c.n, s.n], "carta")
					return
			if not S.sen.has(k) or S.sen[k].dove == "morto" or S.sen[k].dove == "mazzo":
				m._crea_senatore(cid)
			S.sen[k].dove = "foro"
			S.sen[k].f = -1
			S.foro_sen.append(k)
			m.nota("Il senatore %s arriva nel Foro" % c.n, "carta")
		"guerra":
			await arriva_guerra(cid)
		"capo":
			arriva_capo(cid)
		"evf":
			match c.k:
				"pergamo":
					S.eventi["pergamo"] = 1
					m.nota("Lascito di Pergamo: lo Stato riceve 50 talenti se il Console sul campo va a ritirarlo con 3 legioni e 3 flotte", "evento")
				"bitinia":
					if S.prov.has("p03"):
						m.nota("Lascito di Bitinia: la Bithynia è già una provincia, la carta si scarta", "evento")
					else:
						S.eventi["bitinia"] = 1
						m.nota("Lascito di Bitinia: lo Stato riceve 35 talenti se il Console sul campo va a ritirarlo con 3 legioni e 3 flotte", "evento")
				"apione":
					if S.prov.has("p05"):
						m.nota("Lascito di Tolomeo Apione: Creta et Cyrenaica è già una provincia", "evento")
					else:
						m.nota("Lascito di Tolomeo Apione: Roma eredita Creta et Cyrenaica", "evento")
						crea_provincia("p05")
				"catilina":
					await catilina()
			S.scarti.append(cid)
		"fine":
			S.era_finita = true
			m.nota("Fine dell'era! La partita finisce con questa fase del Foro.", "fine")

## 2ª Congiura di Catilina: l'HRAO nomina la fazione colpevole
func catilina() -> void:
	var S: Dictionary = m.S
	var h: String = m.hrao()
	if h == "" or S.sen[h].f < 0:
		return
	var fh: int = S.sen[h].f
	var o := []
	for g in S.f.size():
		if g != fh and not m.vivi(g).is_empty():
			o.append({"t": "I %s" % m.nome_f(g), "d": "%d senatori, Influenza %d" % [m.vivi(g).size(), m.influenza_f(g)], "v": g})
	if o.is_empty():
		return
	var g: int = await m.scegli(fh, "catilina", "2ª Congiura di Catilina", "%s deve reprimere la congiura: nomina la fazione colpevole. Si pescano 1d6 gettoni Mortalità e muoiono i suoi senatori; %s perde 1 Popolarità per gettone." % [m.nome(h), m.nome(h)], o)
	var n: int = m.d6()
	m.nota("Congiura di Catilina: %s accusa i %s (%d gettoni)" % [m.nome(h), m.nome_f(g), n], "evento")
	IA.ricorda(m, g, fh, -8)
	S.sen[h].pop = maxi(-9, S.sen[h].pop - n)
	await m.uccidi_gettoni(n, "congiura di Catilina", func(x): return S.sen[x].f == g)

func arriva_guerra(cid: String) -> void:
	var S: Dictionary = m.S
	var c: Dictionary = m.C[cid]
	var sr: String = c.serie
	var stessa := []
	for x in S.ordine_guerre:
		if S.guerre.has(x) and m.C[x].serie == sr:
			stessa.append(x)
	if not stessa.is_empty():
		m._metti_guerra(cid, "imminente")
		for x in stessa:
			if S.guerre[x].stato == "inattiva":
				S.guerre[x].stato = "attiva"
				m.nota("%s si attiva" % m.C[x].n, "guerra")
		m.nota("%s è imminente: si attiverà il prossimo turno" % c.n, "guerra")
		return
	var att: bool = c.att
	var cond: Variant = c.get("cond")
	if cond != null and cond != "":
		var esiste := false
		for p in S.prov:
			if str(cond).find(p) >= 0:
				esiste = true
		if not esiste:
			att = false
	var riv = c.get("riv")
	m._metti_guerra(cid, "attiva" if att else "inattiva")
	# un capo che aspetta in Curia la attiva
	for l in S.capi_curia.duplicate():
		if m.C[l].serie == sr:
			S.capi_curia.erase(l)
			S.guerre[cid].capi.append(l)
			S.guerre[cid].stato = "attiva"
	m.nota("Arriva la %s (%s)" % [c.n, "attiva" if S.guerre[cid].stato == "attiva" else "inattiva"], "guerra")
	if c.get("x", "") == "subito":
		for p in c.crea:
			crea_provincia(p)
	effetti_guerra(cid)
	if m.avanzate() and S.guerre.has(cid) and S.guerre[cid].stato == "attiva":
		await Province.pretendente(m)

## effetti speciali delle carte guerra quando sono in gioco
func effetti_guerra(cid: String) -> void:
	var S: Dictionary = m.S
	if not S.guerre.has(cid):
		return
	var c: Dictionary = m.C[cid]
	match c.get("x", ""):
		"granosic":
			_distruggi_se_c("er44")
		"granoegizio":
			_distruggi_se_c("er08")
		"sociale":
			for x in S.ordine_guerre:
				if x == cid or S.guerre[x].stato != "inattiva":
					continue
				var serie: String = m.C[x].serie
				var coppia := false
				for y in S.ordine_guerre:
					if y != x and m.C[y].serie == serie:
						coppia = true
				if coppia:
					S.guerre[x].stato = "attiva"
					m.nota("La Guerra Sociale attiva la %s" % m.C[x].n, "guerra")
	if S.eventi.has("alleanza_attesa"):
		pass

func arriva_capo(cid: String) -> void:
	var S: Dictionary = m.S
	var sr: String = m.C[cid].serie
	var dove := ""
	for x in S.ordine_guerre:
		if S.guerre.has(x) and m.C[x].serie == sr and S.guerre[x].stato != "imminente":
			if dove == "" or S.guerre[x].stato in ["attiva", "nonpers"]:
				dove = x
	if dove == "":
		S.capi_curia.append(cid)
		m.nota("%s attende nella Curia: nessuna sua guerra in gioco" % m.C[cid].n, "guerra")
		return
	S.guerre[dove].capi.append(cid)
	if S.guerre[dove].stato == "inattiva":
		S.guerre[dove].stato = "attiva"
	m.nota("%s guida la %s (+%d)" % [m.C[cid].n, m.C[dove].n, m.C[cid].f], "guerra")

func crea_provincia(p: String) -> void:
	var S: Dictionary = m.S
	if S.prov.has(p):
		return
	S.prov[p] = {"svil": bool(m.C[p].sempre), "gov": "", "term": 0}
	S.foro_prov.append(p)
	m.nota("Nasce la provincia %s" % m.C[p].n, "provincia")

# ---------------------------------------------------------------- eventi (tabella della Repubblica Antica)
func evento(e: String) -> void:
	var S: Dictionary = m.S
	var n: int = int(S.eventi.get(e, 0)) + 1
	var cid := ""
	for k in m.C:
		if m.C[k].t == "evento" and m.C[k].k == e:
			cid = k
	var titolo: String = m.C[cid].n if n == 1 else m.C[cid].n2
	S.eventi[e] = n
	S.ultimo_evento = {"c": cid, "n": n}
	m.nota("Evento: %s" % titolo, "evento")
	match e:
		"alleati":
			m.nota("Lo Stato riceverà %d talenti nella prossima fase delle rendite" % (50 if n == 1 else 75))
		"alleatodiserta", "nemicodiserta":
			pass
		"siccita":
			m.nota("Siccità: i disordini cresceranno di più")
		"capomuore":
			var capi := []
			for g in S.ordine_guerre:
				if S.guerre.has(g):
					for l in S.guerre[g].capi:
						capi.append([l, g])
			if not capi.is_empty():
				var f: int = m.f_hrao()
				var o := []
				for x in capi:
					o.append({"t": m.C[x[0]].n, "d": "guida la %s" % m.C[x[1]].n, "c": x[0], "v": x})
				var x: Array = await m.scegli(f, "capomuore", "Muore un capo nemico", "Scegli quale capo nemico esce di scena.", o)
				S.guerre[x[1]].capi.erase(x[0])
				m.nota("%s muore" % m.C[x[0]].n, "guerra")
			S.eventi.erase(e)
		"epidemia":
			if n == 1:
				await m.uccidi_gettoni(6, "epidemia", func(k): return S.sen[k].dove == "roma")
			else:
				var morto := false
				for g in m.estrai_gettoni(6):
					var k: String = m._sen_con_numero(g)
					if k != "" and not morto and S.sen[k].dove in ["via", "campo"]:
						morto = true
						await m.morte(k, "epidemia straniera")
		"presagi":
			S.presagi = 1 if n == 1 else n
			var pm: String = S.get("pontefice", "")
			if m.avanzate() and pm != "" and S.sen.has(pm) and S.sen[pm].dove != "morto":
				var pagato: int = mini(20, S.sen[pm].tes)
				S.sen[pm].tes -= pagato
				m.nota("Il Pontefice Massimo %s paga %d talenti per i sacrifici" % [m.nome(pm), pagato])
				if pagato < 20 or n >= 2:
					var resto: int = 20 - pagato
					var g: int = S.sen[pm].f
					var dallacassa: int = mini(S.f[g].tesoro, resto + 10)
					S.f[g].tesoro -= dallacassa
					S.tesoro -= maxi(0, resto - dallacassa)
					S.pontefice = ""
					S.sen[pm].magg = true
					S.sen[pm].inf = maxi(0, S.sen[pm].inf - 5)
					m.nota("Gli dèi sono contrari: %s perde la carica di Pontefice Massimo (-5 Influenza)" % m.nome(pm), "ufficio")
			else:
				S.tesoro -= 20
				m.nota("Lo Stato paga 20 talenti per sacrifici e restauri dei templi")
			if S.tesoro < 0:
				await m.bancarotta()
		"carenza":
			S.carenza += 1
			m.nota("Arruolare costa ora %d talenti per unità" % m.costo_unita())
		"folla":
			var lim: int = S.disordini + (0 if n == 1 else m.d6())
			await m.uccidi_gettoni(lim, "violenza della folla", func(k): return S.sen[k].dove == "roma" and S.sen[k].pop < S.disordini + (0 if n == 1 else 1))
		"disastro":
			S.tesoro -= 50
			m.nota("Lo Stato paga 50 talenti di soccorsi")
			if S.tesoro < 0:
				await m.bancarotta()
				return
			var r: int = m.d6()
			var nomi := {1: "er35", 2: "er35", 3: "er29", 4: "er29", 5: "er13", 6: "er43"}
			distruggi_concessione(nomi[r])
		"alleanza":
			S.alleanza = n
			m.nota("Alla fine del Senato l'HRAO sceglie una guerra che chiede la pace")
		"rifugio":
			S.rifugio = n
		"rodi":
			if m.guerre(["attiva", "nonpers", "inattiva", "imminente"]).filter(func(g): return int(m.C[g].fs) > 0 or int(m.C[g].nav) > 0).is_empty():
				m.nota("Nessuna guerra richiede flotte: l'evento non ha effetto")
				S.eventi.erase(e)
			else:
				var q: int = 8 if n == 1 else 4
				var dati := 0
				for l in S.flo:
					if l.loc == "pool" and dati < q:
						l.loc = "roma"
						l.rodi = true
						dati += 1
				m.nota("Rodi presta %d flotte a Roma" % dati, "evento")
		"tempesta":
			var q: int = m.d6(2)
			var via := 0
			for l in S.flo:
				if l.loc != "pool" and via < q:
					l.loc = "pool"
					via += 1
			m.nota("La tempesta affonda %d flotte romane" % via, "evento")
			if n == 1:
				S.eventi.erase(e)
		"verre":
			pass
		"barbari", "disordini", "pretendente":
			if m.avanzate():
				m.nota({"barbari": "Le province di frontiera dovranno respingere i barbari all'inizio delle prossime rendite", "disordini": "Le province non sviluppate rischiano la rivolta all'inizio delle prossime rendite", "pretendente": "Alla prossima guerra attiva una provincia a caso si ribellerà"}[e])
			else:
				m.nota("Questo evento fa parte delle regole avanzate: in questa partita non ha effetto")
				S.eventi.erase(e)
		_:
			m.nota("Questo evento fa parte delle regole avanzate: in questa partita non ha effetto")
			S.eventi.erase(e)

func distruggi_concessione(cid: String) -> void:
	var S: Dictionary = m.S
	for k in m.vivi():
		if S.sen[k].conc.has(cid):
			S.sen[k].conc.erase(cid)
			S.curia_conc.append(cid)
			m.nota("La concessione %s di %s è distrutta" % [m.C[cid].n, m.nome(k)], "concessione")
			return
	if S.foro_conc.has(cid):
		S.foro_conc.erase(cid)
		S.curia_conc.append(cid)
		m.nota("La concessione %s è distrutta" % m.C[cid].n, "concessione")

# ---------------------------------------------------------------- persuasione (1.07.4)
func base_persuasione(p: String, t: String, f: int) -> int:
	var S: Dictionary = m.S
	var a: Dictionary = S.sen[p]
	var b: Dictionary = S.sen[t]
	var lea: int = b.lea
	if b.sta != "":
		for x in m.C[b.sta].nem:
			for y in m.vivi(b.f):
				if S.sen[y].sta != "" and str(m.C[S.sen[y].sta].id) == x:
					lea = 0
		for x in m.C[b.sta].ami:
			for y in m.vivi(f):
				if S.sen[y].sta != "" and str(m.C[S.sen[y].sta].id) == x:
					lea = 0
	var base: int = a.ora + a.inf - lea - b.tes
	if b.f >= 0:
		base -= 7
	return base + (1 if m.presagi() > 0 else 0)

func bersagli(f: int) -> Array:
	var S: Dictionary = m.S
	var L: Array = S.foro_sen.duplicate()
	for k in m.in_roma():
		if S.sen[k].f != f and S.sen[k].f >= 0 and m.capo_f(S.sen[k].f) != k:
			L.append(k)
	return L

func persuasione(f: int) -> void:
	var S: Dictionary = m.S
	var pers: Array = m.in_roma(f)
	var tg := bersagli(f)
	if pers.is_empty() or tg.is_empty():
		return
	var o := []
	for t in tg:
		var best := ""
		var bb := -99
		for p in pers:
			var b := base_persuasione(p, t, f)
			if b > bb:
				bb = b
				best = p
		var s: Dictionary = S.sen[t]
		o.append({"t": s.n, "d": "%s · numero base %d con %s%s" % ["nel Foro" if s.f < 0 else "dei " + m.nome_f(s.f), bb, m.nome(best), (" · %d talenti" % s.tes) if s.tes > 0 else ""], "c": s.carta, "v": t, "sen": t, "base": bb, "chi": best})
	o.append({"t": "Nessuna persuasione", "v": ""})
	var t: String = await m.scegli(f, "persuadi", "Persuasione", "Un tuo senatore a Roma può convincere un senatore del Foro o di un'altra fazione a passare con te: riesce se 2d6 (meno di 10) non supera il numero base. Base = Oratoria + Influenza - Lealtà - talenti del bersaglio (-7 se ha già una fazione).", o)
	if t == "":
		return
	var oo := []
	for p in pers:
		oo.append({"t": m.nome(p), "d": "numero base %d, %d talenti" % [base_persuasione(p, t, f), S.sen[p].tes], "c": S.sen[p].carta, "v": p, "sen": p})
	var p: String = oo[0].v if oo.size() == 1 else await m.scegli(f, "persuasore", "Chi persuade %s?" % m.nome(t), "Scegli il tuo oratore.", oo, {"bersaglio": t})
	# seduzione o ricatto: tentativo senza contro-corruzione
	var carta := ""
	for c in S.f[f].mano:
		if m.C[c].t == "intr" and m.C[c].k in ["seduzione", "ricatto"] and m.capo_f(S.sen[t].f) != t:
			carta = c
	var senza := false
	if carta != "":
		senza = await m.si_no(f, "seduzione", "Giochi %s?" % m.C[carta].n, "Con questa carta gli altri non possono spendere talenti per difendere %s." % m.nome(t), {"carta": carta})
		if senza:
			S.f[f].mano.erase(carta)
			S.scarti.append(carta)
			m.nota("I %s giocano %s" % [m.nome_f(f), m.C[carta].n], "carta")
	var base: int = base_persuasione(p, t, f)
	var corr := 0
	var contro := 0
	var spesi := {}
	var giro := 0
	while true:
		giro += 1
		var max_c: int = S.sen[p].tes - corr
		var add: int = await m.numero(f, "corrompi", "Corruzione", "Numero base ora %d. Quanti talenti di %s spendi per aumentarlo? (vanno al bersaglio comunque vada)" % [base + corr - contro, m.nome(p)], 0, max_c, {"base": base + corr - contro, "bersaglio": t, "persuasore": p})
		corr += add
		if senza:
			break
		var nuovo := 0
		for g in m.giro():
			if g == f:
				continue
			var cassa: int = S.f[g].tesoro - int(spesi.get(g, 0))
			if cassa <= 0:
				continue
			var x: int = await m.numero(g, "controcorrompi", "Difendi %s?" % m.nome(t), "%s (%s) prova a convincere %s: numero base %d. Puoi spendere talenti della cassa di fazione per abbassarlo." % [m.nome(p), m.nome_f(f), m.nome(t), base + corr - contro], 0, cassa, {"base": base + corr - contro, "bersaglio": t, "persuasore": p, "chi": f})
			if x > 0:
				spesi[g] = int(spesi.get(g, 0)) + x
				contro += x
				nuovo += x
				m.nota("I %s spendono %d talenti contro la persuasione" % [m.nome_f(g), x])
		if nuovo == 0 or giro > 4 or S.sen[p].tes - corr <= 0:
			if nuovo == 0:
				break
	var fin: int = base + corr - contro
	S.sen[p].tes -= corr
	for g in spesi:
		S.f[g].tesoro -= spesi[g]
	S.sen[t].tes += corr + contro
	var d: Array = m.dadi(2)
	S.dado = d
	var r: int = d[0] + d[1]
	var lim := 9 if S.era_finita else 10
	var ok: bool = r < lim and r <= fin
	m.nota("%s prova a convincere %s: numero base %d, esce %d: %s" % [m.nome(p), m.nome(t), fin, r, "riesce!" if ok else "fallisce"], "persuasione")
	if ok:
		var da: int = S.sen[t].f
		if da < 0:
			S.foro_sen.erase(t)
		S.sen[t].f = f
		S.sen[t].dove = "roma" if S.sen[t].dove in ["foro", "roma"] else S.sen[t].dove
		IA.ricorda(m, da, f, -3)
	elif senza and carta != "" and m.C[carta].k == "ricatto":
		var x: int = m.d6(2)
		S.sen[t].inf = maxi(0, S.sen[t].inf - x)
		S.sen[t].pop = maxi(-9, S.sen[t].pop - x)
		m.nota("Il ricatto fallisce: %s perde %d Influenza e Popolarità" % [m.nome(t), x])

# ---------------------------------------------------------------- cavalieri e giochi
func cavalieri(f: int) -> void:
	var S: Dictionary = m.S
	var L: Array = m.in_roma(f)
	if L.is_empty():
		return
	var o := []
	for k in L:
		o.append({"t": "Attira un cavaliere con %s" % m.nome(k), "d": "%d cavalieri, %d talenti: serve 1d6 + talenti ≥ 6" % [S.sen[k].cav, S.sen[k].tes], "c": S.sen[k].carta, "v": ["attira", k], "sen": k})
	var tot := 0
	for k in m.vivi(f):
		tot += S.sen[k].cav
	if tot > 0:
		o.append({"t": "Spremi i tuoi cavalieri", "d": "Ognuno rende 1d6 talenti ma ti lascia", "v": ["spremi"]})
	o.append({"t": "Niente cavalieri", "v": ["no"]})
	var v: Array = await m.scegli(f, "cavalieri", "Cavalieri", "I cavalieri danno un voto e un talento a turno.", o)
	if v[0] == "attira":
		var k: String = v[1]
		var t: int = await m.numero(f, "talenti_cav", "Quanti talenti spendi?", "%s ha %d talenti. Con 1d6 + talenti ≥ 6 arriva un cavaliere." % [m.nome(k), S.sen[k].tes], 0, mini(5, S.sen[k].tes), {"sen": k})
		S.sen[k].tes -= t
		var d: int = m.d6()
		S.dado = [d]
		var bonus: int = (1 if S.sen[k].sta != "" and m.C[S.sen[k].sta].dote == "mario" else 0) + (1 if S.get("servilia", -1) == f else 0)
		if S.has("proscritti"):
			bonus += -99 if int(S.proscritti) == f else 1
		if d + t + bonus - m.presagi() >= 6:
			S.sen[k].cav += 1
			m.nota("%s attira un cavaliere (dado %d + %d talenti)" % [m.nome(k), d, t], "cavaliere")
		else:
			m.nota("%s non attira cavalieri (dado %d + %d talenti)" % [m.nome(k), d, t])
	elif v[0] == "spremi":
		for k in m.vivi(f):
			var s: Dictionary = S.sen[k]
			if s.cav > 0:
				var n: int = s.cav
				var tot2: int = m.d6(n)
				s.tes += tot2
				s.cav = 0
				m.nota("%s spreme %d cavalieri: %d talenti" % [s.n, n, tot2])

func giochi(f: int) -> void:
	var S: Dictionary = m.S
	if S.disordini <= 0:
		return
	var o := []
	for k in m.vivi(f):
		var s: Dictionary = S.sen[k]
		if s.rib:
			continue
		for gi in m.GIOCHI.size():
			var g: Array = m.GIOCHI[gi]
			if s.tes >= g[1]:
				o.append({"t": "%s offre %s" % [s.n, g[0]], "d": "costa %d talenti · Popolarità +%d · Disordini -%d" % [g[1], g[2], g[2]], "c": s.carta, "v": [k, gi], "sen": k})
	if o.is_empty():
		return
	o.append({"t": "Niente giochi", "v": []})
	var v: Array = await m.scegli(f, "giochi", "Giochi pubblici", "Offrire i giochi rende popolari e calma il popolo (disordini %d)." % S.disordini, o)
	if v.is_empty():
		return
	var g: Array = m.GIOCHI[v[1]]
	var s: Dictionary = S.sen[v[0]]
	s.tes -= g[1]
	s.pop = mini(9, s.pop + g[2])
	S.disordini = maxi(0, S.disordini - g[2])
	m.nota("%s offre i giochi (%s): Popolarità %d, disordini %d" % [s.n, g[0], s.pop, S.disordini], "giochi")

# ---------------------------------------------------------------- asta per le iniziative in più (meno di 6 fazioni)
func asta() -> int:
	var S: Dictionary = m.S
	var best := -1
	var offerta := 0
	var chi := ""
	for f in m.giro():
		var L: Array = m.in_roma(f)
		var mx := 0
		var k := ""
		for x in L:
			if S.sen[x].tes > mx:
				mx = S.sen[x].tes
				k = x
		if mx <= offerta:
			continue
		var b: int = await m.numero(f, "asta", "Asta per un'iniziativa", "Si mette all'asta un'iniziativa in più. Offerta più alta: %d. Paga un tuo senatore a Roma (%s ha %d talenti). 0 per non offrire." % [offerta, m.nome(k), mx], 0, mx, {"offerta": offerta})
		if b > offerta:
			offerta = b
			best = f
			chi = k
	if best < 0:
		return m.f_hrao()
	S.sen[chi].tes -= offerta
	m.nota("I %s comprano un'iniziativa per %d talenti" % [m.nome_f(best), offerta], "iniziativa")
	return best

# ---------------------------------------------------------------- rimettere ordine a Roma (1.07.8)
func rimetti_ordine() -> void:
	var S: Dictionary = m.S
	for k in m.vivi():
		if S.sen[k].uff != "":
			S.sen[k].magg = true
	# rivolte degli schiavi contro gli appaltatori delle tasse
	var nomi_app := {1: "er47", 2: "er48", 3: "er49", 4: "er50", 5: "er51", 6: "er52"}
	for x in m.attive():
		var contro: bool = m.C[x].get("x", "") == "appaltatori"
		for l in S.guerre[x].capi:
			if m.C[l].get("x", "") == "appaltatori" and m.C[x].get("x", "") == "appaltatori":
				contro = true
		if contro:
			var r: int = m.d6()
			m.nota("La %s minaccia gli appaltatori: dado %d" % [m.C[x].n, r])
			_distruggi_se_c(nomi_app[r])
		effetti_guerra(x)
	# appaltatori delle tasse e Annibale
	if m.attive().has("er06"):
		var r: int = m.d6()
		var nomi := {1: "er47", 2: "er48", 3: "er49", 4: "er50", 5: "er51", 6: "er52"}
		m.nota("La 2ª Guerra Punica minaccia gli appaltatori: dado %d" % r)
		_distruggi_se_c(nomi[r])
		if S.guerre["er06"].capi.has("er28"):
			var r2: int = m.d6()
			m.nota("Annibale minaccia gli appaltatori: dado %d" % r2)
			_distruggi_se_c(nomi[r2])
	# senatori e concessioni in Curia
	for k in S.curia_sen.duplicate():
		if m.d6() >= 5:
			S.curia_sen.erase(k)
			S.sen[k].dove = "foro"
			S.foro_sen.append(k)
			m.nota("%s torna dalla Curia al Foro" % m.nome(k))
	for c in S.curia_conc.duplicate():
		if m.d6() >= 5:
			S.curia_conc.erase(c)
			S.foro_conc.append(c)
			m.nota("La concessione %s torna nel Foro" % m.C[c].n)
	for l in S.capi_curia.duplicate():
		if m.d6() >= 5:
			S.capi_curia.erase(l)
			m.nota("%s muore di vecchiaia" % m.C[l].n)
	# il commissario agrario torna nel Foro senza leggi agrarie
	if S.agrarie.is_empty():
		for k in m.vivi():
			if S.sen[k].conc.has("er33"):
				S.sen[k].conc.erase("er33")
				S.foro_conc.append("er33")

func _distruggi_se_c(c: String) -> void:
	for k in m.vivi():
		if m.S.sen[k].conc.has(c):
			distruggi_concessione(c)
			return
	if m.S.foro_conc.has(c):
		distruggi_concessione(c)
