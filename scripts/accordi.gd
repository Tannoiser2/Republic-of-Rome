class_name Accordi
extends RefCounted
## Trattative prima dei voti: talenti in cambio di voti.
## Accordo pubblico: vincola, il gioco lo fa rispettare (1.04.3). Privato: chi tradisce non paga nulla (1.04.4).

static func trattativa(m, p: Dictionary, prop: int) -> void:
	var S: Dictionary = m.S
	if p.tipo in ["processo"]:
		return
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
	if mia < 4 or cassa < 3:
		return
	var budget: int = mini(cassa, int(mia * 1.2))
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
		if prev.si > prev.no or budget <= 0:
			break
		var f: int = c[0]
		var prezzo: int = clampi(int(ceil(-c[1] * 1.1)) + 1, 2, budget)
		var pub: bool = S.f[prop].carattere.onesta > .5
		var ok := false
		if S.f[f].ia:
			ok = prezzo >= -c[1] * IA.diffidenza(m, f, prop)
		else:
			ok = await m.si_no(f, "offerta", "Offerta dei %s" % m.nome_f(prop), "I %s ti offrono %d talenti (pagati alle prossime rendite) se voti a favore di: %s. Accordo %s." % [m.nome_f(prop), prezzo, p.t, "pubblico: il gioco lo fa rispettare" if pub else "privato: potrebbero non pagare"], {"proposta": p, "da": prop, "talenti": prezzo})
		m.nota("I %s offrono %d talenti ai %s per il loro sì%s: %s" % [m.nome_f(prop), prezzo, m.nome_f(f), "" if pub else " (in privato)", "accettano" if ok else "rifiutano"], "accordo")
		if ok:
			S.accordi.append({"da": prop, "a": f, "t": prezzo, "firma": p.get("firma", p.t), "pub": pub, "stato": "atteso", "turno": S.turno})
			budget -= prezzo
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
		var t: int = await m.numero(prop, "tratta_t", "Quanti talenti offri ai %s?" % m.nome_f(f), "Nella cassa della fazione hai %d talenti." % S.f[prop].tesoro, 1, maxi(1, S.f[prop].tesoro + 20))
		var pub: bool = await m.scegli(prop, "tratta_pub", "Accordo pubblico o privato?", "Pubblico: tutti lo sanno e il gioco obbliga entrambi a rispettarlo. Privato: nessuna garanzia per nessuno.", [{"t": "Pubblico", "v": true}, {"t": "Privato", "v": false}])
		var ok: bool
		if S.f[f].ia:
			var u: float = IA.utilita(m, f, p)
			var fiducia: float = 1.0 if pub else IA.diffidenza(m, f, prop)
			ok = u >= 0 or t >= -u * fiducia
			if ok and u >= 2:
				m.nota("I %s: «Avremmo votato sì comunque, ma i talenti fanno sempre comodo.»" % m.nome_f(f), "voce")
		else:
			ok = await m.si_no(f, "offerta", "Offerta dei %s" % m.nome_f(prop), "I %s ti offrono %d talenti se voti a favore di: %s (%s)." % [m.nome_f(prop), t, p.t, "pubblico" if pub else "privato"], {"proposta": p, "da": prop, "talenti": t})
		m.nota("I %s offrono %d talenti ai %s: %s" % [m.nome_f(prop), t, m.nome_f(f), "accettano" if ok else "rifiutano"], "accordo")
		if ok:
			S.accordi.append({"da": prop, "a": f, "t": t, "firma": p.get("firma", p.t), "pub": pub, "stato": "atteso", "turno": S.turno})

static func _richieste_ia(m, p: Dictionary, prop: int) -> void:
	var S: Dictionary = m.S
	for f in S.f.size():
		if f == prop or not S.f[f].ia or m.voti_f(f) == 0:
			continue
		var u: float = IA.utilita(m, f, p)
		if u >= 0 or u < -12 or S.accordi.any(func(a): return a.a == f and a.firma == p.get("firma", p.t)):
			continue
		var prezzo: int = int(ceil(-u * 1.3)) + 2
		if S.f[prop].tesoro < prezzo:
			continue
		var ok: bool = await m.si_no(prop, "richiesta", "I %s chiedono qualcosa" % m.nome_f(f), "«Per %d talenti i nostri %d voti sono tuoi.» Accordo pubblico, pagato alle prossime rendite." % [prezzo, m.voti_f(f)], {"proposta": p, "da": f, "talenti": prezzo})
		if ok:
			S.accordi.append({"da": prop, "a": f, "t": prezzo, "firma": p.get("firma", p.t), "pub": true, "stato": "atteso", "turno": S.turno})
			m.nota("Accordo: i %s votano sì per %d talenti dei %s" % [m.nome_f(f), prezzo, m.nome_f(prop)], "accordo")

## chi aveva promesso il voto ha mantenuto?
static func dopo_voto(m, p: Dictionary, f: int, v: String) -> void:
	var S: Dictionary = m.S
	for a in S.accordi:
		if a.a == f and a.stato == "atteso" and a.firma == p.get("firma", p.t):
			if v == "si":
				a.stato = "dovuto"
			else:
				a.stato = "tradito"
				m.nota("Tradimento! I %s avevano promesso il sì ai %s" % [m.nome_f(f), m.nome_f(a.da)], "tradimento")
				IA.ricorda(m, a.da, f, -8)
				IA.battuta(m, f, "tradisce")

static func paga(m) -> void:
	var S: Dictionary = m.S
	for a in S.accordi:
		if a.stato != "dovuto":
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
