extends RefCounted

const R=preload("res://scripts/rules.gd")
const Landscape=preload("res://scripts/landscape.gd")

const WOOD_LOAD=12
const ORE_LOAD=25
const WOOD_SECONDS=3.0
const ORE_SECONDS=6.0
const TREE_STOCK=48
const MINE_LIMIT=2
const MAX_WORKERS=6
const WORKER_WOOD=35
const WORKER_TIME=9.0
const RESERVE_WOOD=45
const RESERVE_AFTER=75.0

var game
var trees:Array=[]
var tree_mesh:Mesh
var wood_labels:Array=[]
var rng=RandomNumberGenerator.new()

func reset(new_game)->void:
 game=new_game
 trees=[]
 wood_labels=[]
 rng.seed=84517
 if tree_mesh==null:tree_mesh=Landscape.new().pine_foliage()
 # These harvestable pines are separate from decorative woodland.
 for side in range(2):
  var center=R.WOOD[side]
  var towards=-1.0 if side==0 else 1.0
  var candidates:Array=[]
  for x in range(-23,24,3):
   for z in range(-22,23,3):
    var p=center+Vector2(x,z)
    var d=p.distance_to(center)
    if d<6.2 or d>21.0 or R.road_distance(p)<4.0:continue
    if towards*x<2.1:continue
    if p.distance_to(R.HQ[side])<15.2 or absf(p.x)>156 or absf(p.y)>136 or R.wet(p):continue
    candidates.append(p)
  candidates.sort_custom(func(a,b):return a.distance_squared_to(center)<b.distance_squared_to(center))
  for i in range(mini(12,candidates.size())):add_tree(candidates[i],side)
  var l=game.label_at(game.dynamic,"Лесопилка",R.world(center,4.2),24,R.tint(side).lightened(.35))
  wood_labels.append(l)

func add_tree(p:Vector2,grove:int)->Dictionary:
 var n=Node3D.new()
 game.dynamic.add_child(n)
 n.position=R.world(p)
 n.rotation.y=rng.randf()*TAU
 var scale=rng.randf_range(.73,1.08)
 var wood=Color("#73583a")
 var model=Node3D.new()
 n.add_child(model)
 model.scale=Vector3.ONE*scale
 var trunk=game.art.pillar(model,Vector3(0,2.1,0),.26,.105,4.25,wood,7)
 game.art.skin(trunk,wood,1)
 var hue=Color("#4e6240").lightened(rng.randf_range(-.09,.12))
 var foliage=game.art.instance(model,tree_mesh,Vector3.ZERO,hue)
 game.art.skin(foliage,hue,0)
 var st=Node3D.new()
 n.add_child(st)
 game.art.pillar(st,Vector3(0,.29,0),.36,.28,.59,wood,8)
 game.art.pillar(st,Vector3(0,.59,0),.259,.245,.023,Color("#cba171"),8)
 for x in [-.27,.21]:game.art.box(st,Vector3(x,.088,-.22),Vector3(.32,.08,.105),Color("#8c6846"),float(x)*5)
 st.hide()
 var ring=game.art.plate(n,Vector3(0,.09,0),.72,.085,Color("#d0b985"))
 ring.hide()
 var tree={"id":trees.size(),"p":p,"district":grove,"stock":TREE_STOCK,"node":n,"live":model,"stump":st,"leaf":foliage,"highlight":ring,"shown":false}
 trees.append(tree)
 return tree

func nearby_tree(p:Vector2,rad:float=4.25)->Dictionary:
 var best={}
 for t in trees:
  var d=p.distance_to(t.p)
  if t.stock>0 and d<rad:
   rad=d;best=t
 return best

func screen_tree(sp:Vector2,ground:Vector2)->Dictionary:
 if not nearby_tree(ground,1.6).is_empty():return nearby_tree(ground,1.6)
 var best={}
 var dist=24.0
 for t in trees:
  if t.stock<=0:continue
  var base=game.camera.unproject_position(R.world(t.p,.45))
  var top=game.camera.unproject_position(R.world(t.p,4.8))
  var d=sp.distance_to(Geometry2D.get_closest_point_to_segment(sp,base,top))
  if d<dist and t.p.distance_to(ground)<7:
   best=t;dist=d
 return best if not best.is_empty() else nearby_tree(ground,3.3)

