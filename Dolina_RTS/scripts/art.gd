extends RefCounted
const R = preload("res://scripts/rules.gd")
var mats = {}
var rng = RandomNumberGenerator.new()

func mat(color:Color, unlit:bool=false)->StandardMaterial3D:
 var k = color.to_html()+str(unlit)
 if not mats.has(k):
  var m = StandardMaterial3D.new()
  m.albedo_color=color
  m.roughness=0.93
  if unlit: m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  if color.a<0.99: m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
  mats[k]=m
 return mats[k]

func instance(parent:Node3D, mesh:Mesh, pos:Vector3, color:Color, yaw:float=0)->MeshInstance3D:
 var item=MeshInstance3D.new()
 item.mesh=mesh
 item.material_override=mat(color)
 item.position=pos
 item.rotation.y=yaw
 parent.add_child(item)
 return item

func box(parent:Node3D,pos:Vector3,size:Vector3,col:Color,yaw:float=0)->MeshInstance3D:
 var mesh=BoxMesh.new()
 mesh.size=size
 return instance(parent,mesh,pos,col,yaw)

func pillar(parent:Node3D,pos:Vector3,base:float,top:float,h:float,col:Color,n:int=7)->MeshInstance3D:
 var mesh=CylinderMesh.new()
 mesh.bottom_radius=base
 mesh.top_radius=top
 mesh.height=h
 mesh.radial_segments=n
 return instance(parent,mesh,pos,col)

func beam(parent:Node3D,a:Vector3,b:Vector3,w:float,col:Color)->void:
 var it=box(parent,(a+b)*0.5,Vector3(w,w,a.distance_to(b)),col)
 it.look_at(parent.to_global(b),Vector3.UP if absf((b-a).normalized().y)<0.98 else Vector3.FORWARD)

func stone(parent:Node3D,pos:Vector3,size:Vector3,col:Color)->void:
 var mesh=SphereMesh.new()
 mesh.radial_segments=6
 mesh.rings=3
 var it=instance(parent,mesh,pos,col,rng.randf()*TAU)
 it.scale=size

func plate(parent:Node3D,pos:Vector3,rad:float,width:float,col:Color)->MeshInstance3D:
 var mesh=TorusMesh.new()
 mesh.inner_radius=rad-width
 mesh.outer_radius=rad
 mesh.rings=32
 mesh.ring_segments=6
 var it=instance(parent,mesh,pos,col)
 it.material_override=mat(col,true)
 return it

func flag(parent:Node3D,origin:Vector3,team:int,h:float=4.5)->Node3D:
 var n=Node3D.new()
 parent.add_child(n)
 n.position=origin
 pillar(n,Vector3(0,h/2,0),0.105,0.07,h,Color("#4c3425"))
 box(n,Vector3(0.55,h-0.7,0),Vector3(1.05,1.22,0.13),R.tint(team))
 box(n,Vector3(0.55,h-0.68,-0.075),Vector3(0.18,0.84,0.03),Color("#e4d3a9"))
 box(n,Vector3(0.55,h-0.36,-0.08),Vector3(0.62,0.12,0.03),Color("#e4d3a9"))
 return n

func road(root:Node3D,a:Vector2,b:Vector2,w:float,color:Color,h:float=0.018)->void:
 var delta=b-a
 box(root,R.world((a+b)*0.5,h),Vector3(w,0.035,delta.length()+w*0.66),color,atan2(delta.x,delta.y))

