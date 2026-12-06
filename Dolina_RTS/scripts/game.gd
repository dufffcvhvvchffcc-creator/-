extends Node3D
const R=preload("res://scripts/rules.gd")
const Art=preload("res://scripts/art.gd")
const Screen=preload("res://scripts/screen.gd")
const Economy=preload("res://scripts/economy.gd")
var art=Art.new()
var economy=Economy.new()
var ui
var scenery:Node3D
var dynamic:Node3D
var camera:Camera3D
var focus=Vector2(-105,90)
var zoom_level=59.0
var player=0
var units:Array=[]
var buildings:Array=[]
var points:Array=[]
var supplies=[Vector2i(80,0),Vector2i(80,0)]
var earned=[Vector2i.ZERO,Vector2i.ZERO]
var captures=[0,0]
var losses=[0,0]
var hold=[0.0,0.0]
var levy_used=[false,false]
var next_id=0
var nav=AStarGrid2D.new()
var selected:Array=[]
var selected_building={}
var groups=[[],[],[]]
var elapsed=0.0
var econ_clock=0.0
var ai_clock=0.0
var label_clock=0.0
var visibility_clock=0.0
var fight_flash=0.0
var running=false
var finished=false
var paused=false
var winner=-1
var notice=""
var notice_age=0.0
var mouse_start=Vector2.ZERO
var mouse_now=Vector2.ZERO
var dragging=false
var panning=false
var build_kind=""
var build_angle=0
var attack_mode=false
var ghost:MeshInstance3D
var marker:MeshInstance3D
var marker_age=0.0
var ai_enabled=true

func _ready()->void:
 scenery=Node3D.new()
 scenery.name="Долина"
 add_child(scenery)
 art.world_art(scenery)
 camera=Camera3D.new()
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 camera.keep_aspect=Camera3D.KEEP_WIDTH
 camera.far=400
 add_child(camera)
 camera.current=true
 ui=Screen.new()
 ui.game=self
 add_child(ui)
 start(0)
 running=false
 focus=Vector2(-72,66)
 zoom_level=82
 update_camera()
 ui.show_menu()
 var args=OS.get_cmdline_user_args()
 if "--preview" in args or "--capture" in args: start(0)
 if "--capture" in args:
  await get_tree().create_timer(1.0).timeout
  var i=args.find("--capture")
  if i+1<args.size():
   var image=get_viewport().get_texture().get_image()
   if image: image.save_png(args[i+1])
  get_tree().quit()

func start(side:int)->void:
 if is_instance_valid(dynamic):
  remove_child(dynamic)
  dynamic.queue_free()
 dynamic=Node3D.new()
 add_child(dynamic)
 player=side
 units=[]; buildings=[]; points=[]; selected=[];selected_building={};groups=[[],[],[]]
 supplies=[Vector2i(80,0),Vector2i(80,0)]; earned=[Vector2i.ZERO,Vector2i.ZERO]
 captures=[0,0];losses=[0,0];hold=[0.0,0.0];levy_used=[false,false]
 next_id=0;elapsed=0.0;econ_clock=0.0;ai_clock=0.0;visibility_clock=0.0
 running=true;finished=false;paused=false;winner=-1;dragging=false;panning=false;attack_mode=false;build_kind=""
 marker_age=0
 ghost=art.box(dynamic,Vector3.ZERO,Vector3(1,1,1),Color("#77c99566"))
 ghost.hide()
 marker=art.plate(dynamic,Vector3.ZERO,1.3,0.20,Color("#d7c58c"))
 marker.hide()
 for i in range(2):
  create_building(i,"hq",R.HQ[i],0,true)
  var dir=1.0 if i==0 else -1.0
  for k in range(2):
   spawn_unit(i,"worker",R.HQ[i]+Vector2(dir*(8.4+k*2.15),1.2+float(k)*2.5))
   spawn_unit(i,"scout",R.HQ[i]+Vector2(dir*(7.6+float(k)*2.15),-5.8-float(k)*1.1))
 for c in range(R.CAMPS.size()):
  for n in range(3 if c==0 else 2):
   var u=spawn_unit(2,"feral",R.CAMPS[c]+Vector2(2.2*n-1.6,-2.8+n*1.6))
   u.camp=c
 for i in range(3): create_point(i)
 rebuild_nav()
 economy.reset(self)
 focus=R.HQ[side].lerp(R.WOOD[side],0.25)
 zoom_level=59
 update_camera()
 ui.hovered_tree={}
 ui.close_overlay()
 say("Выдели рабочего: ПКМ по дереву или лесопилке начинает рубку.")
 ui.refresh()

func spawn_unit(team:int,kind:String,p:Vector2,squad:int=-1)->Dictionary:
 next_id+=1
 var n=Node3D.new()
 dynamic.add_child(n)
 n.position=R.world(p)
 var model=art.unit(n,kind,team)
 var cargo_visual=null
 if kind=="worker":
  cargo_visual=art.box(model,Vector3(0,1.03,0.31),Vector3(.54,.42,.29),Color("#99704a"))
  cargo_visual.hide()
 var ring=art.plate(n,Vector3(0,0.13,0),0.73,0.11,R.tint(team).lightened(0.25))
 ring.hide()
 var hp=65.0 if team==0 else (70.0 if team==1 else 50.0)
 if kind=="worker":hp=38.0
 if kind=="scout":hp=46.0
 var l=label_at(n,"",Vector3(0,2.4,0),23,R.tint(team).lightened(0.32))
 l.hide()
 var u={"id":next_id,"team":team,"kind":kind,"p":p,"node":n,"model":model,"ring":ring,"label":l,"hp":hp,"max_hp":hp,"squad":squad,"path":PackedVector2Array(),"job":"idle","target":-1,"dest":p,"stock":0.0,"cd":0.0,"repath":0.0,"queue":[],"camp":-1,"last_seen":0.0,"lost_sight":0.0,"home":p,"march":0.0,"cargo":0,"cargo_kind":"","cargo_visual":cargo_visual,"resource_kind":"","resource_phase":"","resource_anchor":p,"resource_district":-1,"resource_tree":-1,"resource_progress":0.0}
 units.append(u)
 return u

