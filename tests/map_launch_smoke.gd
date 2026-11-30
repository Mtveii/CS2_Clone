extends SceneTree
## Проверка принципа запуска КАЖДОЙ карты: VMAP → меши → пол → спавн → камера → движение.
## Обнаруживает «битые» карты, у которых нет пола/спавна/геометрии.

var failures: int = 0
var checks: int = 0


func _check(c: bool, m: String) -> void:
	checks += 1
	if not c:
		failures += 1
		push_error("[fail] " + m)


func _collect_files() -> Array:
	var files: Array = ["oasis.vmap", "training_arena.vmap",
			"buildings_12.vmap", "medieval_prop_0.vmap"]
	var f := FileAccess.open("res://assets/maps/variants.json", FileAccess.READ)
	if f != null:
		var parsed = JSON.parse_string(f.get_as_text())
		if parsed is Array:
			for e in parsed:
				files.append(String(e.get("file", "")))
		f.close()
	var c := FileAccess.open("res://assets/maps/catalog.json", FileAccess.READ)
	if c != null:
		var cat = JSON.parse_string(c.get_as_text())
		if cat is Dictionary:
			for e in cat.get("maps", []):
				files.append(String(e.get("file", "")))
		c.close()
	var out: Array = []
	for file in files:
		if not file.is_empty() and FileAccess.file_exists("res://assets/maps/" + file) \
				and not out.has(file):
			out.append(file)
	return out


func _init() -> void:
	var files := _collect_files()
	_check(files.size() >= 50, "50+ уникальных VMAP-файлов (%d)" % files.size())
	for file in files:
		var id: String = file.replace(".vmap", "")
		var cfg := ConfigFile.new()
		cfg.set_value("map", "id", id)
		cfg.save("user://selected_map.cfg")
		var c = load("res://scenes/client.tscn").instantiate()
		c.server_url = "ws://127.0.0.1:1"
		root.add_child(c)
		await process_frame
		await process_frame
		_check(c.selected_map == id, id + ": карта выбрана")
		_check(c.map_meshes.size() > 0, id + ": чанки построены")
		_check(c.get_node_or_null("MapBase/MapFloor") != null, id + ": пол создан")
		var aabb: AABB = c._map_bounds()
		var expanded: AABB = aabb.grow(2.0)
		_check(expanded.has_point(c.camera.global_position),
			id + ": камера в зоне карты")
		var ground: float = c.ground_u_at(c.movement.pos_u)
		_check(not is_nan(ground), id + ": пол конечен")
		var start: Vector3 = c.movement.pos_u
		var ev := InputEventKey.new()
		ev.keycode = KEY_W
		ev.pressed = true
		Input.parse_input_event(ev)
		for i in range(8):
			await process_frame
		var horiz := Vector2(c.movement.pos_u.x - start.x, c.movement.pos_u.z - start.z)
		_check(horiz.length() > 0.1, id + ": игрок двигается по карте")
		root.remove_child(c)
		c.free()
	var cfg := ConfigFile.new()
	cfg.set_value("map", "id", "oasis")
	cfg.save("user://selected_map.cfg")

	print("CHECKS: %d" % checks)
	print("RESULT: PASS" if failures == 0 else "RESULT: FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)
