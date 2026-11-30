extends SceneTree
## VMAP v2 mesher: vertex split on material boundaries + no mixed UV2 in a triangle.
## v1 path remains byte-compatible (no UV2 array, original colors).

const VoxelWorldStore = preload("res://shared/voxel/voxel_world.gd")
const VoxelMeshGen = preload("res://shared/voxel/voxel_mesher.gd")
const VoxelMaterialData = preload("res://shared/voxel/voxel_material.gd")

var failures: int = 0


func _check(c: bool, m: String) -> void:
	if c:
		print("[ok]   ", m)
	else:
		failures += 1
		push_error("[fail] " + m)


func _make_world(atlas: bool) -> VoxelWorldStore:
	var w := VoxelWorldStore.new()
	w.bounds_min = Vector3i(-8, -8, -8)
	w.bounds_max = Vector3i(16, 16, 16)
	if atlas:
		var pal := PackedByteArray()
		for i in range(256):
			pal.append(50); pal.append(60); pal.append(70); pal.append(255)
		pal[4] = 220; pal[5] = 30; pal[6] = 50
		pal[8] = 30; pal[9] = 220; pal[10] = 50
		w.set_palette_data(pal)
	for x in range(0, 10):
		for z in range(0, 10):
			var v := Vector3i(x, 0, z)
			w.set_voxel_material(v, VoxelMaterialData.MaterialId.CONCRETE)
			if atlas:
				w.set_voxel_palette(v, 1 if x < 5 else 2)
	return w


func _check_triangles(mesh: ArrayMesh) -> void:
	var arrays: Array = mesh.surface_get_arrays(0)
	var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	_check(uv2.size() > 0, "UV2 array present")
	var mixed: int = 0
	for t in range(0, idx.size(), 3):
		var a: Vector2 = uv2[idx[t]]
		var b: Vector2 = uv2[idx[t + 1]]
		var c: Vector2 = uv2[idx[t + 2]]
		if a.distance_to(b) > 0.0001 or a.distance_to(c) > 0.0001:
			mixed += 1
	_check(mixed == 0, "no triangle mixes UV2 origins (%d mixed)" % mixed)


func _init() -> void:
	var v1 := _make_world(false)
	var mesh1 := VoxelMeshGen.build(v1, Vector3i.ZERO, VoxelMeshGen.SURFACE_NETS)
	var arrays1: Array = mesh1.surface_get_arrays(0)
	_check(arrays1[Mesh.ARRAY_COLOR] != null, "v1 colors preserved")
	_check(arrays1[Mesh.ARRAY_TEX_UV2] == null, "v1 has no UV2")

	var v2 := _make_world(true)
	var mesh2 := VoxelMeshGen.build(v2, Vector3i.ZERO, VoxelMeshGen.SURFACE_NETS)
	_check_triangles(mesh2)
	var arrays2: Array = mesh2.surface_get_arrays(0)
	var verts1: int = (arrays1[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var verts2: int = (arrays2[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	_check(verts2 > 0 and verts2 < verts1 * 2,
		"vertex budget bounded near material edge (%d → %d)" % [verts1, verts2])
	print("RESULT: PASS" if failures == 0 else "RESULT: FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)