func label_at(parent:Node3D,value:String,pos:Vector3,fsize:int,col:Color)->Label3D:
 var l=Label3D.new()
 l.text=value
 l.font_size=fsize
 l.outline_size=8
 l.modulate=col
 l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 l.pixel_size=0.018
 l.no_depth_test=true
 l.position=pos
 parent.add_child(l)
 return l

func create_point(i:int)->void:
 var n=Node3D.new()
 dynamic.add_child(n)
 n.position=R.world(R.CONTROL[i])
 if i==0: art.mine(n)
 if i==2:
  for x in [-1.6,1.6]:
   for z in [-1.6,1.6]:
    art.box(n,Vector3(x,1.65,z),Vector3(0.25,3.3,0.25),Color("#634a32"))
  art.box(n,Vector3(0,3.2,0),Vector3(3.8,0.23,3.6),Color("#8d7455"))
  art.roof(n,Vector3(0,4.0,0),4.1,3.85,1.2,Color("#687369"))
 var r=art.plate(n,Vector3(0,0.25,0),8.0,0.19,R.tint(-1))
 var l=label_at(n,R.POINT_NAMES[i],Vector3(0,4.95,0),26,R.tint(-1))
 var fp=Vector3(5.5,0.0,3.2) if i!=1 else Vector3(3.05,0.20,-2.8)
 var f=art.flag(n,fp,-1,4.0)
 points.append({"i":i,"p":R.CONTROL[i],"node":n,"ring":r,"label":l,"flag":f,"flag_offset":fp,"owner":-1,"progress":0.0,"taking":-1,"contested":false})

func create_building(team:int,kind:String,p:Vector2,angle:int=0,done:bool=false)->Dictionary:
 next_id+=1
 var n=Node3D.new()
 dynamic.add_child(n)
 n.position=R.world(p)
 n.rotation.y=angle*PI/2
 var visual=Node3D.new()
 n.add_child(visual)
 art.building(visual,kind,team,not done)
 var hp=float(R.SITES[kind].hp)*(1.2 if team==0 else 1.0)
 var lb=label_at(n,"",Vector3(0,8.35 if kind=="tower" else 6.15,0),22,R.tint(team).lightened(0.28))
 var out={"id":next_id,"node":n,"visual":visual,"label":lb,"p":p,"kind":kind,"team":team,"angle":angle,"hp":hp,"max_hp":hp,"progress":float(R.SITES[kind].seconds) if done else 0.0,"done":done,"worker":-1,"recruit":0.0,"recruit_kind":"","cd":0.0,"blocked":false,"rally":null}
 buildings.append(out)
 return out

func rebuild_nav()->void:
 nav.region=Rect2i(-80,-70,161,141)
 nav.cell_size=Vector2(2,2)
 nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
 nav.update()
 for z in range(-70,71):
  for x in range(8,22):
   var p=Vector2(x*2,z*2)
   if R.wet(p) and not R.crossing(p): nav.set_point_solid(Vector2i(x,z),true)
 for b in buildings:
  if b.hp<=0:continue
  var sz=footprint(b.kind,b.angle)*0.50
  for x in range(floori((b.p.x-sz.x)/2),ceili((b.p.x+sz.x)/2)+1):
   for z in range(floori((b.p.y-sz.y)/2),ceili((b.p.y+sz.y)/2)+1):
    if nav.is_in_bounds(x,z) and absf(x*2-b.p.x)<sz.x+0.36 and absf(z*2-b.p.y)<sz.y+0.36:
     nav.set_point_solid(Vector2i(x,z),true)

func footprint(kind:String,angle:int)->Vector2:
 var sz=R.SITES[kind].size
 return Vector2(sz.y,sz.x) if angle%2 else sz

func nearest_open(p:Vector2)->Vector2i:
 var c=Vector2i(clampi(roundi(p.x/2),-79,79),clampi(roundi(p.y/2),-69,69))
 var best=c
 var best_d=INF
 for rad in range(5):
  for x in range(c.x-rad,c.x+rad+1):
   for y in range(c.y-rad,c.y+rad+1):
    if not nav.is_in_bounds(x,y) or nav.is_point_solid(Vector2i(x,y)):continue
    var d=p.distance_squared_to(Vector2(x*2,y*2))
    if d<best_d:best_d=d;best=Vector2i(x,y)
  if best_d<INF:return best
 return best

func get_route(a:Vector2,b:Vector2)->PackedVector2Array:
 var from=nearest_open(a)
 var to=nearest_open(b)
 if from==to:return PackedVector2Array()
 var route=nav.get_point_path(from,to)
 if not route.is_empty() and a.distance_to(route[0])<1.6:route.remove_at(0)
 return route

func order(u:Dictionary, action:String,p:Vector2,target:int=-1,append:bool=false)->void:
 if u.hp<=0:return
 if append and (not u.path.is_empty() or u.job!="idle"):
  if u.queue.size()<5: u.queue.append({"job":action,"p":p,"target":target})
  return
 u.queue.clear()
 apply_order(u,action,p,target)

