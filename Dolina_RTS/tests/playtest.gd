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

func until(seconds:float,condition:Callable)->bool:
 for i in range(roundi(seconds*10)):
  if condition.call():return true
  g.simulate(.1)
 return condition.call()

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
 # Worker selection, a real tree, physical collection and exhausted resource.
 var w=unit(0,"worker")
 var a=unit(0,"scout")
 var p0=g.camera.unproject_position(R.world(w.p,0.92))
 g.pick(p0,false)
 check(g.selected.has(w),"screen projection selects worker")
 g.issue_at(g.camera.unproject_position(R.world(R.WOOD[0])),false)
 check(w.job=="resource" and w.resource_kind=="wood","lumberyard shortcut assigns a specific tree")
 check(g.economy.trees.size()>=20,"both sides have finite harvestable trees")
 var first=g.economy.trees[w.resource_tree]
 first.stock=5
 check(until(32,func():return w.cargo>0),"worker walks to tree and gathers a physical load")
 check(g.supplies[0].x==80 and w.cargo==5,"loading the last wood does not credit the bank")
 check(first.stock==0 and first.stump.visible and not first.live.visible,"exhausted tree is visibly replaced by stump")
 check(until(16,func():return g.supplies[0].x==85),"wood enters the bank only at the lumberyard")
 check(w.resource_tree!=first.id and w.job=="resource","worker automatically chooses another tree")
 var other_w=g.units.filter(func(u):return u.team==0 and u.kind=="worker" and u.id!=w.id)[0]
 g.pick(g.camera.unproject_position(R.world(other_w.p,.92)),false)
 var tree=g.economy.trees.filter(func(t):return t.district==0 and t.stock>0)[0]
 g.issue_at(g.camera.unproject_position(R.world(tree.p,2.1)),false)
 check(other_w.resource_kind=="wood" and other_w.resource_tree==tree.id,"right clicking an individual pine assigns it")
 var old_wood=g.supplies[0].x
 var base=building(0,"hq")
 g.selected=[]
 g.selected_building=base
 var rally_target=R.HQ[0]+Vector2(9,18)
 g.issue_at(g.camera.unproject_position(R.world(rally_target)),false)
 check(base.rally is Vector2 and base.rally.distance_to(rally_target)<.25,"headquarters supports a worker rally point")
 check(g.train_worker(base) and g.supplies[0].x==old_wood-35,"HQ hires a worker at the stated cost")
 check(not g.train_worker(base),"HQ ignores a duplicate hire while busy")
 step(9.2)
 check(g.economy.capacity(0)==3 and g.squad_count(0)==0,"hired worker does not use a combat squad slot")
 var new_worker=g.units[-1]
 check(new_worker.kind=="worker" and new_worker.dest.distance_to(rally_target)<.25,"new worker moves to the headquarters rally point")
 for z in [-85.0,0.0,85.0]:
  var path=g.get_route(Vector2(15,z),Vector2(45,z))
  var breach=false
  for p in path:
   if R.wet(p) and not R.crossing(p):breach=true
  check(path.size()>5 and not breach and path[-1].x>40,"valid route through crossing "+str(z))
 var river_path=g.get_route(Vector2(15,35),Vector2(49,35))
 check(river_path.size()>20,"routes around non-crossable river rather than cutting across")
 check(g.economy.start(w,"ore")=="Сначала захвати шахту","neutral mine rejects mining")
 g.order(a,"move",g.point_destination(0,0,0))
 step(51)
 check(a.p.distance_to(R.CONTROL[0])<8 and g.points[0].owner==0,"scout navigates to mine and captures it")
 var old_iron=g.supplies[0].y
 step(5)
 check(g.supplies[0].y==old_iron,"ownership does not generate passive iron")
 check(g.economy.start(w,"ore").is_empty(),"worker can be sent to a controlled mine")
 check(until(80,func():return w.cargo_kind=="ore" and w.cargo>0),"worker travels to the mine and extracts ore")
 check(g.supplies[0].y==old_iron and w.cargo==25,"iron in transit is not spendable")
 check(until(80,func():return g.supplies[0].y==old_iron+25),"ore credits exactly once at headquarters")
 check(g.can_build(0,"tower",find_site(0,"tower"),0).is_empty(),"ordinary wood and first ore delivery can fund a tower")
 var e=unit(1,"scout")
 relocate(e,R.CONTROL[0]+Vector2(2,2))
 step(9)
 check(g.points[0].owner==0 and g.points[0].contested,"contested mine does not switch")
 relocate(a,Vector2(-28,-25))
 step(8.5)
 check(g.points[0].owner==1 and not g.points[0].contested,"enemy recaptures after contest")
 check(w.resource_kind!="ore" and w.cargo==0,"mine turnover stops assigned workers from extracting more")
 var former_iron=g.supplies[0].y
 var opponent_iron=g.supplies[1].y
 step(8.2)
 check(g.supplies[0].y==former_iron and g.supplies[1].y==opponent_iron,"capture transfer or loss cannot generate passive iron")
 var own_wood=g.supplies[0].x
 check(g.train(base,true) and g.supplies[0].x==own_wood-45,"without the mine a cheap reserve costs only wood")
 step(12.2)
 check(g.squad_count(0)==1,"reserve supplies a real comeback squad")
 var militia=g.units.filter(func(u):return u.team==0 and u.squad>=0 and u.hp>0)
 for i in range(militia.size()):g.order(militia[i],"attack_move",g.point_destination(0,i,0))
 check(until(82,func():return g.points[0].owner==0),"wood-only reserve can defeat the mine guard and recapture the objective")
 g.points[0].owner=1
 for u in g.units.duplicate():
  if u.team==0 and u.squad>=0:g.damage(u,9999,1)
 check(g.squad_count(0)==0 and not g.train(base,true),"reserve slot is released but one-time reserve cannot repeat")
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
 check(until(135,func():return g.earned[1].y>=25),"AI actually mines and delivers ore")
 check(until(120,func():return g.squad_count(1)>0),"AI pays and builds or recruits")
 print("DOLINA TESTS: %d / %d pass" %[checks-failures,checks])
 quit(1 if failures>0 else 0)
