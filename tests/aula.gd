extends SceneTree
## Prova della Curia 3D: sala, senatori seduti, e qualche scena della regia con fotografie.
var aula
func _init() -> void:
	root.size = Vector2i(1600, 900)
	UI.prepara()
	aula = Aula3D.new()
	aula.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(aula)
	var nomi := ["Optimates", "Populares", "Equites", "Gens Mea", "Catilinari"]
	var carte := ["er07","er09","er10","er15","er17","er18","er19","er20","er21","er23","er24","er25","er26","er32","er34","er36","er38","er39","er45","er53","er63","mr08"]
	var v := {"f": [], "sen": [], "pres": "s3"}
	for i in 5:
		v.f.append({"nome": nomi[i], "capo": "s%d" % (i * 4)})
	for j in 22:
		v.sen.append({"k": "s%d" % j, "n": "Senatore %d" % j, "carta": carte[j], "f": mini(4, j / 4), "dove": "roma"})
	aula.aggiorna(v)
	await _attesa(20)
	await _foto("insieme")
	aula.c_centro = Vector3(-6, 1.0, -5); aula.c_yaw = PI / 2 + .3; aula.c_pitch = .15; aula.c_dist = 6.0; aula._applica_cam()
	await _attesa(5)
	await _foto("blocco")
	aula.c_centro = Vector3(0, 1.4, -11); aula.c_yaw = 0.0; aula.c_pitch = .1; aula.c_dist = 6.0; aula._applica_cam()
	await _attesa(5)
	await _foto("podio")
	var s19 = aula.senatori["s19"]
	aula.c_centro = s19.global_position + Vector3(0, 0.9, 0); aula.c_yaw = s19.rotation.y; aula.c_pitch = .1; aula.c_dist = 2.6; aula._applica_cam()
	await _attesa(3)
	await _foto("primo_piano")
	s19.alzati("arringa")
	await _secondi(2.5)
	aula.c_centro = s19.global_position + Vector3(0, 1.2, 0); aula._applica_cam()
	await _foto("primo_piano2")
	if OS.get_cmdline_user_args().has("statico"):
		quit()
		return
	var sc := [

		[{"k": "proposta", "pres": "s3", "prop": 1, "t": "Consoli: Senatore 5 e Senatore 9", "tipo": "consoli", "cand": ["s5", "s9"]}, 7.0, "proposta"],
		[{"k": "voto", "f": 0, "v": "si", "n": 12}, 1.8, "voto_si"],
		[{"k": "voto", "f": 2, "v": "no", "n": 7}, 1.5, "voto_no"],
		[{"k": "esito", "ok": true, "si": 20, "no": 7, "tipo": "consoli"}, 3.5, "esito"],
		[{"k": "accordo", "da": 1, "a": 3, "ok": true, "segreto": true}, 9.0, "accordo"],
		[{"k": "assassinio", "ass": "s14", "vittima": "s1", "riuscito": true, "preso": false}, 6.0, "assassinio"],
		[{"k": "battaglia", "cmd": "s2", "guerra": "er03", "mare": false, "esito": "V", "forza": 12, "nemico": 10}, 2.5, "batt1"],
		[{}, 2.0, "batt2"], [{}, 2.0, "batt3"], [{}, 3.0, "batt4"],
		[{"k": "battaglia", "cmd": "s2", "guerra": "er03", "mare": true, "esito": "S", "forza": 8, "nemico": 10}, 4.5, "nave1"],
		[{}, 3.0, "nave2"],
	]
	aula._regia_auto = true
	aula.coda.clear()
	if OS.get_cmdline_user_args().has("batt"):
		sc = sc.slice(6)
	for x in sc:
		if not x[0].is_empty():
			aula.evento(x[0])
		await _secondi(x[1])
		await _foto(x[2])
		await _secondi(0.6)
	quit()
func _attesa(n: int) -> void:
	for i in n:
		await process_frame
func _secondi(s: float) -> void:
	await create_timer(s).timeout
func _foto(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/aula_%s.png" % n)
	print("foto ", n)
	# serve --fixed-fps 60: senza disegnare i fotogrammi il tempo del gioco corre lo stesso
	RenderingServer.render_loop_enabled = false
