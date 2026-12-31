extends SceneTree
## Fotografie dell'interfaccia: menu, partita con una decisione aperta, regolamento.
func _init() -> void:
	var dim := Vector2i(1920, 1080)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dim="):
			var p := a.substr(4).split("x")
			dim = Vector2i(p[0].to_int(), p[1].to_int())
	root.size = dim
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _attesa(30)
	await _foto("avvio")
	RenderingServer.render_loop_enabled = false
	main._menu()
	await _attesa(10)
	await _foto("menu")
	main.scelte.scenario = "tarda"
	main.scelte.avanzate = true
	main._prepara("ia")
	await _attesa(10)
	await _foto("prepara")
	main.scelte.ritmo = 0.02
	main.modo = "ia"
	main.scelte.fazioni = 5
	main._avvia_partita()
	var fatte := {}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000 and fatte.size() < 10:
		await process_frame
		var p: Variant = main.mia.get("pend")
		if p is Dictionary:
			var q: String = str(p.get("q", ""))
			if not fatte.has(q) and q in ["capo", "carte", "persuadi", "tesoro", "consoli", "voto", "affari", "invia_leg", "cavalieri"]:
				fatte[q] = true
				await _attesa(8)
				await _foto("dec_" + q)
			if q in ["affari", "voto", "consoli", "persuadi"] and not fatte.has("quadri"):
				fatte["quadri"] = true
				for qq in ["guerre", "province", "foro"]:
					main.tav.quadro = qq
					main.tav.modo_sen = "carte"
					main.tav.ridisegna()
					await _attesa(6)
					print("quadro ", main.tav.quadro_attivo(), " ", main.tav.get_child_count())
					await _foto("quadro_" + qq)
				main.tav.quadro = "senato"
				main.tav.modo_sen = "tutte"
				main.tav.ridisegna()
				await _attesa(6)
				await _foto("quadro_tutte")
				main.tav.modo_sen = "carte"

			main._consiglia(false)
			var r: Variant = IA.rispondi(main.m, int(main.mia.i), p)
			main.m.rispondi(int(main.mia.i), int(p.nd), r)
	main._apri("regole")
	await _attesa(8)
	await _foto("regole")
	main._pag = 14
	main._regole()
	await _attesa(8)
	await _foto("regole2")
	main._pag = 15
	main._regole()
	await _attesa(8)
	await _foto("regole3")
	main._pag = 16
	main._regole()
	await _attesa(8)
	await _foto("regole4")
	main._pag = 17
	main._regole()
	await _attesa(8)
	await _foto("regole5")
	quit()
func _attesa(n: int) -> void:
	for i in n:
		await process_frame
func _foto(n: String) -> void:
	# senza GPU si disegna solo per le fotografie (niente particelle GPU nel gioco)
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.save_png("/tmp/foto_%s.png" % n)
	print("foto ", n)
	RenderingServer.render_loop_enabled = false
