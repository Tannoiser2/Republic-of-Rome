extends SceneTree
## Partita vera con la Curia 3D: fotografie durante la fase del Senato.
func _init() -> void:
	root.size = Vector2i(1920, 1080)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 20:
		await process_frame
	# serve --fixed-fps 60: senza disegnare i fotogrammi il tempo del gioco corre lo stesso
	RenderingServer.render_loop_enabled = false
	main.scelte.ritmo = 0.3
	main.scelte.scene3d = true
	main.modo = "ia"
	main.scelte.fazioni = 5
	main._avvia_partita()
	var foto := 0
	var prossima := 0.0
	var t := 0.0
	var eventi := {}
	main.m.scena.connect(func(e): eventi[e.k] = eventi.get(e.k, 0) + 1)
	while t < 1200.0 and foto < 16:
		await process_frame
		t += 1.0 / 60.0
		var p: Variant = main.mia.get("pend")
		if p is Dictionary and not main.m.S.f[int(main.mia.i)].get("pensa", false):
			var r: Variant = IA.rispondi(main.m, int(main.mia.i), p)
			main.m.rispondi(int(main.mia.i), int(p.nd), r)
		if (str(main.v.get("fase", "")) == "senato" or main.tav.aula != null and main.tav.aula._in_campo) and t >= prossima and main.tav.aula != null and main.tav.aula.visible:
			prossima = t + 3.0
			RenderingServer.render_loop_enabled = true
			for i in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/ap_%02d.png" % foto)
			print("foto ", foto, " t=", int(t), " coda=", main.tav.aula.coda.size(), " ", main.tav.aula._sott_testo.text)
			foto += 1
			RenderingServer.render_loop_enabled = false
	print(eventi)
	quit()
