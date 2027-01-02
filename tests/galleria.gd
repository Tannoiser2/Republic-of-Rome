extends SceneTree
## Tutti i senatori fatti dalle immagini, in fila, per controllarli.
func _init() -> void:
	root.size = Vector2i(1920, 1080)
	UI.prepara()
	var vp := Node3D.new()
	root.add_child(vp)
	var ids := []
	for f in DirAccess.get_files_at("res://assets/3d/senatori"):
		if f.ends_with(".glb"):
			ids.append(f.get_basename())
	ids.sort()
	for i in ids.size():
		var s := Senatore3D.new()
		vp.add_child(s)
		s.prepara(ids[i], ids[i], i % 6, ids[i], UI.colore(i % 6))
		s.position = Vector3((i % 11) * 1.9 - 9.5, 0, -(i / 11) * 3.0)
		s.anima("idle", 0.0)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 2.0, 9.5), Vector3(0, 1.0, -1.5))
	cam.fov = 60
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-35, 20, 0)
	l.light_energy = 0.9
	vp.add_child(l)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(.35, .32, .3)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.7, .65, .6)
	env.ambient_light_energy = .6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	for i in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/galleria.png")
	# primo piano dei volti della prima fila
	cam.look_at_from_position(Vector3(-6.6, 1.62, 2.4), Vector3(-6.6, 1.5, 0))
	cam.fov = 50
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/galleria_volti.png")
	print(ids)
	quit()
