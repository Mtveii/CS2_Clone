class_name TriplanarWeights
extends RefCounted
## GDScript mirror of atlas_triplanar.gdshader weight math, for unit tests.

static func weights(n: Vector3, power: float = 6.0) -> Vector3:
	var w := Vector3(pow(absf(n.x), power), pow(absf(n.y), power), pow(absf(n.z), power))
	return w / maxf(w.x + w.y + w.z, 0.0001)
