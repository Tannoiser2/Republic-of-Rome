class_name Aula3D
extends SubViewportContainer
## La Curia in 3D: i senatori siedono sui gradini per fazione, il presidente sulla sella curule,
## e la regia mette in scena quello che succede nel gioco (proposte, voti per alzata di mano,
## processi, veti, accordi segreti, assassinii, morti). La telecamera si muove da sola finché
## non la tocchi: un dito sposta, due dita ingrandiscono, ruotano e inclinano.

const LUNGO := 26.0
const LARGO := 18.0
const ALTO := 11.0
const GRADINI := 3
const G_PROF := 1.3
const G_ALTO := 0.32
const G_X0 := 4.6
const SEDILE := 0.43
const BLOCCHI_Z := [-5.2, 0.8, 6.8]
const POSTI_FILA := 5
const CURULE := Vector3(0, 0.9, -11.2)
const CENTRO := Vector3(0, 0, -4.2)

var vp: SubViewport
var mondo: Node3D
var cam: Camera3D
var sopra: Control
var v := {}
var senatori := {}          # k -> Senatore3D
var posto_di := {}          # k -> [f, indice] ("pres" per la sella curule)
var morti := {}             # k -> true (corpi a terra fino alla prossima fase)
var coda := []
var occupato_fino := 0.0
var _regia_auto := true
var _libera_fino := 0.0
var _costruita := false
var _in_scena := {}         # k -> true: in piedi per la scena, da rimettere a posto
var campo: Campo3D = null
var _in_campo := false
var _env: Environment
var _cielo: Sky
const CAMPO := Vector3(0, 0, 420)
signal scena_finita(k: String)

# telecamera
var c_centro := Vector3(0, 1.2, 0)
var c_yaw := 0.0
var c_pitch := 0.42
var c_dist := 21.0
var _tw_cam: Tween

# interfaccia sopra la scena
var _sottotitolo: PanelContainer
var _sott_testo: Label
var _sott_fino := 0.0
var _conteggio: VBoxContainer
var _voti := {}
var _nomi := {}             # k -> Label col nome sopra la testa
var _evidenza := {}         # k -> true: protagonisti della scena, nome grande e sempre visibile
var nomi_on := true
var _bott_nomi: Button
var _bott_regia: Button

# tocco
var _dita := {}
var _rif2 := {}

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	add_to_group("persiste")
	vp = SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_2X
	vp.own_world_3d = true
	vp.handle_input_locally = false
	add_child(vp)
	mondo = Node3D.new()
	vp.add_child(mondo)
	cam = Camera3D.new()
	cam.fov = 48
	cam.near = 0.1
	cam.far = 120
	mondo.add_child(cam)
	_costruisci()
	_interfaccia()
	_applica_cam()
	if not v.is_empty():
		aggiorna(v)

func occupata() -> bool:
	return is_visible_in_tree() and (Time.get_ticks_msec() / 1000.0 < occupato_fino or not coda.is_empty())

# ================================================================ la sala
func _mat_marmo(base: Color, vena: Color, scala := 0.35, forza := 0.6, lucido := 0.35) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/3d/marmo.gdshader")
	m.set_shader_parameter("base", base)
	m.set_shader_parameter("vena", vena)
	m.set_shader_parameter("scala", scala)
	m.set_shader_parameter("forza", forza)
	m.set_shader_parameter("lucido", lucido)
	return m