func apply_order(u:Dictionary,action:String,p:Vector2,target:int=-1)->void:
 if u.job=="resource" and action!="resource":economy.stop(u)
 if u.job=="build" and u.target!=target:
  var former=find_building(u.target)
  if not former.is_empty() and former.worker==u.id:former.worker=-1
 u.job=action
 u.target=target
 u.dest=p
 u.path=get_route(u.p,p) if action not in ["idle","hold"] else PackedVector2Array()
 u.stock=0.0
 u.repath=0.0

func find_unit(id:int)->Dictionary:
 for u in units:
  if u.id==id and u.hp>0:return u
 return {}

func find_building(id:int)->Dictionary:
 for b in buildings:
  if b.id==id and b.hp>0:return b
 return {}

func find_target(id:int)->Dictionary:
 var t=find_unit(id)
 return find_building(id) if t.is_empty() else t

func _physics_process(dt:float)->void:
 if not running or paused or finished:return
 simulate(dt)

func simulate(dt:float)->void:
 if finished:return
 elapsed+=dt
 econ_clock+=dt
 ai_clock+=dt
 visibility_clock+=dt
 label_clock+=dt
 for u in units.duplicate():
  if u.hp>0:update_unit(u,dt)
 for b in buildings.duplicate():
  if b.hp>0:update_building(b,dt)
 for c in points:
  resolve_point(c,dt)
 check_victory(dt)
 if ai_enabled and not finished and ai_clock>3.0:
  ai_clock=0
  step_ai(1-player)
 if visibility_clock>0.26:
  visibility_clock=0
  update_visibility()
 if label_clock>0.15:
  label_clock=0
  update_labels()
  if is_instance_valid(ui):ui.refresh()

func update_unit(u:Dictionary,dt:float)->void:
 if u.kind=="worker":economy.before_motion(u)
 u.cd=maxf(0,u.cd-dt)
 u.repath-=dt
 if u.kind=="feral":
  var p=R.CAMPS[u.camp]
  var close_enemy=closest_enemy(u.team,u.p,14.0,true)
  if not close_enemy.is_empty():u.lost_sight=0.0
  elif u.job=="attack":u.lost_sight+=dt
  if u.p.distance_to(p)>29 or u.lost_sight>5.0:
   apply_order(u,"return",u.home)
   u.lost_sight=0.0
  elif not close_enemy.is_empty() and u.job not in ["attack","return"] and u.p.distance_to(p)<21:
   apply_order(u,"attack",close_enemy.p,close_enemy.id)
 var combat_target={}
 if u.job=="attack":combat_target=find_target(u.target)
 elif u.kind not in ["worker","scout"] and u.job in ["idle","hold","attack_move"]:
  combat_target=closest_enemy(u.team,u.p,7.0 if u.job!="hold" else 3.4,false)
 if not combat_target.is_empty():
  var reach=1.95 if combat_target.has("kind") and combat_target.kind in ["hq","tower","barracks"] else 2.45
  if combat_target.has("done"):reach+=maxf(R.SITES[combat_target.kind].size.x,R.SITES[combat_target.kind].size.y)*0.50
  if u.p.distance_to(combat_target.p)<=reach and clear_line(u.p,combat_target.p):
   face(u,combat_target.p-u.p)
   if u.cd<=0:
    u.cd=1.0 if u.team==0 else 1.1
    damage(combat_target,7.0 if u.kind=="scout" else (12.0 if u.kind=="feral" else 14.0),u.team)
    u.model.scale=Vector3(1.18,0.91,1.18)
   return
  elif u.repath<=0 and u.job in ["attack","attack_move","idle"]:
   u.path=get_route(u.p,combat_target.p)
   u.repath=0.74
 elif u.job=="attack":
  apply_order(u,"move",u.dest)
 if not u.path.is_empty():
  var next=u.path[0]
  var speed=3.55 if u.kind=="worker" else (4.55 if u.kind=="scout" else 3.7)
  if R.wet(u.p) and absf(u.p.y)>6:speed*=0.73
  var delta=next-u.p
  if delta.length()<=maxf(0.17,speed*dt):
   u.p=next
   u.path.remove_at(0)
  else: u.p+=delta.normalized()*speed*dt
  face(u,delta)
  u.march+=dt*12.0
  u.model.position.y=absf(sin(u.march))*0.13
  u.model.scale=u.model.scale.lerp(Vector3.ONE,minf(1,dt*10))
  u.node.position=R.world(u.p,0.18 if absf(u.p.x-30)<7 and absf(u.p.y)<3 else 0.02)
  return
 u.model.position.y=0.0
 u.model.scale=u.model.scale.lerp(Vector3.ONE,minf(1,dt*10))
 if u.job=="resource":
  economy.tick(u,dt)
  if u.job=="resource":return
 else: u.model.rotation.z=0.0
 if u.job in ["move","attack_move","return"]:
  u.job="idle"
 if u.job=="idle" and not u.queue.is_empty():
  var q=u.queue.pop_front()
  apply_order(u,q.job,q.p,q.target)

func face(u:Dictionary,d:Vector2)->void:
 if d.length_squared()>0.01:u.model.rotation.y=atan2(-d.x,-d.y)

func clear_line(a:Vector2,b:Vector2)->bool:
 for i in range(1,7):
  var p=a.lerp(b,float(i)/7)
  if R.wet(p) and not R.crossing(p):return false
 return true

func closest_enemy(team:int,p:Vector2,reach:float,just_units:bool)->Dictionary:
 var best={}
 var dist=reach
 for u in units:
  if u.team==team or u.hp<=0:continue
  var d=p.distance_to(u.p)
  if d<dist and clear_line(p,u.p):
   best=u;dist=d
 if not just_units and team!=2:
  for b in buildings:
   if b.team==team or b.hp<=0:continue
   var d=p.distance_to(b.p)
   if d<dist and clear_line(p,b.p):best=b;dist=d
 return best