func show_hover(tree:Dictionary)->void:
 var id=tree.get("id",-1)
 for t in trees:
  var show=t.id==id and t.stock>0
  if t.shown!=show:
   t.shown=show
   t.highlight.visible=show

func store_position(team:int,cargo_kind:String)->Variant:
 if cargo_kind=="wood":return R.WOOD[team]+Vector2(2.7,3.5)
 for b in game.buildings:
  if b.hp>0 and b.team==team and b.kind=="hq":
   var s=R.SITES.hq.size
   return b.p+Vector2((-1 if team==1 else 1)*(s.x/2+2.35),1.3)
 return null

func mine_workers(side:int,except:int=-1)->int:
 var n=0
 for u in game.units:
  if u.id!=except and u.hp>0 and u.team==side and u.job=="resource" and u.resource_kind=="ore":n+=1
 return n

func capacity(side:int)->int:
 var n=0
 for u in game.units:
  if u.hp>0 and u.team==side and u.kind=="worker":n+=1
 for b in game.buildings:
  if b.hp>0 and b.team==side and b.recruit>0 and b.recruit_kind=="worker":n+=1
 return n

func start(u:Dictionary,kind:String,tree:Dictionary={})->String:
 if u.kind!="worker" or u.hp<=0 or u.team<0 or u.team>1:return "Нужен рабочий"
 if kind=="ore":
  if game.points[0].owner!=u.team:return "Сначала захвати шахту"
  if mine_workers(u.team,u.id)>=MINE_LIMIT:return "У шахты заняты оба места"
 if kind=="wood":
  if tree.is_empty():tree=find_tree(u,R.WOOD[u.team],-1)
  if tree.is_empty():return "Рядом нет доступных деревьев"
 var old=u.resource_kind
 game.apply_order(u,"resource",u.p)
 u.queue.clear()
 u.resource_kind=kind
 u.resource_anchor=tree.p if kind=="wood" else R.CONTROL[0]
 u.resource_district=tree.district if kind=="wood" else -1
 u.resource_tree=tree.id if kind=="wood" else -1
 u.resource_progress=0.0
 if u.cargo>0:
  if not to_store(u):return "Нет доступного склада"
 else:
  to_source(u)
 return "" if u.job=="resource" else ("Задание недоступно" if old!=kind else "Нет пути к ресурсу")

func find_tree(u:Dictionary,anchor:Vector2,district:int)->Dictionary:
 var best={}
 var cost=INF
 for t in trees:
  if t.stock<=0 or (district>=0 and t.district!=district):continue
  if district<0 and anchor.distance_to(t.p)>32.0:continue
  var pending=0
  for other in game.units:
   if other.id!=u.id and other.hp>0 and other.job=="resource" and other.resource_kind=="wood" and other.resource_tree==t.id:pending+=1
  var d=t.p.distance_to(anchor)+u.p.distance_to(t.p)*.30+pending*15.0
  if d<cost:cost=d;best=t
 return best

func to_point(u:Dictionary,p:Vector2,phase:String)->bool:
 u.resource_phase=phase
 u.resource_progress=0.0
 u.dest=Vector2(game.nearest_open(p))*2.0
 u.path=game.get_route(u.p,u.dest)
 var reachable=not u.path.is_empty() or u.p.distance_to(u.dest)<2.7
 if not reachable:
  stop(u)
  u.job="idle"
  if u.team==game.player:game.say("Рабочий не может добраться до назначения.")
 return reachable

func to_source(u:Dictionary)->void:
 match u.resource_kind:
  "wood":
   var t={}
   if u.resource_tree>=0 and u.resource_tree<trees.size():t=trees[u.resource_tree]
   if t.is_empty() or t.stock<=0:t=find_tree(u,u.resource_anchor,u.resource_district)
   if t.is_empty():
    stop(u);u.job="idle"
    if u.team==game.player:game.say("Доступный лес вырублен. Выбери другой участок.")
    return
   u.resource_tree=t.id
   var away=(u.p-t.p).normalized()
   if away.length_squared()<.1:away=Vector2(0,1)
   to_point(u,t.p+away*1.35,"to_source")
  "ore":
   if game.points[0].owner!=u.team:
    stop(u);u.job="idle"
    return
   var sign_z=1.0 if u.team==0 else -1.0
   to_point(u,R.CONTROL[0]+Vector2((u.id%3-1)*1.8,sign_z*5.7),"to_source")
  _:
   stop(u);u.job="idle"

