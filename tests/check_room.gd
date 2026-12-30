extends SceneTree
func _initialize():run.call_deferred()
func run():
 var room=load("res://tests/cross_room.tscn").instantiate()
 root.add_child(room)
 for sz in [Vector2i(1152,648),Vector2i(500,920)]:
  root.size=sz
  root.content_scale_size=sz
  for i in [1,1,1,2,2,2,0,4,4,6,7,6,7,8,9,10,5,3,5,3,5,3,5,3,5,3,5,3,5]:
   room.select(i)
   for n in 14:room._process(.04)
  await process_frame
  print("room ",sz," grid ",room.grid.get_rect()," eye ",room.camera.position," ",room.info.text)
 room.free()
 quit()
