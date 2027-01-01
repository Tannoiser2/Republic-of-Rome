class_name Campo3D
extends Node3D
## Il campo di battaglia (o il mare) dove la regia manda la telecamera quando si combatte:
## due eserciti di soldatini che marciano, si scontrano e poi uno dei due cede.

const FILE := 5
const RIGHE := 6
const COORTI := 8
const NAVI := 9

var mare := false
var roma: MultiMeshInstance3D
var nemici: MultiMeshInstance3D
var terra: Node3D
var acqua: MeshInstance3D
var generale: Senatore3D
var t := -1.0
var durata := 9.5
var esito := "V"
var _caduti := [{}, {}]     # indice soldato -> istante della caduta
var _fase_caduti := [0.0, 0.0]
var _base := [[], []]
var _rng := RandomNumberGenerator.new()
var _mesh_soldato: ArrayMesh
var _mesh_nave: ArrayMesh
var _mat: ShaderMaterial

const COLORE_NEMICO := {"punica": Color(.40, .18, .42), "gallica": Color(.28, .42, .18), "germanica": Color(.30, .36, .16), "germania": Color(.30, .36, .16), "britannia": Color(.22, .38, .30),
	"macedonica": Color(.18, .32, .60), "siriana": Color(.55, .42, .12), "illirica": Color(.20, .45, .52), "spagnola": Color(.62, .46, .16), "mitridatica": Color(.45, .14, .30),
	"partica": Color(.50, .36, .14), "giugurtina": Color(.58, .40, .22), "cilicia": Color(.12, .22, .28), "alessandrina": Color(.62, .56, .22), "schiavi": Color(.42, .38, .34), "sociale": Color(.45, .25, .15)}

func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/3d/soldato.gdshader")
	_mesh_soldato = _fai_soldato()
	_mesh_nave = _fai_nave()
	terra = Node3D.new()
	add_child(terra)
	var pm := PlaneMesh.new()
	pm.size = Vector2(320, 320)
	var suolo := MeshInstance3D.new()
	suolo.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/3d/prato.gdshader")
	suolo.material_override = sm
	terra.add_child(suolo)
	# colline
	var col := ShaderMaterial.new()
	col.shader = sm.shader
	for c in [[Vector3(-46, -6, 8), 14.0], [Vector3(30, -9, -40), 22.0], [Vector3(-20, -14, -60), 30.0], [Vector3(60, -10, 30), 20.0], [Vector3(-70, -12, -20), 24.0]]:
		var s := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = c[1]
		sp.height = c[1] * 2
		s.mesh = sp
		s.scale = Vector3(1, .55, 1)
		s.position = c[0]
		s.material_override = col
		terra.add_child(s)
	acqua = MeshInstance3D.new()
	var am := PlaneMesh.new()
	am.size = Vector2(320, 320)
	am.subdivide_width = 80
	am.subdivide_depth = 80
	acqua.mesh = am
	var mm := ShaderMaterial.new()
	mm.shader = load("res://assets/3d/mare.gdshader")
	acqua.material_override = mm
	add_child(acqua)
	roma = _esercito()
	nemici = _esercito()
	set_process(false)

func _esercito() -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	mi.multimesh = m
	mi.material_override = _mat
	add_child(mi)
	return mi

# ---------------------------------------------------------------- i modelli, fatti di primitive
func _parte(arr: Dictionary, mesh: PrimitiveMesh, x: Transform3D, c: Color) -> void:
	var a := mesh.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var base: int = arr.v.size()
	for i in v.size():
		arr.v.append(x * v[i])
		arr.n.append((x.basis * n[i]).normalized())
		arr.c.append(c)
	for i in idx:
		arr.i.append(base + i)

func _chiudi(arr: Dictionary) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = arr.v
	a[Mesh.ARRAY_NORMAL] = arr.n
	a[Mesh.ARRAY_COLOR] = arr.c
	a[Mesh.ARRAY_INDEX] = arr.i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func _nuovo() -> Dictionary:
	return {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}

