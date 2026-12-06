extends RefCounted

const HQ = [Vector2(-105,90),Vector2(105,-95)]
const WOOD = [Vector2(-70,65),Vector2(112,-55)]
const CONTROL = [Vector2(0,-25),Vector2(30,0),Vector2(-65,-45)]
const POINT_NAMES = ["Шахта", "Главный мост", "Лесной дозор"]
const CAMPS = [Vector2(-60,-4),Vector2(70,70)]
const COLORS = [Color("#6ea1cb"),Color("#c87842"),Color("#b09a6a"),Color("#d0c29e")]
const NAMES = ["Люди","Орки","Одичалые"]
const SITES = {
 "tower":{"cost":Vector2i(80,20),"seconds":12.0,"size":Vector2(4,4),"title":"Вышка","hp":120.0},
 "barracks":{"cost":Vector2i(100,30),"seconds":20.0,"size":Vector2(8,6),"title":"Казарма","hp":220.0},
 "hq":{"cost":Vector2i.ZERO,"seconds":0.0,"size":Vector2(13,10),"title":"Штаб","hp":480.0}
}
const ROADS = [
 [Vector2(-105,90),Vector2(-70,65),Vector2(-22,53),Vector2(-14,17),Vector2(0,-25)],
 [Vector2(0,-25),Vector2(13,-7),Vector2(30,0),Vector2(59,-14),Vector2(79,-47),Vector2(105,-95)],
 [Vector2(105,-95),Vector2(67,-87),Vector2(30,-85),Vector2(-18,-68),Vector2(-65,-45),Vector2(-35,-37),Vector2(0,-25)],
 [Vector2(-105,90),Vector2(-44,99),Vector2(30,85),Vector2(59,91),Vector2(90,53),Vector2(79,-47)],
 [Vector2(-105,90),Vector2(-87,43),Vector2(-63,13),Vector2(-41,-11),Vector2(0,-25)],
 [Vector2(105,-95),Vector2(112,-55),Vector2(79,-47)]
]
const GROVES = [
 Vector3(-124,-71,40),Vector3(-55,-7,31),Vector3(-105,27,40),Vector3(-55,112,32),
 Vector3(75,75,34),Vector3(95,16,34),Vector3(53,-105,24),Vector3(142,-71,19),Vector3(-35,-104,27)
]
static func river_x(z:float)->float:
 return 30.0 + 2.7*sin(PI*z/85.0)+1.2*sin(TAU*z/85.0)

static func wet(p:Vector2)->bool:
 return absf(p.x-river_x(p.y))<6.0

static func crossing(p:Vector2)->bool:
 return absf(p.y)<3.05 or absf(p.y+85.0)<4.4 or absf(p.y-85.0)<3.2

static func road_distance(p:Vector2)->float:
 var best = INF
 for route in ROADS:
  for i in range(1,route.size()):
   best = minf(best,p.distance_to(Geometry2D.get_closest_point_to_segment(p,route[i-1],route[i])))
 return best

static func world(p:Vector2,h:float=0.0)->Vector3:
 return Vector3(p.x,h,p.y)

static func tint(team:int)->Color:
 return COLORS[team if team>=0 else 3]
