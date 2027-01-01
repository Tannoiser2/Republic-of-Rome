class_name Accordi
extends RefCounted
## Trattative prima dei voti: talenti in cambio di voti.
## Accordo pubblico: vincola, il gioco lo fa rispettare (1.04.3). Privato: chi tradisce non paga nulla (1.04.4).

static func trattativa(m, p: Dictionary, prop: int) -> void:
	var S: Dictionary = m.S
	if p.tipo in ["processo"]:
		return
	for pt in patti(m):
		if p.tipo != "cfl" and pt.stato == "aperto" and pt.cosa == "voto" and pt.cred == prop and m.voti_f(pt.deb) > 0:
			S.accordi.append({"da": prop, "a": pt.deb, "t": 0, "firma": p.get("firma", p.t), "pub": pt.pub, "stato": "atteso", "turno": S.turno, "patto": true})
			pt.stato = "usato"
			m.nota("I %s avevano promesso il loro sì alla prossima proposta dei %s%s" % [m.nome_f(pt.deb), m.nome_f(prop), "" if pt.pub else " (in privato)"], "accordo")
	if S.f[prop].ia:
		await _offerte_ia(m, p, prop)
	else:
		await _offerte_umano(m, p, prop)
	# una fazione IA può chiedere al proponente umano qualcosa in cambio del suo voto
	if not S.f[prop].ia:
		await _richieste_ia(m, p, prop)

static func _offerte_ia(m, p: Dictionary, prop: int) -> void:
	var S: Dictionary = m.S
	var prev: Dictionary = IA.prevedi(m, p, prop)
	if prev.si > prev.no:
		return
	var cassa: int = S.f[prop].tesoro
	var mia: float = IA.utilita(m, prop, p)
	if mia < 4:
		return
	var budget: int = mini(cassa, int(mia * 1.2))
	var carica_data := false
	# corteggia chi vota no con meno convinzione e ha abbastanza voti
	var cand := []
	for f in S.f.size():
		if f == prop or m.voti_f(f) == 0:
			continue
		var u: float = IA.utilita(m, f, p)
		if u < 0:
			cand.append([f, u])
	cand.sort_custom(func(a, b): return a[1] > b[1])
	for c in cand:
		if prev.si > prev.no:
			break
		var f: int = c[0]
		var serve: float = -c[1]
		var prezzo: int = int(ceil(serve * 1.1)) + 1
		var cosa := "talenti"
		if prezzo > budget or cassa < 3:
			# promesse solo una volta per Senato alla stessa fazione, e una sola offerta di questo tipo per voto
			var gia: Array = S.aula.get("promesse_offerte", [])
			if gia.has("%d>%d" % [prop, f]) or mia < 6:
				continue
			gia.append("%d>%d" % [prop, f])
			S.aula.promesse_offerte = gia
			if not carica_data and puo_dare_carica(m, prop):
				cosa = "carica"
			else:
				cosa = "voto"
			carica_data = true
		prezzo = clampi(prezzo, 2, maxi(2, budget))
		var pub: bool = S.f[prop].carattere.onesta > .5
		var ok := false
		if S.f[f].ia:
			var val: float = float(prezzo) if cosa == "talenti" else valore_patto(m, cosa, prop)
			ok = val >= serve * IA.diffidenza(m, f, prop)
		else:
			ok = await m.si_no(f, "offerta", "Offerta dei %s" % m.nome_f(prop), "I %s ti offrono %s se voti a favore di: %s. Accordo %s." % [m.nome_f(prop), descrivi(m, cosa, prezzo, f), p.t, "pubblico: il gioco lo fa rispettare" if pub else "privato: potrebbero non mantenere"], {"proposta": p, "da": prop, "talenti": prezzo if cosa == "talenti" else 0, "cosa": cosa})
		m.regia({"k": "accordo", "da": prop, "a": f, "ok": ok, "segreto": not pub})
		m.nota("I %s offrono ai %s %s per il loro sì%s: %s" % [m.nome_f(prop), m.nome_f(f), descrivi(m, cosa, prezzo, f), "" if pub else " (in privato)", "accettano" if ok else "rifiutano"], "accordo")
		if ok:
			S.accordi.append({"da": prop, "a": f, "t": prezzo if cosa == "talenti" else 0, "firma": p.get("firma", p.t), "pub": pub, "stato": "atteso", "turno": S.turno})
			if cosa == "talenti":
				budget -= prezzo
			else:
				nuovo_patto(m, prop, f, cosa, pub)
				carica_data = carica_data or cosa == "carica"
			prev.si += m.voti_f(f)
			prev.no -= m.voti_f(f)