func damage(target:Dictionary,amount:float,source:int=-1)->void:
 if target.hp<=0:return
 target.hp=maxf(0,target.hp-amount)
 if target.hp>0:return
 target.node.hide()
 if target.has("squad"):
  if target.team<2:
   losses[target.team]+=1
  elif source>=0 and source<2:
   var other=false
   for u in units:
    if u.hp>0 and u.team==2 and u.camp==target.camp:other=true
   if not other:
    give(source,Vector2i(25,0) if target.camp==0 else Vector2i(0,15))
    if source==player:say("Лагерь одичалых зачищен. Ресурсы получены.")
 else:rebuild_nav()

func give(side:int,amount:Vector2i)->void:
 supplies[side]+=amount
 earned[side]+=amount

func pay(side:int,cost:Vector2i)->bool:
 if supplies[side].x<cost.x or supplies[side].y<cost.y:return false
 supplies[side]-=cost
 return true

func assign_wood(u:Dictionary)->bool:
 return economy.start(u,"wood").is_empty()

func resolve_point(c:Dictionary,dt:float)->void:
 var seen=[false,false]
 for u in units:
  if u.team<2 and u.hp>0 and u.kind!="worker" and u.p.distance_to(c.p)<7.8:seen[u.team]=true
 c.contested=seen[0] and seen[1]
 if c.contested:return
 var actor=0 if seen[0] else (1 if seen[1] else -1)
 if actor<0 or actor==c.owner:
  c.progress=0.0;c.taking=-1
  return
 if c.taking!=actor:c.taking=actor;c.progress=0.0
 c.progress+=dt
 if c.progress >= (5.0 if c.owner<0 else 8.0):
  c.owner=actor;c.progress=0.0;c.taking=-1
  captures[actor]+=1
  c.ring.material_override=art.mat(R.tint(actor),true)
  c.flag.queue_free()
  c.flag=art.flag(c.node,c.flag_offset,actor,4)
  if c.i==0:
   for u in units:
    if u.kind=="worker" and u.hp>0:economy.before_motion(u)
  if actor==player:say("Захвачено: "+R.POINT_NAMES[c.i])
  else:say("Противник занял: "+R.POINT_NAMES[c.i])

func can_build(side:int,kind:String,p:Vector2,angle:int)->String:
 var sz=footprint(kind,angle)
 if absf(p.x)>152 or absf(p.y)>132:return "Граница долины"
 var home=p.distance_to(R.HQ[side])<=30.0
 var front=kind=="tower" and points[0].owner==side and p.distance_to(points[0].p)<=16.0 and p.distance_to(points[0].p)>6.3
 if not home and not front:return "Строй в пределах базы или у своей шахты"
 if R.wet(p) or absf(p.x-R.river_x(p.y))<6.4+sz.x*0.50:return "Слишком близко к воде"
 if R.road_distance(p)<2.0+minf(sz.x,sz.y)*0.50:return "Нельзя перекрыть дорогу"
 for site in R.WOOD+R.CONTROL:
  if p.distance_to(site)<minf(sz.x,sz.y)*0.5+3.0:return "Оставь проход к объекту"
 for tree in economy.trees:
  if tree.stock>0 and absf(p.x-tree.p.x)<sz.x*.5+.5 and absf(p.y-tree.p.y)<sz.y*.5+.5:
   return "Место занято деревом"
 for b in buildings:
  if b.hp<=0:continue
  if front and b.team==side and b.kind=="tower" and b.p.distance_to(points[0].p)<=16.0:return "У шахты уже есть вышка"
  var o=footprint(b.kind,b.angle)
  if absf(b.p.x-p.x)<(sz.x+o.x)*0.5+1.6 and absf(b.p.y-p.y)<(sz.y+o.y)*0.5+1.6:return "Место занято"
 var cost=R.SITES[kind].cost
 if supplies[side].x<cost.x or supplies[side].y<cost.y:return "Недостаточно ресурсов"
 return ""

func place(side:int,kind:String,p:Vector2,angle:int,u:Dictionary)->Dictionary:
 if u.is_empty() or u.hp<=0 or u.team!=side or u.kind!="worker" or not can_build(side,kind,p,angle).is_empty():return {}
 if not pay(side,R.SITES[kind].cost):return {}
 var b=create_building(side,kind,p,angle)
 rebuild_nav()
 assign_builder(u,b)
 return b

func assign_builder(u:Dictionary,b:Dictionary)->void:
 var goal=Vector2(nearest_open(b.p+Vector2(0,footprint(b.kind,b.angle).y*0.5+1.3)))*2
 order(u,"build",goal,b.id)
 b.worker=u.id

func cancel_structure(b:Dictionary)->bool:
 if b.done or b.progress>0.0:return false
 var u=find_unit(b.worker)
 if not u.is_empty() and u.target==b.id:apply_order(u,"idle",u.p)
 supplies[b.team]+=R.SITES[b.kind].cost
 b.hp=0.0;b.node.hide()
 rebuild_nav()
 return true

func update_building(b:Dictionary,dt:float)->void:
 if not b.done:
  var u=find_unit(b.worker)
  if not u.is_empty() and u.job=="build" and u.target==b.id and u.p.distance_to(b.p)<maxf(footprint(b.kind,b.angle).x,footprint(b.kind,b.angle).y)*0.5+3.5:
   b.progress+=dt
   if b.progress>=float(R.SITES[b.kind].seconds):
    b.done=true
    b.visual.queue_free()
    b.visual=Node3D.new();b.node.add_child(b.visual)
    art.building(b.visual,b.kind,b.team)
    apply_order(u,"idle",u.p)
    if b.team==player:say(R.SITES[b.kind].title+" готова.")
  return
 if b.recruit>0:
  b.recruit=maxf(0,b.recruit-dt)
  if b.recruit<=0:finish_recruit(b)
 if b.kind=="tower":
  b.cd=maxf(0,b.cd-dt)
  if b.cd<=0:
   var t=closest_enemy(b.team,b.p,19.01,true)
   if not t.is_empty():
    b.cd=1.2
    damage(t,18,b.team)