func _mat(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _scatola(d: Vector3, p: Vector3, m: Material, ombra := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = d
	mi.mesh = b
	mi.position = p
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mondo.add_child(mi)
	return mi

func _cilindro(r: float, h: float, p: Vector3, m: Material, lati := 20) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = lati
	mi.mesh = c
	mi.position = p
	mi.material_override = m
	mondo.add_child(mi)
	return mi

func _costruisci() -> void:
	var bianco := _mat_marmo(Color(.80, .77, .70), Color(.55, .50, .44), .35, .5, .4)
	var grigio := _mat_marmo(Color(.52, .50, .47), Color(.30, .28, .26), .5, .6, .45)
	var rivest := _mat_marmo(Color(.36, .24, .20), Color(.50, .40, .32), .22, .35, .45)
	var intonaco := _mat_marmo(Color(.55, .46, .35), Color(.50, .41, .31), .15, .2, .05)
	var legno := _mat(Color(.26, .16, .09), .75)
	var oro := _mat(Color(.78, .60, .26), .35, .9)
	var bronzo := _mat(Color(.36, .26, .15), .45, .85)
	# pavimento in opus sectile
	var pav := ShaderMaterial.new()
	pav.shader = load("res://assets/3d/pavimento.gdshader")
	_scatola(Vector3(LARGO, .2, LUNGO), Vector3(0, -.1, 0), pav, false)
	# pareti: rivestimento di marmo in basso, intonaco sopra
	for s in [-1, 1]:
		_scatola(Vector3(.4, 3.2, LUNGO), Vector3(s * (LARGO / 2 + .2), 1.6, 0), rivest, false)
		_scatola(Vector3(.4, ALTO - 3.2, LUNGO), Vector3(s * (LARGO / 2 + .2), 3.2 + (ALTO - 3.2) / 2, 0), intonaco, false)
		_scatola(Vector3(.25, .25, LUNGO), Vector3(s * (LARGO / 2 - .05), 3.25, 0), bianco, false)
		# lesene
		for i in 7:
			var z := -12.0 + i * 4.0
			_scatola(Vector3(.35, ALTO - 3.4, .7), Vector3(s * (LARGO / 2 - .12), 3.4 + (ALTO - 3.4) / 2, z), bianco, false)
	for s in [-1, 1]:
		var z: float = s * (LUNGO / 2 + .2)
		_scatola(Vector3(LARGO + .8, 3.2, .4), Vector3(0, 1.6, z), rivest, false)
		_scatola(Vector3(LARGO + .8, ALTO - 3.2, .4), Vector3(0, 3.2 + (ALTO - 3.2) / 2, z), intonaco, false)
		# finestre alte
		for i in 3:
			var fin := _scatola(Vector3(2.0, 3.2, .1), Vector3(-5.0 + i * 5.0, 7.6, z - s * .16), _mat(Color(.9, .82, .64), 1.0), false)
			var fm: StandardMaterial3D = fin.material_override
			fm.emission_enabled = true
			fm.emission = Color(1.0, .86, .62)
			fm.emission_energy_multiplier = .45
			_scatola(Vector3(2.4, .25, .3), Vector3(-5.0 + i * 5.0, 5.9, z - s * .2), bianco, false)
	# porta di bronzo
	_scatola(Vector3(3.2, 5.2, .25), Vector3(0, 2.6, LUNGO / 2 - .05), bronzo)
	_scatola(Vector3(4.0, .5, .5), Vector3(0, 5.4, LUNGO / 2 - .1), bianco)
	# soffitto a cassettoni
	_scatola(Vector3(LARGO + .8, .3, LUNGO + .8), Vector3(0, ALTO + .15, 0), legno, false)
	for i in 11:
		_scatola(Vector3(LARGO, .45, .3), Vector3(0, ALTO - .2, -12.5 + i * 2.5), legno, false)
	for i in 7:
		_scatola(Vector3(.3, .45, LUNGO), Vector3(-7.5 + i * 2.5, ALTO - .2, 0), legno, false)
	# gradini dei senatori, con le panche di legno
	for s in [-1, 1]:
		for g in GRADINI:
			var x0 := G_X0 + g * G_PROF
			var h := (g + 1) * G_ALTO
			_scatola(Vector3(LARGO / 2 - x0, h, 20.0), Vector3(s * (x0 + (LARGO / 2 - x0) / 2), h / 2, .8), bianco if g % 2 == 0 else grigio)
			_scatola(Vector3(.06, .05, 20.0), Vector3(s * (x0 + .03), h + .025, .8), oro, false)
	# il podio dei magistrati
	_scatola(Vector3(10.0, .9, 3.0), Vector3(0, .45, -11.5), grigio)
	for i in 3:
		_scatola(Vector3(4.0, .3 * (i + 1), .35), Vector3(0, .15 * (i + 1), -9.65 - .35 * (2 - i)), bianco)
	# sella curule (avorio e oro)
	var avorio := _mat(Color(.86, .80, .66), .45)
	_scatola(Vector3(.7, .08, .5), CURULE + Vector3(0, SEDILE, -.15), avorio)
	for s in [-1, 1]:
		var gamba := _scatola(Vector3(.05, .6, .05), CURULE + Vector3(s * .3, SEDILE / 2, -.15), oro)
		gamba.rotation.x = .5
		var gamba2 := _scatola(Vector3(.05, .6, .05), CURULE + Vector3(s * .3, SEDILE / 2, -.15), oro)
		gamba2.rotation.x = -.5
	# altare e statua della Vittoria (dorata)
	_scatola(Vector3(1.4, 1.0, .9), Vector3(0, 1.4, -12.3), bianco)
	_scatola(Vector3(1.0, 1.6, 1.0), Vector3(3.6, 1.7, -12.4), bianco)
	_scatola(Vector3(1.0, 1.6, 1.0), Vector3(-3.6, 1.7, -12.4), bianco)
	for s in [-1, 1]:
		_cilindro(.38, ALTO - .9, Vector3(s * 5.4, .9 + (ALTO - .9) / 2, -12.2), bianco)
		_cilindro(.5, .35, Vector3(s * 5.4, ALTO - .3, -12.2), bianco)
	_statua(Vector3(0, 1.9, -12.3))
	# bracieri
	for s in [-1, 1]:
		var pos := Vector3(s * 2.6, .9, -10.4)
		_cilindro(.05, 1.0, pos + Vector3(0, .5, 0), bronzo, 8)
		_cilindro(.32, .16, pos + Vector3(0, 1.05, 0), bronzo)
		var fuoco := _cilindro(.24, .12, pos + Vector3(0, 1.17, 0), _mat(Color(1, .5, .15), 1.0))
		var fm: StandardMaterial3D = fuoco.material_override
		fm.emission_enabled = true
		fm.emission = Color(1.0, .45, .12)
		fm.emission_energy_multiplier = 2.2
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, .62, .3)
		l.light_energy = 1.6
		l.omni_range = 7.0
		l.position = pos + Vector3(0, 1.5, 0)
		l.set_meta("fuoco", true)
		mondo.add_child(l)
	# luci: il sole dalle finestre e un riempimento caldo e morbido
	var sole := DirectionalLight3D.new()
	sole.light_color = Color(1.0, .88, .72)
	sole.light_energy = .85
	sole.rotation_degrees = Vector3(-48, 160, 0)
	sole.shadow_enabled = true
	sole.directional_shadow_max_distance = 45.0
	mondo.add_child(sole)
	for p in [Vector3(-5, 7, 6), Vector3(5, 7, 6), Vector3(0, 7, -4)]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, .85, .68)
		l.light_energy = .55
		l.omni_range = 16.0
		l.position = p
		mondo.add_child(l)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(.07, .05, .04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.62, .54, .45)
	env.ambient_light_energy = .45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.0
	env.glow_enabled = true
	env.glow_intensity = .35
	env.glow_bloom = .02
	_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	mondo.add_child(we)
	_costruita = true

func _statua(p: Vector3) -> void:
	var st := Senatore3D.new()
	mondo.add_child(st)
	st.prepara("statua", "", -1, "Vittoria", UI.ORO)
	st.position = p
	st.scale = Vector3.ONE * 1.25
	var oro := _mat(Color(.80, .62, .28), .3, 1.0)
	for mi in st.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = oro
	st.anima("arringa", 0.0)
	st.ap.seek(2.2, true)
	st.set_process(false)

