extends Control
var game
func _draw()->void:
 if is_instance_valid(game) and game.dragging and game.mouse_start.distance_to(game.mouse_now)>6:
  var rect=Rect2(game.mouse_start,game.mouse_now-game.mouse_start).abs()
  draw_rect(rect,Color("#88b5d633"))
  draw_rect(rect,Color("#9cc8e7"),false,2.0)