static func _offerte_umano(m, p: Dictionary, prop: int) -> void:
	var S: Dictionary = m.S
	var fatte := []
	while true:
		var o := [{"t": "Vai al voto", "v": -1}]
		var prev: Dictionary = IA.prevedi(m, p, prop)
		for f in S.f.size():
			if f == prop or fatte.has(f) or m.voti_f(f) == 0:
				continue
			var u: float = IA.utilita(m, f, p) if S.f[f].ia else 0.0
			var umore: String = "favorevoli" if u > .5 else ("contrari" if u < -.5 else "incerti")
			o.append({"t": "Tratta con i %s" % m.nome_f(f), "d": "%d voti · %s" % [m.voti_f(f), umore if S.f[f].ia else "giocatore umano"], "v": f})
		if o.size() == 1:
			return
		var f: int = await m.scegli(prop, "tratta", "Trattative", "Si prevedono %d sì e %d no. Puoi promettere talenti in cambio di voti: si pagano alle prossime rendite dalla cassa della fazione." % [prev.si, prev.no], o, {"proposta": p})
		if f < 0:
			return
		fatte.append(f)
		var oc := [{"t": "Talenti", "d": "pagati alle prossime rendite dalla cassa della fazione", "v": "talenti"}]
		if puo_dare_carica(m, prop):
			oc.append({"t": "Una carica per uno dei loro", "d": "proporrai un loro senatore alla prossima carica che assegni (consoli, Censore, governatore, concessione)", "v": "carica"})
		oc.append({"t": "Il vostro sì alla loro prossima proposta", "d": "vale fino alla fine del prossimo turno", "v": "voto"})
		var cosa: String = await m.scegli(prop, "tratta_cosa", "Cosa offri ai %s?" % m.nome_f(f), "In cambio del loro sì a: %s" % p.t, oc, {"proposta": p, "a": f})
		var t := 0
		if cosa == "talenti":
			t = await m.numero(prop, "tratta_t", "Quanti talenti offri ai %s?" % m.nome_f(f), "Nella cassa della fazione hai %d talenti." % S.f[prop].tesoro, 1, maxi(1, S.f[prop].tesoro + 20))
		var pub: bool = await m.scegli(prop, "tratta_pub", "Accordo pubblico o privato?", "Pubblico: tutti lo sanno e il gioco obbliga entrambi a rispettarlo. Privato: nessuna garanzia per nessuno.", [{"t": "Pubblico", "v": true}, {"t": "Privato", "v": false}])
		var ok: bool
		if S.f[f].ia:
			var u: float = IA.utilita(m, f, p)
			var fiducia: float = 1.0 if pub else IA.diffidenza(m, f, prop)
			var val: float = float(t) if cosa == "talenti" else valore_patto(m, cosa, prop)
			ok = u >= 0 or val >= -u * fiducia
			if ok and u >= 2:
				m.nota("I %s: «Avremmo votato sì comunque, ma i talenti fanno sempre comodo.»" % m.nome_f(f), "voce")
		else:
			ok = await m.si_no(f, "offerta", "Offerta dei %s" % m.nome_f(prop), "I %s ti offrono %s se voti a favore di: %s (%s)." % [m.nome_f(prop), descrivi(m, cosa, t, f), p.t, "pubblico" if pub else "privato"], {"proposta": p, "da": prop, "talenti": t, "cosa": cosa})
		m.nota("I %s offrono ai %s %s: %s" % [m.nome_f(prop), m.nome_f(f), descrivi(m, cosa, t, f), "accettano" if ok else "rifiutano"], "accordo")
		if ok:
			S.accordi.append({"da": prop, "a": f, "t": t, "firma": p.get("firma", p.t), "pub": pub, "stato": "atteso", "turno": S.turno})
			if cosa != "talenti":
				nuovo_patto(m, prop, f, cosa, pub)