func squad_count(side:int)->int:
 var active={}
 var pending=0
 for u in units:
  if u.team==side and u.squad>=0 and u.hp>0:active[u.squad]=true
 for b in buildings:
  if b.team==side and b.hp>0 and b.recruit>0 and b.recruit_kind!="worker":pending+=1
 return active.size()+pending

func train(b:Dictionary,levy:bool=false)->bool:
 if b.is_empty() or not b.done or b.hp<=0 or b.recruit>0 or squad_count(b.team)>=2:return false
 if levy:
  if b.kind!="hq" or levy_used[b.team] or elapsed<Economy.RESERVE_AFTER or points[0].owner==b.team:return false
  if not pay(b.team,Vector2i(Economy.RESERVE_WOOD,0)):return false
  levy_used[b.team]=true
 else:
  if b.kind!="barracks" or not pay(b.team,Vector2i(60,20)):return false
 b.recruit=12.0 if b.team==0 else 9.6
 b.recruit_kind="levy" if levy else "squad"
 return true

func train_worker(b:Dictionary)->bool:
 if b.is_empty() or b.kind!="hq" or not b.done or b.hp<=0 or b.recruit>0 or economy.capacity(b.team)>=Economy.MAX_WORKERS:return false
 if not pay(b.team,Vector2i(Economy.WORKER_WOOD,0)):return false
 b.recruit=Economy.WORKER_TIME
 b.recruit_kind="worker"
 return true

func finish_recruit(b:Dictionary)->void:
 if b.recruit_kind=="worker":
  var p=b.p+Vector2(8.7 if b.team==0 else -8.7,3.0)
  var w=spawn_unit(b.team,"worker",Vector2(nearest_open(p))*2)
  if b.rally!=null:order(w,"move",b.rally)
  if b.team==player:say("Рабочий готов.")
  return
 next_id+=1
 var group_id=next_id
 for i in range(2 if b.recruit_kind=="levy" else 3):
  var p=b.p+Vector2(-3.2+i*3.1,footprint(b.kind,b.angle).y*0.5+3.1)
  var u=spawn_unit(b.team,"fighter",Vector2(nearest_open(p))*2,group_id)
  if b.recruit_kind=="levy":u.hp=45;u.max_hp=45
  if b.rally!=null:order(u,"move",b.rally+Vector2((i-1)*1.5,0))
 if b.team==player:say("Отряд готов. Клик по бойцу выделяет весь отряд.")

func check_victory(dt:float)->void:
 var base_ok=[false,false]
 for b in buildings:
  if b.kind=="hq" and b.hp>0:base_ok[b.team]=true
 if not base_ok[0] or not base_ok[1]:
  conclude(-1 if not base_ok[0] and not base_ok[1] else (0 if base_ok[0] else 1),"Штаб")
  return
 for side in range(2):
  var owned=0
  var secure=0
  for c in points:
   if c.owner==side:
    owned+=1
    if not c.contested:secure+=1
  if owned<2:hold[side]=0.0
  elif secure>=2:hold[side]+=dt
  if hold[side]>=90.0:conclude(side,"Контроль долины")

func conclude(side:int,reason:String)->void:
 if finished:return
 finished=true;winner=side;dragging=false;build_kind="";ghost.hide()
 ui.show_result(reason)

func step_ai(side:int)->void:
 var workers:Array=[]
 var scouts:Array=[]
 var fighters:Array=[]
 var own_barracks={}
 var base={}
 var have_tower=false
 for b in buildings:
  if b.hp<=0 or b.team!=side:continue
  if b.kind=="barracks":own_barracks=b
  if b.kind=="hq":base=b
  if b.kind=="tower":have_tower=true
 for u in units:
  if u.hp<=0 or u.team!=side:continue
  match u.kind:
   "worker":workers.append(u)
   "scout":scouts.append(u)
   "fighter":fighters.append(u)
 var mine_available=points[0].owner==side
 var desired_miners=mini(Economy.MINE_LIMIT,maxi(0,workers.size()-1))
 if mine_available and economy.mine_workers(side)<desired_miners:
  for i in range(workers.size()-1,-1,-1):
   var w=workers[i]
   if w.job!="build" and w.resource_kind!="ore" and w.cargo==0:
    economy.start(w,"ore")
    break
 for w in workers:
  if w.job=="idle":
   if w.cargo>0:economy.return_cargo(w)
   else:assign_wood(w)
 if points[0].owner==side and not workers.is_empty():
  var bkind=""
  if side==0 and not have_tower and elapsed>=38:bkind="tower"
  elif own_barracks.is_empty():bkind="barracks"
  elif not have_tower and squad_count(side)>0:bkind="tower"
  if not bkind.is_empty():
   for off in [Vector2(-13,-12),Vector2(12,-13),Vector2(-15,8),Vector2(14,11),Vector2(0,17),Vector2(-8,-18)]:
    var p=R.HQ[side]+off
    if bkind=="tower" and points[0].owner==side:p=points[0].p+off*0.68
    if can_build(side,bkind,p,0).is_empty():
     var builder={}
     for w in workers:
      if w.job!="build" and w.resource_kind!="ore" and w.cargo==0:builder=w;break
     if not builder.is_empty():place(side,bkind,p.round(),0,builder)
     break
 if not own_barracks.is_empty():train(own_barracks)
 if fighters.is_empty() and not base.is_empty():train(base,true)
 if not base.is_empty() and economy.capacity(side)<4 and supplies[side].x>=(125 if mine_available else 149):
  train_worker(base)
 var goal=points[0]
 if points[0].owner==side and (elapsed>=165 or not fighters.is_empty()):
  goal=points[1 if side==0 else 2]
  if goal.owner==side:goal=points[2 if side==0 else 1]
 for i in range(scouts.size()):
  var u=scouts[i]
  var c=goal if i==0 or elapsed<165 else points[1 if side==0 else 2]
  var p=point_destination(c.i,i,side)
  if u.p.distance_to(p)>3 and u.dest.distance_to(p)>1:
   order(u,"move",p)
 var seen_attack={}
 for i in range(fighters.size()):
  var u=fighters[i]
  var enemy=closest_enemy(side,u.p,19.5,true)
  if not enemy.is_empty():
   if u.target!=enemy.id:order(u,"attack",enemy.p,enemy.id)
   continue
  if elapsed>120 and (goal.owner==side or (elapsed>300 and fighters.size()>=4)):
   for b in buildings:
    if b.hp>0 and b.team!=side and b.kind=="hq":seen_attack=b;break
  if not seen_attack.is_empty():
   if u.target!=seen_attack.id:order(u,"attack",seen_attack.p,seen_attack.id)
  else:
   var p=point_destination(goal.i,i,side)
   if u.p.distance_to(p)>3 and u.dest.distance_to(p)>1:
    order(u,"attack_move",p)