## stendardo di fazione sulla parete dietro il suo blocco
var _stendardi := {}
func _stendardo(f: int) -> void:
	if _stendardi.has(f) or f < 0:
		return
	var b := _blocco(f)
	var s: int = b[0]
	var z: float = b[1]
	var n := Node3D.new()
	mondo.add_child(n)
	n.position = Vector3(s * (LARGO / 2 - .32), 0, z)
	n.rotation.y = -s * PI / 2
	var tela := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.2, 3.4)
	tela.mesh = q
	tela.position = Vector3(0, 6.0, 0)
	tela.material_override = _mat(UI.colore(f).darkened(.15), 1.0)
	n.add_child(tela)
	var asta := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.6, .08, .08)
	asta.mesh = bm
	asta.position = Vector3(0, 7.75, .02)
	asta.material_override = _mat(Color(.78, .60, .26), .35, .9)
	n.add_child(asta)
	var frangia := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(2.2, .12, .03)
	frangia.mesh = fm
	frangia.position = Vector3(0, 4.27, .01)
	frangia.material_override = asta.material_override
	n.add_child(frangia)
	var t := Label3D.new()
	t.font = UI.font_titoli
	t.font_size = 64
	t.pixel_size = .0042
	t.outline_size = 0
	t.modulate = Color(.98, .88, .55)
	t.text = _nome_f(f).to_upper()
	t.autowrap_mode = TextServer.AUTOWRAP_WORD
	t.width = 470
	t.position = Vector3(0, 6.6, .02)
	t.shaded = true
	n.add_child(t)
	_stendardi[f] = n
	# cuscini del colore della fazione sul bordo dei gradini del suo blocco
	var cusc := _mat(UI.colore(f).darkened(.25), .95)
	for g in GRADINI:
		var x0 := G_X0 + g * G_PROF
		var cu := _scatola(Vector3(.5, .07, 5.3), Vector3(s * (x0 + .3), (g + 1) * G_ALTO + .035, z), cusc)
		cu.set_meta("f", f)

func _nome_f(f: int) -> String:
	var ff: Array = v.get("f", [])
	return str(ff[f].nome) if f >= 0 and f < ff.size() else ""

# ================================================================ posti
## blocco di una fazione: [lato, z centro]
func _blocco(f: int) -> Array:
	var i := f % 6
	return [-1 if i % 2 == 0 else 1, BLOCCHI_Z[i / 2]]

func _pos_posto(f: int, i: int) -> Array:
	var b := _blocco(f)
	var s: int = b[0]
	var g := (i / POSTI_FILA) % GRADINI
	var col := i % POSTI_FILA
	var ordine := [2, 1, 3, 0, 4]
	var z: float = b[1] + (ordine[col] - 2) * 1.0
	var x := G_X0 + g * G_PROF + .3
	return [Vector3(s * x, (g + 1) * G_ALTO, z), -s * PI / 2]

func _posto(k: String) -> Array:
	var p: Variant = posto_di.get(k)
	if p is String and p == "pres":
		return [CURULE, 0.0]
	if p is Array:
		return _pos_posto(p[0], p[1])
	return [Vector3.ZERO, 0.0]

func _libero(f: int) -> int:
	var presi := {}
	for k in posto_di:
		var p: Variant = posto_di[k]
		if p is Array and p[0] == f:
			presi[p[1]] = true
	for i in POSTI_FILA * GRADINI:
		if not presi.has(i):
			return i
	return 0

# ================================================================ dal gioco
func aggiorna(vv: Dictionary) -> void:
	v = vv
	if not _costruita:
		return
	var in_roma := {}
	for s in v.get("sen", []):
		if s.dove == "roma" and int(s.f) >= 0:
			in_roma[s.k] = s
	var pres := str(v.get("pres", ""))
	# chi non c'è più esce di scena (i morti restano a terra fino alla prossima fase)
	for k in senatori.keys():
		if not in_roma.has(k) and not morti.has(k):
			_togli_nome(k)
			senatori[k].queue_free()
			senatori.erase(k)
			posto_di.erase(k)
	var capi := {}
	for i in v.get("f", []).size():
		capi[str(v.f[i].capo)] = true
		_stendardo(i)
	var nuovi := in_roma.keys()
	nuovi.sort_custom(func(a, b): return capi.has(a) and not capi.has(b))
	for k in nuovi:
		var s: Dictionary = in_roma[k]
		var f := int(s.f)
		var voluto: Variant = "pres" if k == pres else null
		if not senatori.has(k):
			var st := Senatore3D.new()
			mondo.add_child(st)
			st.prepara(k, str(s.carta), f, str(s.n), UI.colore(f))
			senatori[k] = st
			_nome_per(st)
			posto_di[k] = voluto if voluto != null else [f, _libero(f)]
			var p := _posto(k)
			st.position = p[0]
			st.rotation.y = p[1]
			st.siedi(true)
			continue
		var st: Senatore3D = senatori[k]
		var cambia := false
		if voluto != null and not (posto_di[k] is String):
			cambia = true
		elif voluto == null and posto_di[k] is String:
			cambia = true
		elif posto_di[k] is Array and posto_di[k][0] != f:
			cambia = true
		if st.f != f:
			st.f = f
			st.colora(UI.colore(f))
			_stile_nome(k, _evidenza.has(k))
		if cambia:
			posto_di.erase(k)
			posto_di[k] = voluto if voluto != null else [f, _libero(f)]
			if not _in_scena.has(k) and coda.is_empty():
				_torna(st)

func _torna(st: Senatore3D) -> void:
	var p := _posto(st.k)
	if st.seduto:
		st.alzati()
		await get_tree().create_timer(1.6).timeout
	var t := _vai(st, p[0], null, "idle")
	await get_tree().create_timer(t).timeout
	if not is_instance_valid(st):
		return
	var tw := create_tween()
	tw.tween_property(st, "rotation:y", Senatore3D._vicino(st.rotation.y, p[1]), .35)
	await tw.finished
	st.siedi()

func evento(e: Dictionary) -> void:
	if not is_visible_in_tree() or not _costruita:
		if str(e.get("k", "")) == "fase":
			_pulisci_morti()
		return
	coda.append(e)
	# se la coda si allunga troppo si saltano i voti più vecchi
	while coda.size() > 14:
		var tolto := false
		for i in coda.size():
			if coda[i].k in ["voto", "accordo"]:
				coda.remove_at(i)
				tolto = true
				break
		if not tolto:
			coda.pop_front()

func _pulisci_morti() -> void:
	for k in morti.keys():
		_togli_nome(k)
		if senatori.has(k):
			senatori[k].queue_free()
			senatori.erase(k)
			posto_di.erase(k)
	morti.clear()
	if not v.is_empty():
		aggiorna(v)

