extends SceneTree
## GDScript mirror of shader blend weights. Catches single-axis domination.

const W = preload("res://shared/voxel/triplanar_weights.gd")

var failures: int = 0


func _check(c: bool, m: String) -> void:
	if c:
		print("[ok]   ", m)
	else:
		failures += 1
		push_error("[fail] " + m)


func _init() -> void:
	var up := W.weights(Vector3(0, 1, 0))
	_check(up.y > 0.99 and up.x < 0.01, "vertical normal → Y axis")
	var diag := W.weights(Vector3(0.707, 0.707, 0))
	_check(maxf(diag.x, maxf(diag.y, diag.z)) < 0.9,
		"45°: no axis dominates (%.3f)" % maxf(diag.x, maxf(diag.y, diag.z)))
	_check(absf(diag.x + diag.y + diag.z - 1.0) < 0.0001, "45° weights sum to 1")
	_check(not is_nan(diag.x) and not is_nan(diag.y) and not is_nan(diag.z),
		"45° weights finite")
	print("RESULT: PASS" if failures == 0 else "RESULT: FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)