func to_store(u:Dictionary)->bool:
 var site=store_position(u.team,u.cargo_kind)
 if site==null:
  stop(u);u.job="idle"
  return false
 return to_point(u,site,"to_store")

func return_cargo(u:Dictionary)->bool:
 if u.kind!="worker" or u.hp<=0 or u.cargo<=0:return false
 game.apply_order(u,"resource",u.p)
 u.queue.clear()
 u.resource_kind=""
 u.resource_tree=-1
 return to_store(u)

func stop(u:Dictionary)->void:
 u.resource_kind=""
 u.resource_phase=""
 u.resource_tree=-1
 u.resource_district=-1
 u.resource_progress=0.0
 u.model.rotation.z=0

func before_motion(u:Dictionary)->void:
 if u.job!="resource" or u.resource_kind!="ore" or game.points[0].owner==u.team:return
 u.resource_kind=""
 if u.cargo>0:
  if u.resource_phase!="to_store":to_store(u)
 else:
  stop(u);u.job="idle";u.path=PackedVector2Array()

func tick(u:Dictionary,dt:float)->void:
 if u.job!="resource":return
 before_motion(u)
 if u.job!="resource":return
 match u.resource_phase:
  "to_store":
   var store=store_position(u.team,u.cargo_kind)
   if store==null or u.p.distance_to(store)>4.4:
    stop(u);u.job="idle";return
   if u.cargo>0:
    game.give(u.team,Vector2i(u.cargo,0) if u.cargo_kind=="wood" else Vector2i(0,u.cargo))
    u.cargo=0
    u.cargo_kind=""
    if u.cargo_visual!=null:u.cargo_visual.hide()
   to_source(u)
  "to_source","gather":
   u.resource_phase="gather"
   var is_wood=u.resource_kind=="wood"
   var t={}
   if is_wood:
    if u.resource_tree>=0 and u.resource_tree<trees.size():t=trees[u.resource_tree]
    if t.is_empty() or t.stock<=0:to_source(u);return
    if u.p.distance_to(t.p)>3.8:stop(u);u.job="idle";return
   elif u.p.distance_to(R.CONTROL[0])>8.5:
    stop(u);u.job="idle";return
   u.resource_progress+=dt
   u.model.rotation.z=sin(game.elapsed*9.0+u.id)*.16
   if is_wood:
    game.face(u,t.p-u.p)
    t.live.rotation.z=sin(game.elapsed*19.0)*.021
   if u.resource_progress<(WOOD_SECONDS if is_wood else ORE_SECONDS):return
   if is_wood:
    u.cargo=mini(WOOD_LOAD,t.stock)
    u.cargo_kind="wood"
    t.stock-=u.cargo
    if t.stock<=0:
     t.live.hide()
     t.stump.show()
     t.highlight.hide()
    else:t.live.rotation.z=0
   else:
    u.cargo=ORE_LOAD
    u.cargo_kind="ore"
   if u.cargo_visual!=null:
    u.cargo_visual.material_override=game.art.mat(Color("#a37851") if is_wood else Color("#81868a"))
    u.cargo_visual.show()
   u.model.rotation.z=0
   to_store(u)
  _:
   stop(u);u.job="idle"

func task(u:Dictionary)->String:
 if u.job=="build":return "стройка"
 if u.job!="resource":return "в пути" if not u.path.is_empty() else "без задачи"
 match u.resource_phase:
  "to_source":return "к дереву" if u.resource_kind=="wood" else "к шахте"
  "gather":return "рубит лес" if u.resource_kind=="wood" else "добывает руду"
  "to_store":return "несёт %d %s" %[u.cargo,"дерева" if u.cargo_kind=="wood" else "железа"]
 return "без задачи"
