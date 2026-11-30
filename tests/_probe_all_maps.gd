extends SceneTree
func _init():
 var files: Array = ["oasis.vmap","training_arena.vmap","buildings_12.vmap","medieval_prop_0.vmap"]
 var f=FileAccess.open("res://assets/maps/variants.json",FileAccess.READ)
 var v=JSON.parse_string(f.get_as_text()); f.close()
 for e in v: files.append(String(e.get("file","")))
 var bad: Array = []
 for file in files:
  var cfg=ConfigFile.new(); cfg.set_value("map","id",file.replace(".vmap","")); cfg.save("user://selected_map.cfg")
  var c=load("res://scenes/client.tscn").instantiate(); c.server_url="ws://127.0.0.1:1"; root.add_child(c); await process_frame; await process_frame
  var a=AABB(); var have=false
  for m in c.map_meshes:
   if m.mesh==null or m.mesh.get_surface_count()==0: continue
   var b=m.mesh.get_aabb()
   if not have: a=b; have=true
   else: a=a.merge(b)
  var inside=have and a.grow(2.0).has_point(c.camera.global_position)
  var ground=c.ground_u_at(c.movement.pos_u)
  if not inside or absf(ground)>200.0:
   bad.append(file+" inside="+str(inside)+" ground="+str(ground)+" camy="+str(c.camera.global_position.y))
  root.remove_child(c); c.free()
 print("TOTAL",files.size(),"BAD",bad.size())
 for b in bad.slice(0, 25): print(b)
 quit()