func point_destination(which:int,offset:int,side:int)->Vector2:
 var c=points[which].p
 if which==0:return c+Vector2((offset%3-1)*2.1,5.7 if side==0 else -5.7)
 if which==1:return c+Vector2((offset%4-1)*2.2,-1.7 if side==0 else 1.6)
 return c+Vector2((offset%3-1)*2.2,4.0 if side==0 else -4.0)

func unit_visible(u:Dictionary)->bool:
 if u.team==player:return true
 for h in units:
  if h.team==player and h.hp>0 and h.p.distance_to(u.p)<(32 if h.kind=="scout" else 23) and clear_line(h.p,u.p):return true
 for b in buildings:
  if b.team==player and b.hp>0 and b.done and b.p.distance_to(u.p)<(32 if b.kind=="tower" else 23):return true
 if points[2].owner==player and points[2].p.distance_to(u.p)<34.0:return true
 return false

func update_visibility()->void:
 for u in units:
  u.node.visible=u.hp>0 and unit_visible(u)

func update_labels()->void:
 for u in units:
  if u.hp<=0:continue
  var s=selected.has(u)
  u.ring.visible=s
  u.label.visible=s or (u.hp<u.max_hp and u.cd>0)
  if u.label.visible:
   var name="Рабочий" if u.kind=="worker" else ("Разведчик" if u.kind=="scout" else ("Одичалый" if u.kind=="feral" else "Боец"))
   u.label.text="%s  %d" %[name,ceili(u.hp)]
   if u.kind=="worker" and s:
    u.label.text+=" · "+economy.task(u)
    if u.cargo>0 and u.resource_phase!="to_store":u.label.text+=" · груз %d"%u.cargo
 for b in buildings:
  if b.hp<=0:continue
  b.label.visible=b==selected_building or b.kind=="hq" or (not b.done and b.team==player)
  if b.label.visible:
   var name=R.SITES[b.kind].title
   if b.kind=="hq":name+=" · "+R.NAMES[b.team]
   if not b.done:name+="  %d%%" % int(b.progress/float(R.SITES[b.kind].seconds)*100.0)
   b.label.text=name
 for c in points:
  c.label.text=R.POINT_NAMES[c.i]
  if c.contested:c.label.text+=" · СПОРНАЯ"
  elif c.taking>=0:c.label.text+=" · %d%%" % int(c.progress/(5.0 if c.owner<0 else 8.0)*100.0)
  elif c.owner>=0:c.label.text+=" · "+R.NAMES[c.owner]
  c.label.modulate=Color("#f5d992") if c.contested else R.tint(c.owner).lightened(0.23)

func update_camera()->void:
 camera.size=zoom_level
 camera.position=R.world(focus)+Vector3(32,86,42)
 camera.look_at(R.world(focus),Vector3.UP)

func say(s:String)->void:
 notice=s;notice_age=5.0
 if is_instance_valid(ui):ui.refresh()

func _process(dt:float)->void:
 if not is_instance_valid(ui):return
 if notice_age>0.0:
  notice_age-=dt
  if notice_age<=0 and is_instance_valid(ui):ui.refresh()
 if marker_age>0:
  marker_age-=dt
  if marker_age<=0:marker.hide()
 if not running or paused or (finished and ui.overlay.visible):return
 var way=Vector2.ZERO
 if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):way.y-=1
 if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):way.y+=1
 if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):way.x-=1
 if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):way.x+=1
 if way!=Vector2.ZERO:
  var forward=Vector2(-camera.global_basis.z.x,-camera.global_basis.z.z).normalized()
  var right=Vector2(camera.global_basis.x.x,camera.global_basis.x.z).normalized()
  pan((right*way.x-forward*way.y).normalized()*zoom_level*0.58*dt)
 if not build_kind.is_empty() and not finished:
  var p=map_position(get_viewport().get_mouse_position()).round()
  var sz=footprint(build_kind,build_angle)
  ghost.position=R.world(p,0.42)
  ghost.scale=Vector3(sz.x,0.8,sz.y)
  var verdict=can_build(player,build_kind,p,build_angle)
  ghost.material_override=art.mat(Color("#72cc9a80") if verdict.is_empty() else Color("#dc6f6080"),true)
  ghost.show()
  ui.set_build_hint(R.SITES[build_kind].title+" · "+("ЛКМ подтвердить  /  Q повернуть  /  Esc отменить" if verdict.is_empty() else verdict))