# ================================================================ la regia
func _process(dt: float) -> void:
	var ora := Time.get_ticks_msec() / 1000.0
	if not coda.is_empty() and ora >= occupato_fino:
		var e: Dictionary = coda.pop_front()
		var d: float = _recita(e)
		occupato_fino = ora + d
	for l in mondo.get_children():
		if l is OmniLight3D and l.has_meta("fuoco"):
			l.light_energy = 1.5 + sin(ora * 11.0 + l.position.x) * .12 + sin(ora * 23.0) * .08
	if _sott_fino > 0 and ora > _sott_fino:
		_sott_fino = 0
		var tw := create_tween()
		tw.tween_property(_sottotitolo, "modulate:a", 0.0, .5)
	for k in _nomi:
		var lab: Label = _nomi[k]
		var st := _sen(k)
		if st == null:
			lab.visible = false
			continue
		var p := st.global_position + Vector3(0, 1.86 if not st.seduto else 1.08, 0)
		if st.stato in ["muore", "morto"]:
			p = st.global_position + Vector3(0, .6, 0)
		var ev := _evidenza.has(k)
		var dist := cam.global_position.distance_to(p)
		var a := 1.0 if ev else clampf((19.0 - dist) / 7.0, 0.0, 1.0)
		if not nomi_on and not ev:
			a = 0.0
		if a < .02 or cam.is_position_behind(p):
			lab.visible = false
			continue
		lab.visible = true
		lab.modulate.a = a
		var sp := cam.unproject_position(p) * (size / Vector2(vp.size))
		lab.position = sp - Vector2(lab.size.x / 2, lab.size.y)

func _sen(k: String) -> Senatore3D:
	var s: Variant = senatori.get(k)
	return s if s != null and is_instance_valid(s) else null

func _capo(f: int) -> Senatore3D:
	var ff: Array = v.get("f", [])
	if f < 0 or f >= ff.size():
		return null
	var c := _sen(str(ff[f].capo))
	if c:
		return c
	for k in senatori:
		if senatori[k].f == f and not morti.has(k):
			return senatori[k]
	return null

func _della(f: int) -> Array:
	var r := []
	for k in senatori:
		if senatori[k].f == f and not morti.has(k):
			r.append(senatori[k])
	return r

func _tutti_guardano(p: Variant) -> void:
	for k in senatori:
		senatori[k].guarda = p

func _testa(st: Senatore3D) -> Vector3:
	return st.global_position + Vector3(0, 1.62 if not st.seduto else 1.2, 0)

func _recita(e: Dictionary) -> float:
	match str(e.get("k", "")):
		"fase": return _s_fase(e)
		"proposta": return _s_proposta(e)
		"voto": return _s_voto(e)
		"veto": return _s_veto(e)
		"dibattito": return _s_dibattito(e)
		"esito": return _s_esito(e)
		"assassinio": return _s_assassinio(e)
		"morte": return _s_morte(e)
		"accordo": return _s_accordo(e)
		"tradimento": return _s_tradimento(e)
		"discorso": return _s_discorso(e)
		"battaglia": return _s_battaglia(e)
	return 0.0

func _s_fase(e: Dictionary) -> float:
	_pulisci_morti()
	if str(e.fase) != "senato":
		return 0.0
	_rimetti_tutti()
	_sott("Si apre la seduta del Senato", 3.0)
	c_centro = Vector3(0, 2.2, 9.0)
	c_yaw = 0.0
	c_pitch = .12
	c_dist = 4.0
	_applica_cam()
	_vai_cam(Vector3(0, 1.2, -1.0), 0.0, .42, 19.0, 3.2)
	return 3.4

func _s_proposta(e: Dictionary) -> float:
	_rimetti_tutti()
	_voti.clear()
	_mostra_conteggio(true)
	var t := 0.0
	var testo := "Proposta: " + str(e.t)
	if str(e.get("tipo", "")) == "processo" and _sen(str(e.accusatore)) and _sen(str(e.accusato)):
		var acc := _sen(str(e.accusatore))
		var imp := _sen(str(e.accusato))
		imp.alzati()
		_in_scena[imp.k] = true
		_in_scena[acc.k] = true
		var dove := CENTRO + Vector3(0, 0, 1.2)
		if acc.seduto:
			acc.alzati()
			t += 1.5
		_dopo(t, func(): _vai(acc, dove, imp.global_position, "accusa"))
		t += _stima(acc, dove)
		_tutti_guardano(_testa(acc) + Vector3(0, .4, 0))
		_etichetta(acc)
		_etichetta(imp)
		_sott(testo, t + 4.5)
		_vai_cam(dove + Vector3(0, 1.5, 0), PI * .8, .14, 6.5, 1.6)
		_dopo(t + 2.2, func(): _vai_cam(_testa(imp), imp.rotation.y + .3, .1, 4.5, 1.4))
		return t + 4.6
	var oratore := _capo(int(e.get("prop", -1)))
	if oratore == null:
		oratore = _sen(str(e.get("pres", "")))
	# i candidati si alzano
	var cand: Variant = e.get("cand", "")
	var cc: Array = cand if cand is Array else ([cand] if str(cand) != "" else [])
	for k in cc:
		var c := _sen(str(k))
		if c and c != oratore:
			c.alzati()
			_in_scena[c.k] = true
			_etichetta(c)
	if oratore == null:
		_sott(testo, 4.0)
		return 3.0
	_in_scena[oratore.k] = true
	_etichetta(oratore)
	if oratore.seduto:
		oratore.alzati()
		t += 1.6
	# parla dal suo posto: scende nella corsia davanti al suo blocco e si rivolge all'aula
	var dove := CENTRO
	var verso := CURULE + Vector3(0, 1.0, 0)
	if absf(oratore.position.x) > G_X0 - 0.2:
		var sx := signf(oratore.position.x)
		dove = Vector3(sx * (G_X0 - 0.9), 0, clampf(oratore.position.z, -8.0, 9.0))
		verso = Vector3(-sx * 4.0, 1.0, dove.z - 3.0)
	_dopo(t, func(): _vai(oratore, dove, verso, "arringa"))
	t += _stima(oratore, dove)
	_tutti_guardano(dove + Vector3(0, 1.6, 0))
	_sott(testo, t + 4.0)
	var fronte := _yaw_verso(verso, dove)
	_vai_cam(oratore.position + Vector3(0, 1.4, 0), fronte + .5, .25, 7.0, 1.2)
	_dopo(maxf(0.0, t - .5), func(): _vai_cam(dove + Vector3(0, 1.55, 0), fronte + .3, .06, 4.2, 1.4))
	return t + 4.2