func _fai_soldato() -> ArrayMesh:
	var a := _nuovo()
	var squadra := Color(1, 1, 1, 0)        # alfa 0: colore dell'esercito
	var pelle := Color(.62, .45, .33)
	var bronzo := Color(.55, .42, .2)
	var legno := Color(.35, .24, .14)
	var gambe := CylinderMesh.new()
	gambe.top_radius = .17; gambe.bottom_radius = .21; gambe.height = .95; gambe.radial_segments = 8
	_parte(a, gambe, Transform3D(Basis(), Vector3(0, .48, 0)), squadra)
	var busto := CylinderMesh.new()
	busto.top_radius = .2; busto.bottom_radius = .18; busto.height = .5; busto.radial_segments = 8
	_parte(a, busto, Transform3D(Basis(), Vector3(0, 1.18, 0)), bronzo)
	var testa := SphereMesh.new()
	testa.radius = .12; testa.height = .24; testa.radial_segments = 8; testa.rings = 4
	_parte(a, testa, Transform3D(Basis(), Vector3(0, 1.56, 0)), pelle)
	var elmo := SphereMesh.new()
	elmo.radius = .14; elmo.height = .2; elmo.radial_segments = 8; elmo.rings = 3; elmo.is_hemisphere = true
	_parte(a, elmo, Transform3D(Basis(), Vector3(0, 1.6, 0)), bronzo)
	var scudo := BoxMesh.new()
	scudo.size = Vector3(.55, .8, .07)
	_parte(a, scudo, Transform3D(Basis(), Vector3(-.08, 1.0, .26)), squadra)
	var lancia := BoxMesh.new()
	lancia.size = Vector3(.03, 2.3, .03)
	_parte(a, lancia, Transform3D(Basis(Vector3.RIGHT, .25), Vector3(.26, 1.2, .1)), legno)
	return _chiudi(a)

func _fai_nave() -> ArrayMesh:
	var a := _nuovo()
	var legno := Color(.33, .22, .13)
	var squadra := Color(1, 1, 1, 0)
	var scafo := BoxMesh.new()
	scafo.size = Vector3(1.6, .9, 7.0)
	_parte(a, scafo, Transform3D(Basis(), Vector3(0, .3, 0)), legno)
	var prua := PrismMesh.new()
	prua.size = Vector3(1.6, 1.6, .9)
	_parte(a, prua, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, .3, 3.9)), legno)
	var rostro := BoxMesh.new()
	rostro.size = Vector3(.25, .25, 1.2)
	_parte(a, rostro, Transform3D(Basis(), Vector3(0, -.05, 4.6)), Color(.5, .4, .2))
	var albero := CylinderMesh.new()
	albero.top_radius = .07; albero.bottom_radius = .09; albero.height = 5.0; albero.radial_segments = 6
	_parte(a, albero, Transform3D(Basis(), Vector3(0, 3.0, .5)), legno)
	var vela := BoxMesh.new()
	vela.size = Vector3(3.6, 2.6, .05)
	_parte(a, vela, Transform3D(Basis(), Vector3(0, 3.6, .5)), squadra)
	var remi := BoxMesh.new()
	remi.size = Vector3(4.6, .06, 5.0)
	_parte(a, remi, Transform3D(Basis(), Vector3(0, .1, 0)), legno)
	return _chiudi(a)