func world_art(root:Node3D)->void:
 rng.seed=15421
 var light=DirectionalLight3D.new()
 light.rotation_degrees=Vector3(-51,-43,0)
 light.light_color=Color("#ffe3b1")
 light.light_energy=1.27
 light.shadow_enabled=true
 light.directional_shadow_max_distance=155
 root.add_child(light)
 var we=WorldEnvironment.new()
 var env=Environment.new()
 env.background_mode=Environment.BG_COLOR
 env.background_color=Color("#293b3a")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("#a8bec0")
 env.ambient_light_energy=0.72
 we.environment=env
 root.add_child(we)
 var b=BoxMesh.new()
 b.size=Vector3(8,0.34,8)
 var ground=[Color("#526447"),Color("#596a49"),Color("#61734f"),Color("#64724e"),Color("#576547")]
 var buckets:Array=[[],[],[],[],[]]
 for x in range(-156,157,8):
  for z in range(-136,137,8):
   var c=clampi(int((sin(x*0.057)*cos(z*0.073)+1.0)*2.1)+rng.randi_range(-1,1),0,4)
   buckets[c].append(Transform3D(Basis.IDENTITY,Vector3(x,-0.20,z)))
 for i in range(5): batch(root,b,buckets[i],ground[i],false)
 for route_i in range(R.ROADS.size()):
  var route=R.ROADS[route_i]
  for i in range(1,route.size()):
   var a=route[i-1]
   var t=route[i]
   road(root,a,t,6.1 if route_i<2 else 3.2,Color("#938064") if route_i<2 else Color("#7d7558"))
 for z in range(-138,139,3):
  var a=Vector2(R.river_x(z),z)
  var t=Vector2(R.river_x(z+3),z+3)
  road(root,a,t,15.2,Color("#737f6a"),0.05)
  road(root,a,t,11.8,Color("#527f83").darkened(rng.randf_range(0,0.12)),0.092)
  if z%6==0:
   var shift=rng.randf_range(-4.3,4.3)
   road(root,a+Vector2(shift,0.21),t+Vector2(shift+0.12,-0.3),0.14,Color("#80a8a2"),0.128)
 for i in range(-7,8):
  box(root,Vector3(30+i,0.145,0),Vector3(0.94,0.16,6.25),Color("#8d6343").lightened(rng.randf()*0.16))
 for z in [-3.23,3.23]:
  box(root,Vector3(30,0.92,z),Vector3(15,0.18,0.21),Color("#755037"))
  for i in range(-6,7,3):
   box(root,Vector3(30+i,0.67,z),Vector3(0.23,1.22,0.24),Color("#664331"))
 for crossing_z in [-85.0,85.0]:
  for i in range(-6,7,2):
   for j in [-1.4,1.0]:
    stone(root,Vector3(30+i,0.18,crossing_z+j),Vector3(2.4,0.38,1.8),Color("#87918a"))
 var trunk=CylinderMesh.new()
 trunk.top_radius=0.16; trunk.bottom_radius=0.26; trunk.height=3.0; trunk.radial_segments=5
 var crown=CylinderMesh.new()
 crown.top_radius=0.0; crown.bottom_radius=1.8; crown.height=4.2; crown.radial_segments=6
 var ts:Array=[]
 var leaves:Array=[[],[],[]]
 for g in R.GROVES:
  for j in range(49):
   var theta=rng.randf()*TAU
   var dist=sqrt(rng.randf())*g.z
   var p=Vector2(g.x,g.y)+Vector2(cos(theta),sin(theta)*0.87)*dist
   if R.road_distance(p)<4.25 or absf(p.x-R.river_x(p.y))<8.5 or absf(p.x)>158 or absf(p.y)>138: continue
   var near=false
   for site in R.HQ+R.WOOD+R.CONTROL+R.CAMPS:
    if site.distance_to(p)<10.0: near=true
   if near: continue
   var sz=rng.randf_range(0.65,1.50)
   var orient=Basis(Vector3.UP,rng.randf()*TAU)
   ts.append(Transform3D(orient.scaled(Vector3.ONE*sz),R.world(p,1.5*sz)))
   for k in range(3):
    var fac=sz*(1.0-k*0.18)
    leaves[k].append(Transform3D(orient.scaled(Vector3(fac,fac,fac)),R.world(p,(3.4+k*1.12)*sz)))
 batch(root,trunk,ts,Color("#584630"))
 for k in range(3): batch(root,crown,leaves[k],[Color("#344e3b"),Color("#456345"),Color("#567351")][k])
 for j in range(88):
  var z=rng.randf_range(-136,136)
  if absf(z)<4 or absf(absf(z)-85)<5: continue
  var x=R.river_x(z)+rng.randf_range(6.6,9.5)*(1 if j%2==0 else -1)
  stone(root,Vector3(x,0.19,z),Vector3(rng.randf_range(1.0,2.4),rng.randf_range(0.42,0.94),1.48),Color("#737b73"))
 terrain_details(root)

func batch(root:Node3D,mesh:Mesh,items:Array,col:Color,shadows:bool=true)->void:
 var multi=MultiMesh.new()
 multi.transform_format=MultiMesh.TRANSFORM_3D
 multi.mesh=mesh
 multi.instance_count=items.size()
 for i in range(items.size()): multi.set_instance_transform(i,items[i])
 var node=MultiMeshInstance3D.new()
 node.multimesh=multi
 node.material_override=mat(col)
 if not shadows: node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 root.add_child(node)