func pan(v:Vector2)->void:
 focus+=v
 focus.x=clampf(focus.x,-146,146);focus.y=clampf(focus.y,-126,126)
 update_camera()

func map_position(screen_pos:Vector2)->Vector2:
 var from=camera.project_ray_origin(screen_pos)
 var dir=camera.project_ray_normal(screen_pos)
 var hit=Plane(Vector3.UP,0).intersects_ray(from,dir)
 if hit==null:return focus
 return Vector2(hit.x,hit.z)

func _input(e:InputEvent)->void:
 if not is_instance_valid(ui) or not running:return
 if e is InputEventMouseButton and not e.pressed:
  if e.button_index==MOUSE_BUTTON_MIDDLE:panning=false
  if e.button_index==MOUSE_BUTTON_LEFT and dragging:
   dragging=false
   ui.drag.queue_redraw()
   if not ui.pointer_on_panel(e.position) and not paused and not finished:
    if mouse_start.distance_to(e.position)>7:select_rect(Rect2(mouse_start,e.position-mouse_start).abs(),e.shift_pressed)
    else:pick(e.position,e.shift_pressed)
 if e is InputEventMouseMotion:
  mouse_now=e.position
  var tree={}
  if not paused and not finished and not dragging and not panning and build_kind.is_empty() and not ui.pointer_on_panel(e.position) and not first_worker().is_empty():
   tree=economy.screen_tree(e.position,map_position(e.position))
  ui.hovered_tree=tree
  economy.show_hover(tree)
  if dragging:ui.drag.queue_redraw()
  if panning:pan(map_position(e.position-e.relative)-map_position(e.position))

func _unhandled_input(e:InputEvent)->void:
 if not is_instance_valid(ui) or not running:return
 if e is InputEventKey and e.pressed and not e.echo:
  if e.physical_keycode==KEY_ESCAPE:
   if not build_kind.is_empty() or attack_mode:cancel_mode()
   elif not finished:toggle_pause()
   get_viewport().set_input_as_handled()
   return
  if paused or (finished and ui.overlay.visible):return
  var key=e.physical_keycode
  if key==KEY_HOME:focus=R.HQ[player];update_camera()
  if key==KEY_SPACE and not selected.is_empty():
   var live=living_selection()
   if not live.is_empty():focus=live[0].p;update_camera()
  if finished:return
  match key:
   KEY_B:begin_build("tower")
   KEY_N:begin_build("barracks")
   KEY_Q:build_angle=(build_angle+1)%4
   KEY_F:
    attack_mode=not attack_mode
    ui.refresh()
   KEY_X:stop_selection("idle")
   KEY_H:stop_selection("hold")
   KEY_T:request_train()
   KEY_J:request_worker()
   KEY_1,KEY_2,KEY_3:
    var index=key-KEY_1
    if e.ctrl_pressed:groups[index]=living_selection().map(func(u):return u.id);say("Группа %d сохранена" %(index+1))
    else:
     selected=[]
     for id in groups[index]:
      var u=find_unit(id)
      if not u.is_empty():selected.append(u)
     selected_building={}
     refresh_selection()
 if paused or (finished and ui.overlay.visible):return
 if e is InputEventMouseButton and e.pressed:
  match e.button_index:
   MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
    var before=map_position(e.position)
    zoom_level=clampf(zoom_level+(7 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -7),29.0,98.0)
    update_camera()
    pan(before-map_position(e.position))
   MOUSE_BUTTON_MIDDLE:panning=true
   MOUSE_BUTTON_LEFT:
    if finished:return
    var g=map_position(e.position)
    if not build_kind.is_empty():
     var u=first_worker()
     var b=place(player,build_kind,g.round(),build_angle,u)
     if not b.is_empty():cancel_mode();say("Рабочий направлен на стройку.")
     else:
      var note=can_build(player,build_kind,g.round(),build_angle)
      say("Сначала выдели рабочего." if u.is_empty() else note)
    elif attack_mode:
     issue_at(e.position,e.shift_pressed,true)
     attack_mode=false
     ui.refresh()
    else:mouse_start=e.position;mouse_now=e.position;dragging=true
   MOUSE_BUTTON_RIGHT:
    if finished:return
    if not build_kind.is_empty() or attack_mode:cancel_mode()
    else:issue_at(e.position,e.shift_pressed)

func toggle_pause()->void:
 paused=not paused
 dragging=false;panning=false
 ui.show_pause() if paused else ui.close_overlay()

func begin_build(kind:String)->void:
 if paused or finished or not running:return
 if first_worker().is_empty():say("Выдели рабочего для строительства.");return
 build_kind=kind;build_angle=0;attack_mode=false
 ui.refresh()

func cancel_mode()->void:
 build_kind="";attack_mode=false
 ghost.hide()
 ui.set_build_hint("")
 ui.refresh()

func living_selection()->Array:
 return selected.filter(func(u):return u.hp>0 and u.team==player)

func first_worker()->Dictionary:
 for u in living_selection():
  if u.kind=="worker":return u
 return {}

func refresh_selection()->void:
 update_labels()
 ui.refresh()

func add_selection(u:Dictionary,toggle:bool)->void:
 var group:Array=[u]
 if u.squad>=0:group=units.filter(func(v):return v.squad==u.squad and v.hp>0 and v.team==player)
 var has=group.all(func(v):return selected.has(v))
 for v in group:
  if toggle and has:selected.erase(v)
  elif not selected.has(v):selected.append(v)