static func _richieste_ia(m, p: Dictionary, prop: int) -> void:
	var S: Dictionary = m.S
	var carica_chiesta := false
	for f in S.f.size():
		if f == prop or not S.f[f].ia or m.voti_f(f) == 0:
			continue
		var u: float = IA.utilita(m, f, p)
		if u >= 0 or u < -12 or S.accordi.any(func(a): return a.a == f and a.firma == p.get("firma", p.t)):
			continue
		var prezzo: int = int(ceil(-u * 1.3)) + 2
		var cosa := "talenti"
		var car: Dictionary = S.f[f].carattere
		# chi è ambizioso preferisce una carica ai soldi; chi ha bisogno di voti chiede i vostri
		if not carica_chiesta and puo_dare_carica(m, prop) and -u <= valore_patto(m, "carica", prop) + 2 and (S.f[prop].tesoro < prezzo or m.rng.randf() < .35 + car.get("audacia", .5) * .3):
			cosa = "carica"
		elif S.f[prop].tesoro < prezzo:
			if -u <= valore_patto(m, "voto", prop) + 1:
				cosa = "voto"
			else:
				continue
		var testo: String = {"talenti": "«Per %d talenti i nostri %d voti sono tuoi.»" % [prezzo, m.voti_f(f)], "carica": "«I nostri %d voti sono tuoi, se alla prossima carica che assegni proporrai uno dei nostri.»" % m.voti_f(f), "voto": "«I nostri %d voti sono tuoi, se voterai sì alla nostra prossima proposta.»" % m.voti_f(f)}[cosa]
		var ok: bool = await m.si_no(prop, "richiesta", "I %s chiedono qualcosa" % m.nome_f(f), testo + " Accordo pubblico%s." % (", pagato alle prossime rendite" if cosa == "talenti" else ": il gioco lo farà rispettare"), {"proposta": p, "da": f, "talenti": prezzo if cosa == "talenti" else 0, "cosa": cosa})
		if ok:
			S.accordi.append({"da": prop, "a": f, "t": prezzo if cosa == "talenti" else 0, "firma": p.get("firma", p.t), "pub": true, "stato": "atteso", "turno": S.turno})
			m.regia({"k": "accordo", "da": prop, "a": f, "ok": true, "segreto": false})
			m.nota("Accordo: i %s votano sì in cambio di %s" % [m.nome_f(f), descrivi(m, cosa, prezzo, f)], "accordo")
			if cosa != "talenti":
				nuovo_patto(m, prop, f, cosa, true)
				carica_chiesta = carica_chiesta or cosa == "carica"

## chi aveva promesso il voto ha mantenuto?
static func dopo_voto(m, p: Dictionary, f: int, v: String) -> void:
	var S: Dictionary = m.S
	for a in S.accordi:
		if a.a == f and a.stato == "atteso" and a.firma == p.get("firma", p.t):
			if v == "si":
				a.stato = "dovuto"
			else:
				a.stato = "tradito"
				m.regia({"k": "tradimento", "da": f, "a": a.da})
				m.nota("Tradimento! I %s avevano promesso il sì ai %s" % [m.nome_f(f), m.nome_f(a.da)], "tradimento")
				IA.ricorda(m, a.da, f, -8)
				IA.battuta(m, f, "tradisce")

static func paga(m) -> void:
	var S: Dictionary = m.S
	for a in S.accordi:
		if a.stato != "dovuto":
			continue
		if int(a.t) <= 0:
			a.stato = "chiuso"
			continue
		var paga := true
		if not a.pub:
			if S.f[a.da].ia:
				paga = S.f[a.da].carattere.onesta > m.rng.randf() * .9
			else:
				paga = await m.si_no(a.da, "paga_privato", "Paghi i %s?" % m.nome_f(a.a), "Avevi promesso in privato %d talenti ai %s per il loro voto, e loro hanno mantenuto. Nessuno ti può obbligare..." % [a.t, m.nome_f(a.a)], {"accordo": a})
		if paga:
			var t: int = mini(a.t, S.f[a.da].tesoro)
			S.f[a.da].tesoro -= t
			var resto: int = a.t - t
			for k in m.vivi(a.da):
				var x: int = mini(resto, S.sen[k].tes)
				S.sen[k].tes -= x
				resto -= x
				t += x
			S.f[a.a].tesoro += t
			m.nota("I %s pagano %d talenti ai %s come d'accordo" % [m.nome_f(a.da), t, m.nome_f(a.a)], "accordo")
			IA.ricorda(m, a.a, a.da, 2)
		else:
			m.nota("I %s non pagano i %s: l'accordo privato non valeva nulla" % [m.nome_f(a.da), m.nome_f(a.a)], "tradimento")
			IA.ricorda(m, a.a, a.da, -8)
		a.stato = "chiuso"
	S.accordi = S.accordi.filter(func(a): return a.stato in ["atteso", "dovuto"] and a.turno >= S.turno - 1)
	for pt in patti(m):
		if pt.stato == "aperto" and int(pt.scad) < S.turno:
			pt.stato = "scaduto"
			m.nota("Scade senza occasione la promessa dei %s ai %s (%s)" % [m.nome_f(pt.deb), m.nome_f(pt.cred), "una carica" if pt.cosa == "carica" else "il voto"], "accordo")
	S.patti = patti(m).filter(func(pt): return pt.stato == "aperto")