# ---------------------------------------------------------------- la battaglia
func prepara(e: Dictionary, aula: Aula3D) -> void:
	mare = bool(e.get("mare", false))
	esito = str(e.get("esito", "V"))
	terra.visible = not mare
	acqua.visible = mare
	_rng.randomize()
	var gid := str(e.get("guerra", ""))
	var serie: String = str(Motore.C[gid].get("serie", "")) if Motore.C.has(gid) else gid
	var col_n: Color = COLORE_NEMICO.get(serie, Color(.45, .35, .25))
	for lato in 2:
		var mi: MultiMeshInstance3D = roma if lato == 0 else nemici
		var m := mi.multimesh
		m.instance_count = 0
		m.mesh = _mesh_nave if mare else _mesh_soldato
		var n := NAVI if mare else COORTI * FILE * RIGHE
		m.instance_count = n
		_base[lato] = []
		for i in n:
			var b: Vector3
			if mare:
				b = Vector3(-(i % 2) * 9.0 - _rng.randf() * 2.0, 0, (i - NAVI / 2.0) * 6.0 + _rng.randf())
			else:
				var c := i / (FILE * RIGHE)
				var r := (i % (FILE * RIGHE)) / FILE
				var fcol := i % FILE
				var linea := c / 4
				var posto := c % 4
				b = Vector3(-r * 1.1 - linea * 9.0 + _rng.randf_range(-.1, .1), 0, (posto - 1.5) * 8.0 + (fcol - 2) * 1.05 + linea * 4.0 + _rng.randf_range(-.1, .1))
			_base[lato].append([b, _rng.randf() * TAU])
			m.set_instance_custom_data(i, Color(.62, .12, .09) if lato == 0 else col_n)
	_caduti = [{}, {}]
	# quanti cadono: chi perde di più
	var perdite := {"V": [.08, .45], "S": [.45, .10], "D": [.7, .05], "P": [.22, .22], "T": [.15, .15]}
	var pp: Array = perdite.get(esito, [.2, .2])
	_fase_caduti = [pp[0], pp[1]]
	# il generale romano guarda dall'alto della collina
	if generale:
		generale.queue_free()
		generale = null
	var k := str(e.get("cmd", ""))
	if not mare:
		var s: Dictionary = {}
		for x in aula.v.get("sen", []):
			if x.k == k:
				s = x
		generale = Senatore3D.new()
		add_child(generale)
		var f := int(s.get("f", 0))
		generale.prepara("gen", str(s.get("carta", "")), f, str(s.get("n", "")), UI.colore(f))
		generale.position = Vector3(-46, 1.35, 8)
		generale.rotation.y = PI / 2 - .3
		generale.anima("arringa", 0.0)
	t = 0.0
	_aggiorna_pose()
	set_process(true)

func _process(dt: float) -> void:
	if t < 0:
		return
	t += dt
	_aggiorna_pose()
	if t > durata + 1.0:
		t = -1.0
		set_process(false)

func _aggiorna_pose() -> void:
	var marcia := smoothstep(0.0, 3.6, t)
	var scontro := clampf((t - 3.6) / 3.0, 0.0, 1.0)
	var dopo := maxf(0.0, t - 6.6)
	var perde := -1
	if esito in ["V"]:
		perde = 1
	elif esito in ["S", "D"]:
		perde = 0
	for lato in 2:
		var dir := 1.0 if lato == 0 else -1.0
		var m := (roma if lato == 0 else nemici).multimesh
		var inizio := 34.0 if not mare else 40.0
		var fronte := lerpf(-inizio, -1.0 if not mare else -4.0, marcia)
		var quota: float = float(_fase_caduti[lato]) * scontro
		var n: int = _base[lato].size()
		for i in n:
			var b: Vector3 = _base[lato][i][0]
			var fase: float = _base[lato][i][1]
			var p := Vector3((fronte + b.x) * dir, 0, b.z)
			var giro := PI / 2 * dir
			var caduto: bool = fmod(fase * 7.31, 1.0) < quota
			if mare:
				p.y = sin(t * 1.3 + fase) * .15
				var b2 := Basis(Vector3.UP, giro) * Basis(Vector3.FORWARD, sin(t + fase) * .04)
				if caduto:
					var affonda := clampf((scontro - fmod(fase * 7.31, 1.0) / maxf(quota, .01)) , 0.0, 1.0)
					p.y -= 1.5 * affonda + dopo * .6
					b2 = b2 * Basis(Vector3.FORWARD, .5 * affonda)
				elif lato == perde and dopo > 0:
					p.x -= dir * dopo * dopo * 1.2
					b2 = Basis(Vector3.UP, giro + PI * clampf(dopo, 0, 1))
				m.set_instance_transform(i, Transform3D(b2, p))
				continue
			var bas := Basis(Vector3.UP, giro)
			if t < 3.6:
				p.y = absf(sin(t * 7.0 + fase)) * .08
			elif t < 6.6:
				p.x += dir * sin(t * 9.0 + fase) * .25 * (1.0 if b.x > -2.0 else .3)
			if caduto:
				bas = bas * Basis(Vector3.RIGHT, -PI / 2 * clampf(scontro * 3.0 - fmod(fase, 1.0), 0, 1))
				p.y = .1
			elif dopo > 0:
				if lato == perde:
					bas = Basis(Vector3.UP, giro + PI)
					p.x -= dir * dopo * 4.5
					p.y = absf(sin(t * 11.0 + fase)) * .1
				elif perde >= 0:
					p.x += dir * dopo * 1.2
					p.y = absf(sin(t * 7.0 + fase)) * .08
			m.set_instance_transform(i, Transform3D(bas, p))