func select_rect(rect:Rect2,shift:bool)->void:
 if not shift:selected=[]
 var seen={}
 for u in units:
  if u.hp<=0 or u.team!=player:continue
  if rect.has_point(camera.unproject_position(R.world(u.p,1.0))):
   if u.squad>=0 and seen.has(u.squad):continue
   if u.squad>=0:seen[u.squad]=true
   add_selection(u,shift)
 selected_building={}
 ui.hovered_tree={}
 economy.show_hover({})
 refresh_selection()

func unit_at(screen_pos:Vector2,enemy:bool)->Dictionary:
 var nearest=23.0
 var out={}
 for u in units:
  if u.hp<=0 or (u.team!=player)!=enemy or (enemy and not u.node.visible):continue
  var d=screen_pos.distance_to(camera.unproject_position(R.world(u.p,0.92)))
  if d<nearest:nearest=d;out=u
 return out

func building_at(screen_pos:Vector2,enemy:bool)->Dictionary:
 var p=map_position(screen_pos)
 for b in buildings:
  if b.hp<=0 or (b.team!=player)!=enemy:continue
  if enemy and not surveyed(b.p):continue
  var screen_d=screen_pos.distance_to(camera.unproject_position(R.world(b.p,2)))
  var sz=footprint(b.kind,b.angle)*0.60
  if (absf(p.x-b.p.x)<sz.x and absf(p.y-b.p.y)<sz.y) or screen_d<41:return b
 return {}

func surveyed(p:Vector2)->bool:
 for u in units:
  if u.team==player and u.hp>0 and u.p.distance_to(p)<33:return true
 return false

func pick(sp:Vector2,shift:bool)->void:
 var u=unit_at(sp,false)
 if not shift:selected=[]
 if not u.is_empty():
  selected_building={}
  add_selection(u,shift)
 else:
  selected_building=building_at(sp,false)
 ui.hovered_tree={}
 economy.show_hover({})
 refresh_selection()

func issue_at(sp:Vector2,append:bool,aggressive:bool=false)->void:
 var g=map_position(sp)
 var ss=living_selection()
 if ss.is_empty():
  if not selected_building.is_empty() and selected_building.kind in ["barracks","hq"] and selected_building.done and selected_building.hp>0 and (not R.wet(g) or R.crossing(g)):
   selected_building.rally=g
   show_mark(g)
   say("Точка сбора штаба установлена." if selected_building.kind=="hq" else "Точка сбора казармы установлена.")
  return
 var enemy=unit_at(sp,true)
 if enemy.is_empty():enemy=building_at(sp,true)
 var friendly=building_at(sp,false)
 var wood=R.WOOD[player]
 var lumber=(g.distance_to(wood)<5.4 or sp.distance_to(camera.unproject_position(R.world(wood,2.2)))<29)
 var tree=economy.screen_tree(sp,g) if enemy.is_empty() else {}
 var cidx=-1
 for c in points:
  if g.distance_to(c.p)<7.8:cidx=c.i
 if R.wet(g) and not R.crossing(g) and cidx<0 and enemy.is_empty():
  say("Здесь нельзя пройти. Используй мост или брод.")
  return
 var count=0
 var why=""
 for i in range(ss.size()):
  var u=ss[i]
  var to=g+Vector2((i%3-1)*1.95,(floori(i/3.0)-0.25)*2.05) if ss.size()>1 else g
  if enemy.is_empty() and (lumber or not tree.is_empty()) and cidx<0:
   if u.kind=="worker":
    if lumber and u.cargo>0 and u.cargo_kind=="wood":
     if economy.return_cargo(u):count+=1
    else:
     var note=economy.start(u,"wood",tree)
     if note.is_empty():count+=1
     else:why=note
   continue
  if not friendly.is_empty() and not friendly.done:
   if u.kind=="worker":assign_builder(u,friendly);count+=1;break
   continue
  if not friendly.is_empty() and friendly.kind=="hq" and u.kind=="worker" and u.cargo>0:
   if economy.return_cargo(u):count+=1
   continue
  if not enemy.is_empty():
   if u.kind!="worker":order(u,"attack",enemy.p,enemy.id,append);count+=1
   continue
  if cidx>=0:
   if u.kind=="worker" and cidx==0:
    var note=economy.start(u,"ore")
    if note.is_empty():count+=1
    else:why=note
   elif u.kind!="worker":
    order(u,"attack_move" if aggressive else "move",point_destination(cidx,i,player),-1,append);count+=1
   continue
  order(u,"attack_move" if aggressive and u.kind=="fighter" else "move",to,-1,append);count+=1
 if count>0:show_mark(g)
 else:say(why if not why.is_empty() else "Подходящие юниты не выделены или все места заняты.")

func show_mark(p:Vector2)->void:
 marker.position=R.world(p,0.26)
 marker.show()
 marker_age=0.8

func stop_selection(action:String)->void:
 for u in living_selection():order(u,action,u.p)
 say("Держать позицию" if action=="hold" else "Приказы отменены")

func request_train()->void:
 if paused or finished:return
 if selected_building.is_empty():say("Выдели казарму или штаб.");return
 if train(selected_building,selected_building.kind=="hq"):say("Отряд тренируется.")
 else:say("Нельзя нанять: проверь ресурсы, лимит и условия найма.")

func request_worker()->void:
 if paused or finished or selected_building.is_empty():return
 if train_worker(selected_building):say("Рабочий в очереди.")
 else:say("Нужен свободный штаб, 35 дерева и место в лимите рабочих.")
