extends SceneTree
func _init():
 var cfg=ConfigFile.new(); cfg.set_value("map","id","pilot_atlas_buildings"); cfg.save("user://selected_map.cfg")
 var c=load("res://scenes/client.tscn").instantiate(); c.server_url="ws://127.0.0.1:1"; root.add_child(c)
 await process_frame
 print("chunks=",c.map_meshes.size())
 quit()