func _s_voto(e: Dictionary) -> float:
	var f := int(e.f)
	var vv := str(e.v)
	_voti[f] = [vv, int(e.get("n", 0))]
	_mostra_conteggio(true)
	var chi := _della(f)
	for st in chi:
		if _in_scena.has(st.k):
			continue
		if vv == "si":
			_dopo(randf() * .35, st.vota_si)
			_dopo(2.6 + randf() * .3, st.smetti_voto)
		elif vv == "no":
			_dopo(randf() * .3, st.scuoti_testa)
	var parola: String = {"si": "Sì", "no": "No", "ast": "Astensione"}.get(vv, vv)
	_sott("%s: %s (%d voti)" % [_nome_f(f), parola, int(e.get("n", 0))], 2.6)
	var b := _blocco(f)
	var s: int = b[0]
	_vai_cam(Vector3(s * 6.0, 1.3, b[1]), -s * PI / 2 + s * .45, .28, 8.5, 1.0)
	return 2.9

func _s_veto(e: Dictionary) -> float:
	var st := _sen(str(e.get("sen", "")))
	if st == null:
		st = _capo(int(e.f))
	_sott("VETO! I %s fermano la proposta" % _nome_f(int(e.f)), 3.4)
	if st == null:
		return 2.5
	_in_scena[st.k] = true
	st.gesto("accusa")
	_etichetta(st)
	_tutti_guardano(_testa(st) + Vector3(0, .4, 0))
	_vai_cam(_testa(st), st.rotation.y + .35, .08, 4.0, 1.0)
	return 3.6

func _s_dibattito(e: Dictionary) -> float:
	var av := _sen(str(e.avvocato))
	var ac := _sen(str(e.accusatore))
	if av == null or ac == null:
		_sott("Dibattimento", 2.5)
		return 2.0
	var pa := CENTRO + Vector3(1.3, 0, 2.2)
	var pb := CENTRO + Vector3(-1.3, 0, 2.2)
	var t := 0.0
	for st in [av, ac]:
		_in_scena[st.k] = true
		_etichetta(st)
		if st.seduto:
			st.alzati()
			t = 1.6
	_dopo(t, func(): _vai(av, pa, pb, "parla"))
	_dopo(t, func(): _vai(ac, pb, pa, "accusa"))
	t += maxf(_stima(av, pa), _stima(ac, pb))
	_dopo(t + 2.2, func(): av.anima("arringa"); ac.anima("parla"))
	_sott("Dibattimento: %s difende, %s accusa" % [av.nome, ac.nome], t + 4.5)
	_tutti_guardano(CENTRO + Vector3(0, 1.6, 2.2))
	_vai_cam(CENTRO + Vector3(0, 1.5, 2.2), PI / 2 + .3, .15, 6.0, 1.5)
	return t + 4.6

func _s_esito(e: Dictionary) -> float:
	var ok: bool = e.ok
	_sott("%s: %d sì, %d no" % ["APPROVATA" if ok else "RESPINTA", int(e.si), int(e.no)], 3.2)
	_tutti_guardano(CURULE + Vector3(0, 1.2, 0))
	var pres := _sen(str(v.get("pres", "")))
	if pres:
		pres.gesto("parla")
		_etichetta(pres)
		_dopo(2.4, pres.siedi)
	_vai_cam(Vector3(0, 1.4, -6.0), 0.0, .35, 14.0, 1.6)
	_dopo(2.6, func(): _mostra_conteggio(false); _rimetti_tutti())
	return 3.4

func _s_assassinio(e: Dictionary) -> float:
	var a := _sen(str(e.ass))
	var vit := _sen(str(e.vittima))
	if vit == null:
		_sott("Tentato assassinio!", 3.0)
		return 2.5
	_in_scena[vit.k] = true
	_etichetta(vit)
	var t := 0.0
	var davanti := vit.position + Vector3(sin(vit.rotation.y), 0, cos(vit.rotation.y)) * 0.9
	davanti.y = vit.position.y
	_sott("Un pugnale nella Curia! %s colpisce %s" % [a.nome if a else "Un sicario", vit.nome], 6.0)
	if a:
		_in_scena[a.k] = true
		_etichetta(a)
		if a.seduto:
			a.alzati()
			t += 1.6
		_dopo(t, func(): _vai(a, davanti, vit.position, "idle", 2.2))
		t += _stima(a, davanti) * 1.7 / 2.2
		_vai_cam(_testa(a), a.rotation.y + .6, .2, 5.5, 1.2)
		_dopo(t - .6, func(): vit.alzati())
		_dopo(t, func(): a.anima("pugnala", .15))
		_dopo(t - .3, func(): _vai_cam((davanti + vit.position) / 2 + Vector3(0, 1.3, 0), vit.rotation.y + PI / 2, .12, 3.6, .7))
	else:
		vit.alzati()
		t += 1.5
	_tutti_guardano(vit.global_position + Vector3(0, 1.4, 0))
	if e.riuscito:
		morti[vit.k] = true
		_dopo(t + .5, vit.muori)
	if e.preso and a:
		_dopo(t + 2.6, func(): _sott("L'assassino %s è preso!" % a.nome, 2.5))
	return t + 4.2

func _s_morte(e: Dictionary) -> float:
	var st := _sen(str(e.sen))
	if st == null or morti.has(st.k):
		morti[str(e.sen)] = true
		return 0.0
	morti[st.k] = true
	_etichetta(st)
	_sott("Muore %s (%s)" % [st.nome, str(e.get("motivo", ""))], 3.2)
	if st.seduto:
		st.alzati()
		_dopo(1.5, st.muori)
	else:
		st.muori()
	_tutti_guardano(st.global_position + Vector3(0, 1.0, 0))
	_vai_cam(_testa(st), st.rotation.y + .5, .25, 4.5, 1.0)
	return 3.6

