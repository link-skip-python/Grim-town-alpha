class_name Flesh
## What a body is made of under the skin, at any place on the body at rest: skin, fat, muscle, bone
## and the organs. Used for the walls of bullet holes and the ends of torn limbs.

const SKIN := Color(0.80, 0.52, 0.45, 0.25)        # alpha: how much blood lies on it
const FAT := Color(0.88, 0.70, 0.36, 0.45)
const FASCIA := Color(0.82, 0.62, 0.56, 0.5)
const MUSCLE := Color(0.50, 0.085, 0.07, 0.75)
const BONE := Color(0.88, 0.80, 0.66, 0.5)
const MARROW := Color(0.52, 0.12, 0.10, 0.8)
const LUNG := Color(0.74, 0.45, 0.43, 0.8)
const HEART := Color(0.46, 0.07, 0.07, 0.9)
const LIVER := Color(0.34, 0.07, 0.05, 0.9)
const GUT := Color(0.80, 0.55, 0.47, 0.75)

## bone of the skeleton: [next bone, sideways places of the real bones and how thick they are]
const LIMBS := {"upper_arm": ["forearm", [[0.0, 0.0, 0.0105]]], "forearm": ["hand", [[0.011, 0.0, 0.0068], [-0.011, 0.0, 0.0072]]],
	"thigh": ["shin", [[0.0, 0.0, 0.0145]]], "shin": ["foot", [[0.004, 0.012, 0.0125], [0.02, -0.012, 0.006]]]}

static var _noise: FastNoiseLite


static func noise(p: Vector3, scale: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 1.0
		_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	return _noise.get_noise_3dv(p * scale) * 0.5 + 0.5


static func fat_depth(bone: String) -> float:
	return 0.010 if bone in ["spine", "pelvis"] else 0.007 if bone in ["chest"] or bone.begins_with("thigh") else 0.0045 if bone.begins_with("upper") else 0.003


## `depth`: how far under the skin.
static func at(body: Body, p: Vector3, depth: float, bone: String) -> Color:
	var fat := fat_depth(bone) * (0.7 + 0.6 * noise(p, 130.0))
	if depth < 0.0016:
		return SKIN
	if depth < fat:
		return FAT.lerp(Color(0.90, 0.78, 0.50, 0.35), noise(p, 420.0)).lerp(MUSCLE, 0.35 * smoothstep(0.6, 0.85, noise(p, 210.0)))
	if depth < fat + 0.0012:
		return FASCIA
	var kind := bone.get_slice("_L", 0).get_slice("_R", 0)
	if LIMBS.has(kind):
		var start := body.rest_of(bone)
		var end := body.rest_of(LIMBS[kind][0] + bone.right(2))
		var axis := (end - start).normalized()
		var off := p - start
		off -= axis * off.dot(axis)
		var side := axis.cross(Vector3.BACK).normalized()
		var ahead := side.cross(axis)
		for real: Array in LIMBS[kind][1]:
			var d: float = (off - side * float(real[0]) - ahead * float(real[1])).length()
			if d < real[2]:
				return BONE if d > real[2] * 0.5 else MARROW
		return _muscle(Vector3(off.dot(side), off.dot(ahead), 0), p)
	var c := p - Vector3(0, body.rest_of("chest").y - 1.30, 0)          # organs sit as in tools/make_gore.py
	if absf(c.x) < 0.024 and absf(c.z + 0.075) < 0.026:
		return BONE
	if bone == "chest" or bone == "spine":
		if c.y > 1.16 and c.y < 1.47 and depth > 0.012 and depth < 0.021 and fposmod(c.y + absf(c.x) * 0.25, 0.027) < 0.013:
			return BONE
		if _in(c, Vector3(0.018, 1.305, 0.045), Vector3(0.040, 0.055, 0.036)):
			return HEART
		for side: float in [-1.0, 1.0]:
			if _in(c, Vector3(side * 0.068, 1.335, -0.005), Vector3(0.058, 0.12, 0.075)):
				return LUNG.lerp(Color(0.60, 0.28, 0.28, 0.9), noise(p, 260.0))
		if _in(c, Vector3(-0.035, 1.205, 0.02), Vector3(0.092, 0.048, 0.062)):
			return LIVER
	if _in(c, Vector3(0, 1.05, 0.03), Vector3(0.10, 0.12, 0.06)):
		return GUT if noise(p, 60.0) > 0.42 else GUT.darkened(0.45)
	return _muscle(Vector3(p.x, p.z, 0), p)


static func _in(p: Vector3, middle: Vector3, size: Vector3) -> bool:
	return ((p - middle) / size).length_squared() < 1.0


## Bundles with pale sheets between them, and fibres inside.
static func _muscle(flat: Vector3, p: Vector3) -> Color:
	var cell := noise(flat, 62.0)
	var gap := smoothstep(0.035, 0.0, absf(cell - 0.5))
	var fibre := noise(flat, 620.0)
	return MUSCLE.lerp(Color(0.34, 0.035, 0.03, 0.85), fibre * 0.8).lerp(FASCIA, gap * 0.65).lerp(FAT, 0.35 * smoothstep(0.72, 0.9, noise(p, 95.0)))