func terrain_details(root:Node3D)->void:
 for side in range(2):
  var p=R.WOOD[side]
  var n=Node3D.new()
  root.add_child(n)
  n.position=R.world(p)
  for i in range(5):
   var log_mesh=CylinderMesh.new()
   log_mesh.top_radius=0.28;log_mesh.bottom_radius=0.3;log_mesh.height=3.35;log_mesh.radial_segments=7
   var log_node=instance(n,log_mesh,Vector3(2+(i%3)*0.57,0.29+floori(i/3.0)*0.5,0.0),Color("#97704b"))
   log_node.rotation.x=PI/2
  for x in [-2.4,0.1]:
   for z in [-1.4,1.4]: box(n,Vector3(x,1.25,z),Vector3(0.23,2.5,0.23),Color("#654731"))
  roof(n,Vector3(-1.15,2.50,0),3.3,3.45,0.82,Color("#626d66") if side==0 else Color("#795438"))
  flag(n,Vector3(-3.2,0.0,1.2),side,3.4)
 for p in R.CAMPS:
  var n=Node3D.new()
  root.add_child(n)
  n.position=R.world(p+Vector2(3.0,1.6))
  for i in range(7):
   var angle=i*TAU/7.0
   stone(n,Vector3(cos(angle)*0.96,0.08,sin(angle)*0.96),Vector3(0.55,0.30,0.55),Color("#77756a"))
  pillar(n,Vector3(0,0.36,0),0.36,0.0,0.8,Color("#d0884a"),5)
  roof(n,Vector3(2.7,0.52,-1.7),2.6,3.05,1.25,Color("#84634b"))

func roof(root:Node3D,p:Vector3,width:float,depth:float,h:float,col:Color)->void:
 var m=SurfaceTool.new()
 m.begin(Mesh.PRIMITIVE_TRIANGLES)
 var a=Vector3(-width/2,0,-depth/2)
 var b=Vector3(width/2,0,-depth/2)
 var c=Vector3(width/2,0,depth/2)
 var d=Vector3(-width/2,0,depth/2)
 var e=Vector3(0,h,-depth/2)
 var f=Vector3(0,h,depth/2)
 for v in [a,e,b,d,c,f,a,d,f,a,f,e,e,f,c,e,c,b]: m.add_vertex(v)
 m.generate_normals()
 var roof_item=instance(root,m.commit(),p,col)
 var roof_material = mat(col).duplicate() as StandardMaterial3D
 roof_material.cull_mode=BaseMaterial3D.CULL_DISABLED
 roof_item.material_override=roof_material
 beam(root,p+e,p+f,0.15,col.lightened(0.16))

func building(root:Node3D,kind:String,side:int,scaffold:bool=false)->void:
 var timber=Color("#71503a") if side==0 else Color("#514032")
 var wall=Color("#a58059") if side==0 else Color("#785239")
 var roof_col=Color("#50677a") if side==0 else Color("#805032")
 var size=R.SITES[kind].size
 box(root,Vector3(0,0.14,0),Vector3(size.x+0.20,0.30,size.y+0.20),Color("#737569"))
 if scaffold:
  for x in [-size.x/2+0.15,size.x/2-0.15]:
   for z in [-size.y/2+0.15,size.y/2-0.15]:
    box(root,Vector3(x,1.20,z),Vector3(0.21,2.4,0.21),wall)
  beam(root,Vector3(-size.x/2,2.3,-size.y/2),Vector3(size.x/2,2.3,-size.y/2),0.20,timber)
  return
 if kind=="tower":
  for x in [-1.6,1.6]:
   for z in [-1.6,1.6]:
    box(root,Vector3(x,2.66,z),Vector3(0.36,5.25,0.36),timber)
  for z in [-1.55,1.55]:
   beam(root,Vector3(-1.6,0.52,z),Vector3(1.6,4.8,z),0.22,wall)
  box(root,Vector3(0,5.10,0),Vector3(4.10,0.28,4.10),wall)
  roof(root,Vector3(0,6.75,0),4.45,4.45,1.25,roof_col)
  flag(root,Vector3(1.55,5.15,1.69),side,2.1)
  return
 var ht = 3.45 if kind=="hq" else 2.60
 box(root,Vector3(0,ht/2+0.27,0),Vector3(size.x-0.70,ht,size.y-0.64),wall)
 for x in [-size.x/2+0.44,0.0,size.x/2-0.44]:
  for z in [-size.y/2+0.37,size.y/2-0.37]:
   box(root,Vector3(x,ht/2+0.29,z),Vector3(0.32,ht+0.1,0.20),timber)
 for k in range(2):
  box(root,Vector3(0,0.7+k*1.49,size.y/2-0.24),Vector3(size.x-0.58,0.21,0.21),timber)
 box(root,Vector3(0,1.27,size.y/2-0.16),Vector3(1.44,2.28,0.18),Color("#342a21"))
 roof(root,Vector3(0,ht+0.28,0),size.x+0.30,size.y+0.44,(2.25 if side==0 else 1.65),roof_col)
 flag(root,Vector3(-size.x/2+0.5,0,size.y/2+0.72),side,ht+1.5)
 if kind=="hq":
  for x in [-size.x/2-1.6,size.x/2+1.6]:
   for z in range(-5,7):
    pillar(root,Vector3(x,0.87,z),0.17,0.10,1.78,timber,5)
  for i in range(3):
   box(root,Vector3(3.10+i*0.82,0.41,size.y/2+1.27),Vector3(0.72,0.73,0.66),timber)