func _s_accordo(e: Dictionary) -> float:
	if not e.get("ok", false):
		return 0.0
	var a := _capo(int(e.da))
	var b := _capo(int(e.a))
	if a == null or b == null or a == b:
		return 0.0
	if not e.get("segreto", false):
		_sott("Accordo pubblico: i %s e i %s" % [_nome_f(int(e.da)), _nome_f(int(e.a))], 2.6)
		for st in [a, b]:
			st.gesto("parla")
			_in_scena[st.k] = true
		_vai_cam(Vector3(0, 1.4, 0), 0.0, .4, 17.0, 1.2)
		return 2.8
	# in disparte, dietro la colonna, lontano dagli occhi dell'aula
	var pa := Vector3(-6.3, .9, -10.6)
	var pb := Vector3(-5.5, .9, -10.0)
	var t := 0.0
	for st in [a, b]:
		_in_scena[st.k] = true
		_etichetta(st)
		if st.seduto:
			st.alzati()
			t = 1.6
	_dopo(t, func(): _vai(a, pa, pb, "parla"))
	_dopo(t, func(): _vai(b, pb, pa, "parla"))
	t += maxf(_stima(a, pa), _stima(b, pb))
	_sott("In disparte, un accordo segreto tra %s e %s" % [_nome_f(int(e.da)), _nome_f(int(e.a))], t + 3.0)
	_vai_cam((pa + pb) / 2 + Vector3(0, 1.5, 0), PI * .25, .1, 3.8, t * .6)
	_dopo(t + 3.0, func(): _torna(a); _torna(b); _in_scena.erase(a.k); _in_scena.erase(b.k))
	return t + 3.2

func _s_tradimento(e: Dictionary) -> float:
	var tradito := _capo(int(e.a))
	var traditore := _capo(int(e.da))
	_sott("Tradimento! I %s rompono la parola data ai %s" % [_nome_f(int(e.da)), _nome_f(int(e.a))], 3.4)
	if tradito == null:
		return 2.5
	_in_scena[tradito.k] = true
	tradito.gesto("accusa")
	_etichetta(tradito)
	if traditore:
		_dopo(1.2, func(): tradito.gira_verso(traditore.position))
		_etichetta(traditore)
	_vai_cam(_testa(tradito), tradito.rotation.y + .4, .1, 4.5, 1.0)
	return 3.6

func _s_discorso(e: Dictionary) -> float:
	var st := _sen(str(e.sen))
	_sott("Discorso sullo stato della Repubblica", 4.0)
	if st == null:
		return 3.0
	_in_scena[st.k] = true
	_etichetta(st)
	var t := 0.0
	if st.seduto:
		st.alzati()
		t = 1.6
	var dove := Vector3(0, .9, -10.3)
	if (posto_di.get(st.k) is String):
		dove = CURULE + Vector3(0, 0, .6)
	_dopo(t, func(): _vai(st, dove, Vector3(0, .9, 0), "arringa"))
	t += _stima(st, dove)
	_tutti_guardano(dove + Vector3(0, 1.6, 0))
	_vai_cam(dove + Vector3(0, 1.6, 0), 0.0, .05, 5.0, t)
	return t + 4.0

func _s_battaglia(e: Dictionary) -> float:
	var esito := str(e.get("esito", ""))
	var nomi := {"S": "SCONFITTA", "D": "DISASTRO", "T": "STALLO", "P": "PAREGGIO", "V": "VITTORIA"}
	var guerra := str(e.get("guerra", ""))
	var ng: String = Motore.C[guerra].n if Motore.C.has(guerra) else "la guerra"
	var gen := ""
	for x in v.get("sen", []):
		if x.k == str(e.get("cmd", "")):
			gen = str(x.n)
	if campo == null:
		campo = Campo3D.new()
		mondo.add_child(campo)
		campo.position = CAMPO
	var mare := bool(e.get("mare", false))
	campo.prepara(e, self)
	_in_campo = true
	cam.far = 400.0
	if _cielo == null:
		var ps := ProceduralSkyMaterial.new()
		ps.sky_top_color = Color(.30, .50, .78)
		ps.sky_horizon_color = Color(.78, .74, .66)
		ps.ground_horizon_color = Color(.55, .50, .42)
		ps.ground_bottom_color = Color(.3, .27, .22)
		ps.sun_angle_max = 20.0
		_cielo = Sky.new()
		_cielo.sky_material = ps
	_env.background_mode = Environment.BG_SKY
	_env.sky = _cielo
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = .7
	_env.fog_enabled = true
	_env.fog_light_color = Color(.72, .70, .64)
	_env.fog_density = .0022
	var O := CAMPO + Vector3(0, 1.0, 0)
	var t0 := Time.get_ticks_msec()
	if _tw_cam:
		_tw_cam.kill()
	c_centro = O + Vector3(-14, 0, 0)
	c_yaw = .1
	c_pitch = .42
	c_dist = 52.0
	_applica_cam()
	_sott("%s contro %s%s" % [gen if gen != "" else "Le legioni", ("la " + ng) if Motore.C.has(guerra) else "il nemico", " in mare" if mare else ""], 3.4)
	_vai_cam(O + Vector3(-8, 0, 0), .65, .2, 28.0, 3.4)
	if not mare and campo.generale:
		_dopo(1.0, func(): _vai_cam(CAMPO + Vector3(-46, 3.0, 8), PI / 2 + .2, .08, 5.0, 1.0))
		_dopo(2.6, func(): _vai_cam(O + Vector3(-6, 0, 0), .6, .2, 26.0, 1.2))
	_dopo(3.8, func(): _vai_cam(O + Vector3(0, .3, 0), .28, .12, 12.0 if not mare else 20.0, 1.2))
	_dopo(5.2, func(): _vai_cam(O + Vector3(0, .3, 0), -.5, .16, 14.0 if not mare else 22.0, 1.4))
	var dadi := "Forza %d contro %d" % [int(e.get("forza", 0)), int(e.get("nemico", 0))]
	_dopo(3.6, func(): _sott(dadi, 2.8))
	_dopo(6.6, func():
		_sott("%s: %s" % [ng, nomi.get(esito, esito)], 3.0)
		_vai_cam(O, -.35, .42, 44.0, 2.6))
	_dopo(campo.durata, _fine_campo)
	return campo.durata + .3

