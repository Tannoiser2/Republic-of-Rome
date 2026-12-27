extends SceneTree
## Fotografia del solitario: la decisione delle spoglie
func _init() -> void:
	root.size = Vector2i(1920, 1080)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 20: await process_frame
	RenderingServer.render_loop_enabled = false
	main.scelte.ritmo = 0.0
	main.scelte.umani = 1
	main.modo = "solo"
	main._avvia_partita()
	var t0 := Time.get_ticks_msec()
	var fatto := {}
	while Time.get_ticks_msec() - t0 < 280000 and not (fatto.has("spoglia") and fatto.has("coalizione")):
		await process_frame
		var p: Variant = main.mia.get("pend")
		if p is Dictionary:
			var q: String = str(p.get("q", ""))
			if not fatto.has("_" + q + str(main.m.S.turno)):
				fatto["_" + q + str(main.m.S.turno)] = true
				print("q ", q, " ", main.m.S.fase, " t", main.m.S.turno)
			if q in ["spoglia", "coalizione"] and not fatto.has(q):
				fatto[q] = true
				for i in 8: await process_frame
				RenderingServer.render_loop_enabled = true
				for i in 5: await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("/tmp/foto_solo_%s.png" % q)
				print("foto ", q)
				RenderingServer.render_loop_enabled = false
			var r: Variant = IA.rispondi(main.m, int(main.mia.i), p)
			main.m.rispondi(int(main.mia.i), int(p.nd), r)
	quit()
