extends SceneTree
## Partite automatiche fra IA: N partite, controlla che finiscano e stampa gli esiti.
func _init() -> void:
	var n := 6
	var sc := "antica"
	var av := false
	var solo := false
	for a in OS.get_cmdline_user_args():
		if a.is_valid_int(): n = a.to_int()
		if a in ["antica", "mezzo", "tarda", "estesa", "estesa_mezzo", "alternativa"]: sc = a
		if a == "avanzate": av = true
		if a == "solo": solo = true
	var esiti := {}
	Motore.stampa = OS.get_cmdline_user_args().has("v")
	for i in n:
		var m := Motore.new()
		root.add_child(m)
		m.rng.seed = 7000 + i * 13
		var nf := 5 if solo else 3 + i % 4
		var gg := []
		var NEU := ["", "Imperiali", "Plutocrati", "Conservatori", "Populisti"]
		for f in nf:
			gg.append({"nome": NEU[f] if solo and f > 0 else Motore.FAZIONI[f], "ia": true, "liv": 2, "neutrale": NEU[f] if solo else ""})
		m.nuova({"scenario": sc, "avanzate": av, "modo": "solo" if solo else ""}, gg)
		m.prepara_scenario()
		m.gioca()
		var t0 := Time.get_ticks_msec()
		while not m.S.fine and Time.get_ticks_msec() - t0 < 90000:
			await process_frame
		var e: String = m.S.esito if m.S.fine else "NON FINITA (turno %d fase %s)" % [m.S.turno, m.S.fase]
		print("Partita %d (%d fazioni): turno %d — %s" % [i + 1, nf, m.S.turno, e])
		var k: String = e.substr(0, 30)
		esiti[k] = esiti.get(k, 0) + 1
		m.queue_free()
	print(esiti)
	quit()
