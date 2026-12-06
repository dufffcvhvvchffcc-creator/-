extends Control
const R=preload("res://scripts/rules.gd")
var game

func uv(p:Vector2)->Vector2:
 return Vector2((p.x+160.0)/320.0,(p.y+140.0)/280.0)*size

func _draw()->void:
 if not is_instance_valid(game):return
 draw_rect(Rect2(Vector2.ZERO,size),Color("#293d32"))
 for p in R.GROVES:
  draw_circle(uv(Vector2(p.x,p.y)),p.z*size.x/320.0,Color("#344b36"))
 for route in R.ROADS:
  for i in range(1,route.size()):draw_line(uv(route[i-1]),uv(route[i]),Color("#827660"),1.25,true)
 var riv=PackedVector2Array()
 for z in range(-140,141,7):riv.append(uv(Vector2(R.river_x(z),z)))
 draw_polyline(riv,Color("#5e8388"),6.0,true)
 for z in [-85.0,0.0,85.0]:
  draw_line(uv(Vector2(24,z)),uv(Vector2(36,z)),Color("#c1ab82"),2.8,true)
 for b in game.buildings:
  if b.hp<=0 or (b.kind!="hq" and b.team!=game.player and not game.surveyed(b.p)):continue
  draw_rect(Rect2(uv(b.p)-Vector2(3,3),Vector2(6,6)),R.tint(b.team))
 for c in game.points:
  draw_circle(uv(c.p),4.3,R.tint(c.owner) if not c.contested else Color("#ffcf83"))
 for u in game.units:
  if u.hp>0 and (u.team==game.player or u.node.visible):
   draw_circle(uv(u.p),2.1,R.tint(u.team))
 var ms=Vector2(game.zoom_level/320.0,game.zoom_level*0.68/280.0)*size
 draw_rect(Rect2(uv(game.focus)-ms/2,ms),Color("#e4d7b4"),false,1.3,true)
 draw_rect(Rect2(Vector2.ZERO,size),Color("#687261"),false,1)

func _gui_input(e:InputEvent)->void:
 if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and game.running and not game.paused:
  game.focus=Vector2(e.position.x/size.x*320-160,e.position.y/size.y*280-140)
  game.pan(Vector2.ZERO)
  queue_redraw()
  accept_event()
