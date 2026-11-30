extends SceneTree
func _init():
 var w=VoxelWorldStore.new(); w.bounds_min=Vector3i(-128,-8,-128); w.bounds_max=Vector3i(128,512,128)
 print("before load")
 var r=VoxelMapLoader.load_map("res://assets/maps/pilot_atlas_buildings.vmap",w)
 print("after load ",r,"has=",w.has_palette,"palette=",w.palette.size())
 var tex=PaletteAtlas.get_atlas(w.palette)
 print("atlas ",tex.get_size())
 quit()