func _fine_campo() -> void:
	_in_campo = false
	cam.far = 120.0
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_energy = .45
	_env.fog_enabled = false
	c_centro = Vector3(0, 1.2, -1.0)
	c_yaw = 0.0
	c_pitch = .42
	c_dist = 21.0
	_applica_cam()
	# in aula, i senatori reagiscono alla notizia
	scena_finita.emit("battaglia")

func _rimetti_tutti() -> void:
	for k in _in_scena.keys():
		var st := _sen(k)
		if st and not morti.has(k):
			_torna(st)
	_in_scena.clear()
	_tutti_guardano(null)
	for k in _evidenza:
		_stile_nome(k, false)
	_evidenza.clear()

## percorso che scende dai gradini e sale al podio senza passare attraverso le panche
func _percorso(da: Vector3, a: Vector3) -> Array:
	var p := []
	var corsia := G_X0 - 0.45
	if absf(da.x) > G_X0 - 0.1:
		p.append(Vector3(signf(da.x) * corsia, 0, da.z))
	var fine := []
	if absf(a.x) > G_X0 - 0.1:
		fine.append(Vector3(signf(a.x) * corsia, 0, a.z))
	elif a.y > 0.5 and a.z < -9.4:
		fine.append(Vector3(a.x * 0.5, 0, -8.9))
	if da.y > 0.5 and da.z < -9.4:
		p.append(Vector3(da.x * 0.5, 0, -8.9))
	return p + fine + [a]

func _vai(st: Senatore3D, a: Vector3, verso: Variant, poi := "idle", vel := 1.7) -> float:
	return st.cammina(_percorso(st.position, a), verso, poi, vel)

func _stima(st: Senatore3D, a: Vector3) -> float:
	var t := 0.0
	var da := st.position
	for p in _percorso(st.position, a):
		t += da.distance_to(p) / 1.7 + 0.25
		da = p
	return t + 0.7

func _dopo(t: float, f: Callable) -> void:
	if t <= 0.0:
		f.call()
		return
	get_tree().create_timer(t).timeout.connect(f)

static func _yaw_verso(da: Vector3, a: Vector3) -> float:
	var d := da - a
	return atan2(d.x, d.z)

# ================================================================ telecamera
func _applica_cam() -> void:
	c_pitch = clampf(c_pitch, -.05, 1.35)
	c_dist = clampf(c_dist, 1.8, 60.0 if _in_campo else 34.0)
	var d := Vector3(sin(c_yaw) * cos(c_pitch), sin(c_pitch), cos(c_yaw) * cos(c_pitch))
	var p := c_centro + d * c_dist
	if _in_campo:
		p.y = maxf(p.y, c_centro.y + .5)
	else:
		p.x = clampf(p.x, -LARGO / 2 + .5, LARGO / 2 - .5)
		p.z = clampf(p.z, -LUNGO / 2 + .5, LUNGO / 2 - .5)
		p.y = clampf(p.y, .4, ALTO - .6)
	cam.position = p
	if p.distance_to(c_centro) > .01:
		cam.look_at(c_centro, Vector3.UP)

func _vai_cam(centro: Vector3, yaw: float, pitch: float, dist: float, tempo := 1.2) -> void:
	if (not _regia_auto or Time.get_ticks_msec() / 1000.0 < _libera_fino) and not _in_campo:
		return
	if _tw_cam:
		_tw_cam.kill()
	var da := [c_centro, c_yaw, c_pitch, c_dist]
	var y2 := c_yaw + wrapf(yaw - c_yaw, -PI, PI)
	_tw_cam = create_tween()
	_tw_cam.tween_method(func(x: float):
		c_centro = da[0].lerp(centro, x)
		c_yaw = lerpf(da[1], y2, x)
		c_pitch = lerpf(da[2], pitch, x)
		c_dist = lerpf(da[3], dist, x)
		_applica_cam(), 0.0, 1.0, maxf(.2, tempo)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func vista_insieme() -> void:
	_libera_fino = 0
	var auto := _regia_auto
	_regia_auto = true
	_vai_cam(Vector3(0, 1.2, -1.0), 0.0, .42, 21.0, 1.0)
	_regia_auto = auto

func _tocca_cam() -> void:
	_libera_fino = Time.get_ticks_msec() / 1000.0 + 10.0
	if _tw_cam:
		_tw_cam.kill()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION:
		if ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			_tocca_cam(); c_dist *= .9; _applica_cam()
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_tocca_cam(); c_dist *= 1.1; _applica_cam()
		accept_event()
	elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION:
		if ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_tocca_cam()
			c_yaw -= ev.relative.x * .006
			c_pitch += ev.relative.y * .005
			_applica_cam()
		elif ev.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			_tocca_cam()
			_sposta(ev.relative)
		accept_event()
	elif ev is InputEventPanGesture:
		_tocca_cam(); c_dist *= 1.0 + ev.delta.y * .05; _applica_cam()
	elif ev is InputEventMagnifyGesture:
		_tocca_cam(); c_dist /= ev.factor; _applica_cam()
	elif ev is InputEventScreenTouch:
		if ev.pressed:
			_dita[ev.index] = ev.position
		else:
			_dita.erase(ev.index)
		_rif2 = {}
		accept_event()
	elif ev is InputEventScreenDrag:
		if not _dita.has(ev.index):
			_dita[ev.index] = ev.position
			_rif2 = {}
		var prima: Vector2 = _dita[ev.index]
		_dita[ev.index] = ev.position
		_tocca_cam()
		if _dita.size() == 1:
			_sposta(ev.position - prima)
		elif _dita.size() >= 2:
			var kk := _dita.keys()
			var a: Vector2 = _dita[kk[0]]
			var b: Vector2 = _dita[kk[1]]
			var d := a.distance_to(b)
			var ang := (b - a).angle()
			var mid := (a + b) / 2
			if not _rif2.is_empty():
				if d > 10 and _rif2.d > 10:
					c_dist *= _rif2.d / d
				# ruota come le dita: la scena segue il verso del giro
				c_yaw += wrapf(ang - _rif2.ang, -PI, PI)
				c_pitch += (mid.y - _rif2.mid.y) * .005
				_applica_cam()
			_rif2 = {"d": d, "ang": ang, "mid": mid}
		accept_event()

func _sposta(rel: Vector2) -> void:
	var k := c_dist * .0018
	var destra := Vector3(cos(c_yaw), 0, -sin(c_yaw))
	var avanti := Vector3(-sin(c_yaw), 0, -cos(c_yaw))
	c_centro += (-destra * rel.x + avanti * rel.y) * k
	if not _in_campo:
		c_centro.x = clampf(c_centro.x, -LARGO / 2, LARGO / 2)
		c_centro.z = clampf(c_centro.z, -LUNGO / 2, LUNGO / 2)
	_applica_cam()

# ================================================================ interfaccia sopra la scena
func _interfaccia() -> void:
	sopra = Control.new()
	sopra.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sopra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sopra)
	_sottotitolo = PanelContainer.new()
	var st := UI.riquadro(Color(.30, .07, .05, .88), UI.ORO, 2, 6, 14)
	_sottotitolo.add_theme_stylebox_override("panel", st)
	_sottotitolo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sottotitolo.modulate.a = 0
	sopra.add_child(_sottotitolo)
	_sott_testo = UI.paragrafo("", 600, 26, UI.ORO2, UI.font_titoli)
	_sott_testo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sott_testo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sottotitolo.add_child(_sott_testo)
	_conteggio = VBoxContainer.new()
	_conteggio.position = Vector2(14, 14)
	_conteggio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_conteggio.add_theme_constant_override("separation", 4)
	_conteggio.visible = false
	sopra.add_child(_conteggio)
	var barra := HBoxContainer.new()
	barra.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	barra.add_theme_constant_override("separation", 8)
	sopra.add_child(barra)
	_bott_regia = UI.bottone_chiaro("Regia: automatica", func(): _cambia_regia(), 20, true)
	_bott_regia.custom_minimum_size = Vector2(230, 44)
	barra.add_child(_bott_regia)
	_bott_nomi = UI.bottone_chiaro("Nomi: sì", _cambia_nomi, 20)
	_bott_nomi.custom_minimum_size = Vector2(140, 44)
	barra.add_child(_bott_nomi)
	var ins := UI.bottone_chiaro("Vista d'insieme", vista_insieme, 20)
	ins.custom_minimum_size = Vector2(190, 44)
	barra.add_child(ins)
	barra.position = Vector2(-440, 12)
	resized.connect(_disponi)