func mine(root:Node3D)->void:
 for i in range(18):
  var a=i*TAU/18.0
  if sin(a)>0.58 and absf(cos(a))<0.62:continue
  var p=Vector3(cos(a)*4.0,0.48,sin(a)*3.1)
  stone(root,p,Vector3(rng.randf_range(2.5,4.4),rng.randf_range(2.3,3.7),3.0),Color("#727872").darkened(rng.randf()*0.16))
 box(root,Vector3(0,1.46,2.15),Vector3(3.5,2.7,0.27),Color("#292823"))
 for x in [-1.78,1.78]:
  box(root,Vector3(x,1.5,2.45),Vector3(0.4,3.0,0.39),Color("#694a35"))
  box(root,Vector3(x,1.77,2.73),Vector3(0.3,0.45,0.23),Color("#efbd72"))
 box(root,Vector3(0,2.91,2.45),Vector3(4.15,0.4,0.55),Color("#694a35"))
 for x in [-0.46,0.46]:
  box(root,Vector3(x,0.11,4.4),Vector3(0.10,0.15,4.5),Color("#4e4b42"))
 for z in range(3,8):
  box(root,Vector3(0,0.13,z),Vector3(1.55,0.13,0.22),Color("#795c43"))

func unit(root:Node3D,kind:String,side:int)->Node3D:
 var main=Node3D.new()
 root.add_child(main)
 var cloth=R.tint(side)
 var skin=[Color("#c59b72"),Color("#7e8964"),Color("#8c855d")][side]
 var metal=Color("#899595") if side==0 else Color("#554b3b")
 var width=0.49 if kind=="worker" else (0.62 if side==0 else 0.73)
 var high=1.0 if side==0 else 1.11
 box(main,Vector3(0,1.03*high,0),Vector3(width,0.62*high,0.36),cloth.darkened(0.20))
 if kind!="worker":
  box(main,Vector3(0,1.30*high,0.02),Vector3(width+0.22,0.21,0.36),metal)
 for x in [-0.17,0.17]:
  box(main,Vector3(x,0.38,0),Vector3(0.22,0.72,0.24),Color("#3a382e"))
  box(main,Vector3(x,0.105,-0.08),Vector3(0.24,0.18,0.39),metal.darkened(0.40))
 for x in [-width*0.62,width*0.62]:
  box(main,Vector3(x,0.96*high,0),Vector3(0.19,0.5,0.24),skin.darkened(0.11))
 stone(main,Vector3(0,1.57*high,-0.026),Vector3(0.45,0.47,0.42),skin)
 if side==0:
  pillar(main,Vector3(0,1.74*high,0),0.245,0.16,0.18,metal if kind!="worker" else Color("#826d4f"))
 if kind=="fighter":
  box(main,Vector3(-0.49,1.02,0.14),Vector3(0.38,0.58,0.13),metal)
  box(main,Vector3(0.46,0.95,-0.23),Vector3(0.105,0.73,0.115),Color("#b2ad91"))
 elif kind=="worker":
  box(main,Vector3(0.36,0.76,0),Vector3(0.08,0.81,0.08),Color("#9c704a"))
 return main