# ================================================================ patti: promesse di cariche e di voti futuri
static func patti(m) -> Array:
	if not m.S.has("patti"):
		m.S.patti = []
	return m.S.patti

## una carica si può promettere solo da chi presiede e se ce ne sono ancora da assegnare
static func puo_dare_carica(m, f: int) -> bool:
	var S: Dictionary = m.S
	if m.senato_obj == null or m.senato_obj.f_pres() != f:
		return false
	if patti(m).any(func(pt): return pt.stato == "aperto" and pt.cosa == "carica" and pt.deb == f):
		return false
	return true

static func valore_patto(m, cosa: String, deb: int) -> float:
	match cosa:
		"carica":
			return 7.0
		"voto":
			return minf(9.0, 1.5 + m.voti_f(deb) * .5)
	return 0.0

static func descrivi(m, cosa: String, t: int, a: int) -> String:
	match cosa:
		"carica":
			return "la prossima carica a un senatore dei %s" % m.nome_f(a)
		"voto":
			return "il sì alla prossima proposta dei %s" % m.nome_f(a)
	return "%d talenti" % t

static func nuovo_patto(m, deb: int, cred: int, cosa: String, pub: bool) -> void:
	patti(m).append({"deb": deb, "cred": cred, "cosa": cosa, "pub": pub, "stato": "aperto", "scad": m.S.turno + 1})

## il presidente deve proporre qualcuno di un'altra fazione? restituisce {patto, cand, obbligo}
static func carica_dovuta(m, deb: int, candidati: Array) -> Dictionary:
	var S: Dictionary = m.S
	for pt in patti(m):
		if pt.stato != "aperto" or pt.cosa != "carica" or pt.deb != deb:
			continue
		var c := candidati.filter(func(k): return S.sen[k].f == pt.cred)
		if c.is_empty():
			continue
		var obbligo: bool = pt.pub
		if not obbligo and S.f[deb].ia:
			if not pt.has("onora"):
				pt.onora = S.f[deb].carattere.onesta + IA.rapporto(m, deb, pt.cred) / 30.0 > m.rng.randf() * .9
			obbligo = pt.onora
		return {"patto": pt, "cand": c, "obbligo": obbligo}
	return {}

static func avviso_carica(m, cd: Dictionary) -> String:
	if cd.is_empty():
		return ""
	if cd.obbligo:
		return " Accordo con i %s: devi proporre uno dei loro." % m.nome_f(cd.patto.cred)
	return " Avevi promesso in privato ai %s di proporre uno dei loro: nessuno ti obbliga." % m.nome_f(cd.patto.cred)

static func esito_carica(m, cd: Dictionary, mantenuto: bool) -> void:
	if cd.is_empty():
		return
	var pt: Dictionary = cd.patto
	if mantenuto:
		pt.stato = "onorato"
		m.nota("I %s mantengono la parola: propongono un senatore dei %s" % [m.nome_f(pt.deb), m.nome_f(pt.cred)], "accordo")
		IA.ricorda(m, pt.cred, pt.deb, 3)
	else:
		pt.stato = "tradito"
		m.nota("Tradimento! I %s avevano promesso una carica ai %s" % [m.nome_f(pt.deb), m.nome_f(pt.cred)], "tradimento")
		IA.ricorda(m, pt.cred, pt.deb, -8)
		IA.battuta(m, pt.deb, "tradisce")