func _disponi() -> void:
	var w := minf(size.x - 40, 980)
	var h := UI.alto(_sott_testo.text, w - 28, 26, UI.font_titoli) + 28
	_sott_testo.custom_minimum_size = Vector2(w - 28, 0)
	_sottotitolo.size = Vector2(w, h)
	_sottotitolo.position = Vector2((size.x - w) / 2, size.y - h - 18)
	var barra: Control = _bott_regia.get_parent()
	barra.position = Vector2(size.x - barra.get_combined_minimum_size().x - 12, 12)

func _cambia_regia() -> void:
	_regia_auto = not _regia_auto
	_bott_regia.text = "Regia: automatica" if _regia_auto else "Regia: libera"
	if _regia_auto:
		_libera_fino = 0

func _sott(t: String, durata: float) -> void:
	_sott_testo.text = t
	_sottotitolo.modulate.a = 1.0
	_sott_fino = Time.get_ticks_msec() / 1000.0 + durata
	_disponi()

func _etichetta(st: Senatore3D) -> void:
	if st == null or _evidenza.has(st.k):
		return
	_evidenza[st.k] = true
	_stile_nome(st.k, true)

func _nome_per(st: Senatore3D) -> void:
	if _nomi.has(st.k):
		return
	var l := UI.testo(st.nome, 17, Color(1, .95, .85), UI.font_titoli)
	l.clip_text = false
	l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	l.add_theme_color_override("font_outline_color", Color(.08, .04, .02, .92))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.visible = false
	sopra.add_child(l)
	sopra.move_child(l, 0)
	_nomi[st.k] = l
	_stile_nome(st.k, _evidenza.has(st.k))

func _stile_nome(k: String, grande: bool) -> void:
	var l: Label = _nomi.get(k)
	var st := _sen(k)
	if l == null or st == null:
		return
	l.add_theme_font_size_override("font_size", 23 if grande else 16)
	var c := UI.colore(st.f).lightened(.55) if st.f >= 0 else Color(1, .95, .85)
	l.add_theme_color_override("font_color", UI.ORO2 if grande else c)
	l.reset_size()

func _togli_nome(k: String) -> void:
	if _nomi.has(k):
		_nomi[k].queue_free()
		_nomi.erase(k)
	_evidenza.erase(k)

func _cambia_nomi() -> void:
	nomi_on = not nomi_on
	_bott_nomi.text = "Nomi: sì" if nomi_on else "Nomi: no"

func _mostra_conteggio(si: bool) -> void:
	_conteggio.visible = si
	for c in _conteggio.get_children():
		c.queue_free()
	if not si:
		return
	var ff: Array = v.get("f", [])
	for i in ff.size():
		var riga := PanelContainer.new()
		riga.add_theme_stylebox_override("panel", UI.riquadro(Color(.12, .07, .04, .78), UI.colore(i), 2, 5, 6))
		riga.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := str(ff[i].nome)
		var vv: Variant = _voti.get(i)
		var col := Color(.9, .85, .75)
		if vv != null:
			t += ":  " + {"si": "SÌ", "no": "NO", "ast": "astenuti", "veto": "VETO"}.get(vv[0], str(vv[0]))
			if vv[0] in ["si", "no"]:
				t += " (%d)" % vv[1]
			col = {"si": Color(.7, 1, .6), "no": Color(1, .6, .5)}.get(vv[0], col)
		var l := UI.testo(t, 20, col, UI.font_titoli)
		l.clip_text = false
		l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		riga.add_child(l)
		_conteggio.add_child(riga)
