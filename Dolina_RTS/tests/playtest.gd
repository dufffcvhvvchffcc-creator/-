extends SceneTree
const R=preload("res://scripts/rules.gd")
var g
var failures=0
var checks=0

func _initialize()->void:
 call_deferred("run_all")

func check(truth:bool,msg:String)->void:
 checks+=1
 if truth: print("PASS ",msg)
 else:
  failures+=1
  printerr("FAIL ",msg)

func step(seconds:float)->void:
 for i in range(roundi(seconds*10)):g.simulate(0.1)

func unit(side:int,kind:String)->Dictionary:
 for u in g.units:
  if u.team==side and u.kind==kind and u.hp>0:return u
 return {}

func building(side:int,kind:String)->Dictionary:
 for b in g.buildings:
  if b.team==side and b.kind==kind and b.hp>0:return b
 return {}

func relocate(u:Dictionary,p:Vector2)->void:
 u.p=p;u.node.position=R.world(p)
 g.order(u,"idle",p)

func find_site(side:int,kind:String)->Vector2:
 for x in range(-23,24,2):
  for z in range(-23,24,2):
   var p=R.HQ[side]+Vector2(x,z)
   if g.can_build(side,kind,p,0).is_empty():return p
 return Vector2.INF

func run_all()->void:
 g=load("res://main.tscn").instantiate()
 root.add_child(g)
 await process_frame
 g.set_physics_process(false)
 g.ai_enabled=false
 g.start(0)
 check(g.camera.projection==Camera3D.PROJECTION_ORTHOGONAL,"orthographic main scene")
 check(unit(0,"worker").team==0 and unit(1,"scout").team==1 and g.supplies[0]==Vector2i(80,0),"both faction starts and initial resources")
 await process_frame
 # Match actors and first real input paths.
 var w=unit(0,"worker")
 var a=unit(0,"scout")
 var p0=g.camera.unproject_position(R.world(w.p,0.92))
 g.pick(p0,false)
 check(g.selected.has(w),"screen projection selects worker")
 g.issue_at(g.camera.unproject_position(R.world(R.WOOD[0])),false)
 check(w.job=="lumber","screen order assigns lumber")
 step(12)
 check(g.supplies[0].x==80,"no income before first cycle")
 step(25)
 check(g.supplies[0].x>=90 and w.p.distance_to(R.WOOD[0])<6,"worker arrives and produces wood")
 for z in [-85.0,0.0,85.0]:
  var path=g.get_route(Vector2(15,z),Vector2(45,z))
  var breach=false
  for p in path:
   if R.wet(p) and not R.crossing(p):breach=true
  check(path.size()>5 and not breach and path[-1].x>40,"valid route through crossing "+str(z))
 var river_path=g.get_route(Vector2(15,35),Vector2(49,35))
 check(river_path.size()>20,"routes around non-crossable river rather than cutting across")
 g.order(a,"move",g.point_destination(0,0,0))
 step(51)
 check(a.p.distance_to(R.CONTROL[0])<8 and g.points[0].owner==0,"scout navigates to mine and captures it")
 var old_iron=g.supplies[0].y
 step(3)
 check(g.supplies[0].y>=old_iron+5,"captured mine credits iron")
 var e=unit(1,"scout")
 relocate(e,R.CONTROL[0]+Vector2(2,2))
 step(9)
 check(g.points[0].owner==0 and g.points[0].contested,"contested mine does not switch")
 relocate(a,Vector2(-28,-25))
 step(8.5)
 check(g.points[0].owner==1 and not g.points[0].contested,"enemy recaptures after contest")
 var former_iron=g.supplies[0].y
 var opponent_iron=g.supplies[1].y
 step(2.2)
 check(g.supplies[0].y==former_iron and g.supplies[1].y>opponent_iron,"iron switches owners without double income")
 g.give(0,Vector2i(500,200))
 var site=find_site(0,"barracks")
 check(site!=Vector2.INF,"barracks footprint has valid location")
 var bank=g.supplies[0]
 var b=g.place(0,"barracks",site,0,w)
 check(not b.is_empty() and g.supplies[0]==bank-Vector2i(100,30),"construction reserves exactly once")
 check(g.cancel_structure(b) and g.supplies[0]==bank,"unstarted construction refunds")
 b=g.place(0,"barracks",site,0,w)
 step(45)
 check(b.done and w.job=="idle","worker reaches and completes barracks")
 check(g.train(b),"queue a paid squad")
 check(not g.train(b),"duplicate click does not enqueue a paid squad")
 step(12.2)
 var f=unit(0,"fighter")
 check(not f.is_empty() and g.squad_count(0)==1,"one squad trained with membership")
 g.selected=[]
 g.add_selection(f,false)
 check(g.selected.size()==3,"select one fighter, select full squad")
 g.damage(g.selected[0],1000,1)
 check(g.living_selection().size()==2,"casualty preserves the surviving squad")
 var foe=unit(1,"scout")
 var f2=g.living_selection()[0]
 relocate(f2,Vector2(-12,10))
 relocate(foe,Vector2(-11,10))
 g.order(f2,"attack",foe.p,foe.id)
 step(1.0)
 check(foe.hp<foe.max_hp,"unit combat applies damage")
 g.start(1)
 check(g.player==1 and g.supplies[1]==Vector2i(80,0) and g.points[0].owner==-1 and g.squad_count(0)==0,"new match resets capture, resources and squads; orc start")
 var scout=unit(1,"scout")
 relocate(scout,R.CONTROL[0]+Vector2(-2,5))
 step(5.2)
 relocate(scout,R.CONTROL[1]+Vector2(-2,0))
 step(5.2)
 check(g.points[0].owner==1 and g.points[1].owner==1,"orcs take two victory sites")
 step(90.1)
 check(g.finished and g.winner==1,"territory victory timer and result")
 g.start(0)
 g.damage(building(1,"hq"),5000,0)
 step(0.1)
 check(g.finished and g.winner==0,"enemy headquarters destruction wins")
 g.start(0)
 g.damage(building(0,"hq"),5000,1)
 g.damage(building(1,"hq"),5000,0)
 step(0.1)
 check(g.finished and g.winner==-1,"simultaneous headquarters loss draws")
 g.start(0)
 g.ai_enabled=true
 step(70)
 check(g.earned[1].x>=20,"AI assigns workers and earns wood")
 check(g.captures[1]>0,"AI sends scouts to capture")
 step(120)
 print("AI diagnostics:",g.supplies[1],g.earned[1],g.points.map(func(c):return c.owner),g.buildings.filter(func(b):return b.team==1).map(func(b):return [b.kind,b.done,b.progress,b.recruit]),g.units.filter(func(u):return u.team==1).map(func(u):return [u.kind,u.job,u.hp]))
 check(g.squad_count(1)>0,"AI pays and builds or recruits")
 print("DOLINA TESTS: %d / %d pass" %[checks-failures,checks])
 quit(1 if failures>0 else 0)
