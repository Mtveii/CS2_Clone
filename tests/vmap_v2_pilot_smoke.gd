extends SceneTree
## Pilot VMAP v2: shader material, atlas texture, UV2 mesh and identity transform.
## Also proves v1 path is unchanged.

var failures: int = 0


func _check(c: bool, m: String) -> void:
	if c:
		print("[ok]   ", m)
	else:
		failures += 1
		push_error("[fail] " + m)


func _select(id: String) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("map", "id", id)
	cfg.save("user://selected_map.cfg")


func _spawn(id: String):
	var c = load("res://scenes/client.tscn").instantiate()
	c.server_url = "ws://127.0.0.1:1"
	root.add_child(c)
	await process_frame
	await process_frame
	return c


func _init() -> void:
	_select("oasis")
	var v1 = await _spawn("oasis")
	var m1: Material = v1.map_meshes[0].material_override
	_check(m1 is StandardMaterial3D, "v1 Oasis uses StandardMaterial3D")
	var a1: Array = v1.map_meshes[0].mesh.surface_get_arrays(0)
	_check(a1[Mesh.ARRAY_TEX_UV2] == null, "v1 mesh has no UV2")
	root.remove_child(v1); v1.free()

	for id in ["pilot_atlas_buildings", "pilot_atlas_dungeon", "pilot_atlas_medieval"]:
		_select(id)
		var c = await _spawn(id)
		_check(c.selected_map == id, id + ": selected")
		_check(c.map_meshes.size() > 0, id + ": chunks built")
		var mi: MeshInstance3D = c.map_meshes[0]
		_check(mi.transform == Transform3D.IDENTITY, id + ": identity transform")
		var mat: Material = mi.material_override
		_check(mat is ShaderMaterial, id + ": ShaderMaterial")
		if mat is ShaderMaterial:
			var tex: ImageTexture = mat.get_shader_parameter("atlas") as ImageTexture
			_check(tex != null and tex.get_size() == Vector2(288, 288),
				id + ": atlas 288x288")
		var arr: Array = mi.mesh.surface_get_arrays(0)
		var uv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
		_check(uv2 != null and uv2.size() > 0, id + ": UV2 present")
		root.remove_child(c); c.free()
	_select("oasis")
	print("RESULT: PASS" if failures == 0 else "RESULT: FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)
