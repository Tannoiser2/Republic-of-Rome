class_name Senatore3D
extends Node3D
## Un senatore in 3D: stesso corpo per tutti (o il modello suo, se esiste in assets/3d/senatori),
## toga col bordo del colore della fazione, animazioni Meshy e una testa che guarda chi parla.

const CORPO := "res://assets/3d/senatore.glb"
const ANIM := "res://assets/3d/anim_senatore.res"
## carte con lo stesso ritratto di un'altra: usano lo stesso modello
const STESSO_VOLTO := {"mr28": "er18", "mr13": "er21", "er22": "er23", "mr14": "er25", "mr34": "er36", "er40": "er39", "mr31": "lr12",
	"er31": "lr22", "lr25": "lr24", "lr35": "lr34", "lr47": "lr46", "lr27": "mr08", "er11": "mr08", "mr36": "mr09", "mr27": "mr26"}

static var _corpo: PackedScene
static var _lib: AnimationLibrary
static var _shader: Shader

var k := ""
var f := -1
var nome := ""
var seduto := false
var stato := "idle"
var ap: AnimationPlayer
var skel: Skeleton3D
var mat: ShaderMaterial
var _testa := -1
var _collo := -1
var guarda: Variant = null          # Vector3 (globale) o null
var _yaw_testa := 0.0
var _scuoti := 0.0
var _passi: Tween
var _dopo := ""                     # animazione da mettere quando finisce la transizione

static func modello(carta: String) -> PackedScene:
	var id: String = STESSO_VOLTO.get(carta, carta)
	var p := "res://assets/3d/senatori/%s.glb" % id
	if ResourceLoader.exists(p):
		return load(p)
	if _corpo == null:
		_corpo = load(CORPO)
	return _corpo

func prepara(kk: String, carta: String, fazione: int, n: String, colore: Color) -> void:
	k = kk
	f = fazione
	nome = n
	name = "S_" + kk
	var m: Node3D = modello(carta).instantiate()
	add_child(m)
	if _lib == null:
		_lib = load(ANIM)
	skel = m.find_child("Skeleton3D", true, false)
	ap = AnimationPlayer.new()
	m.add_child(ap)
	ap.root_node = ap.get_path_to(m)
	ap.add_animation_library("", _lib)
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	ap.animation_finished.connect(_finita)
	if skel:
		_testa = skel.find_bone("Head")
		_collo = skel.find_bone("neck")
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		var orig: Material = mesh.surface_get_material(0)
		if _shader == null:
			_shader = load("res://assets/3d/toga.gdshader")
		mat = ShaderMaterial.new()
		mat.shader = _shader
		if orig is BaseMaterial3D and orig.albedo_texture:
			mat.set_shader_parameter("albedo_tex", orig.albedo_texture)
		mat.set_shader_parameter("tinta", colore)
		(mi as MeshInstance3D).material_override = mat
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	anima("idle", 0.0)
	ap.seek(randf() * 5.0, true)

func colora(c: Color) -> void:
	if mat:
		mat.set_shader_parameter("tinta", c)

func luce(x: float) -> void:
	if mat:
		mat.set_shader_parameter("luce", x)

## ---------------------------------------------------------------- animazioni
func anima(n: String, fusione := 0.35) -> void:
	if ap == null or not ap.has_animation(n):
		return
	_dopo = ""
	stato = n
	ap.play(n, fusione)

func _finita(n: StringName) -> void:
	match str(n):
		"siede":
			seduto = true
			anima("seduto", 0.25)
			ap.seek(randf() * 6.0, true)
		"alza":
			seduto = false
			anima(_dopo if _dopo != "" else "idle", 0.3)
		"pugnala":
			anima("idle", 0.4)
		"muore":
			stato = "morto"
		_:
			if _dopo != "":
				anima(_dopo)

func siedi(subito := false) -> void:
	if subito:
		seduto = true
		anima("seduto", 0.0)
		ap.seek(randf() * 8.0, true)
		return
	if seduto or stato == "siede":
		return
	anima("siede", 0.3)

func alzati(poi := "idle") -> void:
	if not seduto:
		if stato != poi:
			anima(poi)
		return
	anima("alza", 0.25)
	_dopo = poi

## in piedi fa il gesto (arringa, accusa, parla...), seduto prima si alza
func gesto(n: String) -> void:
	if seduto:
		alzati(n)
	else:
		anima(n)

func vota_si() -> void:
	if seduto:
		anima("vota", 0.25)
	else:
		anima("parla")

func smetti_voto() -> void:
	if stato == "vota":
		anima("seduto", 0.35)

func scuoti_testa() -> void:
	_scuoti = 1.4

func muori() -> void:
	if _passi:
		_passi.kill()
	seduto = false
	anima("muore", 0.2)

## cammina lungo i punti (coordinate del genitore) e poi si gira verso "verso"; restituisce la durata
func cammina(dove: Variant, verso: Variant = null, poi := "idle", vel := 1.25) -> float:
	var punti: Array = dove if dove is Array else [dove]
	if _passi:
		_passi.kill()
	var tot := 0.0
	var da := position
	var giro := rotation.y
	_passi = create_tween()
	var mosso := false
	for p in punti:
		var d: float = da.distance_to(p)
		if d < 0.05:
			continue
		var dir: Vector3 = (p - da)
		var g := atan2(dir.x, dir.z) if Vector2(dir.x, dir.z).length() > 0.05 else giro
		_passi.tween_property(self, "rotation:y", _vicino(giro, g), 0.25)
		if not mosso:
			_passi.parallel().tween_callback(anima.bind("cammina", 0.3))
			mosso = true
		_passi.tween_property(self, "position", p, d / vel)
		tot += d / vel + 0.25
		giro = _vicino(giro, g)
		da = p
	if verso is Vector3:
		var d2: Vector3 = (verso as Vector3) - da
		_passi.tween_property(self, "rotation:y", _vicino(giro, atan2(d2.x, d2.z)), 0.4)
		tot += 0.4
	_passi.tween_callback(anima.bind(poi, 0.3))
	return tot + 0.3

func gira_verso(p: Vector3, tempo := 0.4) -> void:
	var d := p - position
	var g := atan2(d.x, d.z)
	var tw := create_tween()
	tw.tween_property(self, "rotation:y", _vicino(rotation.y, g), tempo)

static func _vicino(da: float, a: float) -> float:
	return da + wrapf(a - da, -PI, PI)

## ---------------------------------------------------------------- la testa
func _process(dt: float) -> void:
	if ap == null:
		return
	ap.advance(dt)
	if skel == null or _testa < 0 or stato in ["muore", "morto", "cammina", "pugnala"]:
		return
	var voluto := 0.0
	if guarda is Vector3:
		var loc: Vector3 = global_transform.affine_inverse() * (guarda as Vector3)
		voluto = clampf(atan2(loc.x, loc.z), -1.0, 1.0)
	if _scuoti > 0:
		_scuoti -= dt
		voluto += sin(_scuoti * 14.0) * 0.38 * minf(1.0, _scuoti)
	_yaw_testa = lerpf(_yaw_testa, voluto, minf(1.0, dt * 5.0))
	if absf(_yaw_testa) < 0.01:
		return
	var su: Vector3 = (skel.global_transform.basis.inverse() * global_transform.basis.y).normalized()
	var gp: Transform3D = skel.get_bone_global_pose(_testa)
	gp.basis = Basis(su, _yaw_testa) * gp.basis
	skel.set_bone_global_pose(_testa, gp)
