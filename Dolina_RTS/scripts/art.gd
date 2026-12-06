extends RefCounted
const R = preload("res://scripts/rules.gd")
const LAND=preload("res://scripts/landscape.gd")
const SURFACE=preload("res://shaders/surface.gdshader")
var mats = {}
var skins = {}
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
 if size.x>0.85:skin(it,col,2)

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
 LAND.new().setup(root,self)

func surface_mat(color:Color,kind:int)->ShaderMaterial:
 var key=color.to_html()+str(kind)
 if not skins.has(key):
  var material=ShaderMaterial.new()
  material.shader=SURFACE
  material.set_shader_parameter("pigment",color)
  material.set_shader_parameter("material_type",kind)
  skins[key]=material
 return skins[key]

func skin(n:MeshInstance3D,color:Color,kind:int)->void:
 n.material_override=surface_mat(color,kind)

func crate(root:Node3D,p:Vector3,w:float)->void:
 var wood=Color("#886646")
 var it=box(root,p+Vector3(0,w*.5,0),Vector3(w,w,w),wood)
 skin(it,wood,1)
 for x in [-.42,.42]:
  box(root,p+Vector3(w*x,w*.49,w*.509),Vector3(w*.12,w*.96,w*.055),wood.lightened(.13))
  box(root,p+Vector3(w*x,w*1.01,0),Vector3(w*.12,w*.055,w*.96),wood.lightened(.13))
 beam(root,p+Vector3(-.43*w,.10*w,w*.52),p+Vector3(.43*w,.92*w,w*.52),w*.1,wood.darkened(.24))

func lantern(root:Node3D,p:Vector3,h:float,post:bool=true)->void:
 if post:
  var n=pillar(root,p+Vector3(0,h/2,0),.105,.075,h,Color("#654731"))
  skin(n,Color("#654731"),1)
  beam(root,p+Vector3(0,h-.3,0),p+Vector3(.46,h,0),.105,Color("#48362a"))
 var center=p+Vector3(.35,h-.20,0)
 var glow=box(root,center,Vector3(.17,.28,.16),Color("#ffd38b"))
 var gm=StandardMaterial3D.new()
 gm.albedo_color=Color("#ffd18b");gm.emission_enabled=true
 gm.emission=Color("#f9a956");gm.emission_energy_multiplier=1.15
 glow.material_override=gm
 box(root,center+Vector3(0,.17,0),Vector3(.23,.075,.22),Color("#3c3528"))
 box(root,center-Vector3(0,.17,0),Vector3(.22,.067,.21),Color("#3c3528"))
 var lamp=OmniLight3D.new()
 lamp.position=center
 lamp.light_color=Color("#ffb35f")
 lamp.light_energy=1.38
 lamp.omni_range=4.6
 lamp.omni_attenuation=1.32
 root.add_child(lamp)

func batch(root:Node3D,mesh:Mesh,items:Array,col:Color,shadows:bool=true,material_kind:int=-1)->void:
 var multi=MultiMesh.new()
 multi.transform_format=MultiMesh.TRANSFORM_3D
 multi.mesh=mesh
 multi.instance_count=items.size()
 for i in range(items.size()): multi.set_instance_transform(i,items[i])
 var node=MultiMeshInstance3D.new()
 node.multimesh=multi
 node.material_override=surface_mat(col,material_kind) if material_kind>=0 else mat(col)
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
 skin(roof_item,col,0)
 beam(root,p+e,p+f,0.15,col.lightened(0.16))
 for side in [-1,1]:
  beam(root,p+Vector3(side*width*.5,.025,-depth*.51),p+Vector3(side*width*.5,.025,depth*.51),.18,col.darkened(.22))
  for k in range(1,7):
   var frac=float(k)/7
   var line=p+Vector3(side*width*.5*frac,h*(1.0-frac)+.062,0)
   var shade=col.lightened(.12) if k%2 else col.darkened(.12)
   box(root,line,Vector3(.085,.06,depth*.995),shade)
   for j in range(1,maxi(2,roundi(depth/.86))):
    var z=-depth*.5+(float(j)+(.29 if k%2 else 0.0))*.85
    if z>depth*.41:continue
    var dx=side*width*.5/7.0
    var dy=-h/7.0
    beam(root,line+Vector3(-dx*.06,-dy*.06,z),line+Vector3(dx*.87,dy*.87,z),.025,col.darkened(.22))

func building(root:Node3D,kind:String,side:int,scaffold:bool=false)->void:
 var timber=Color("#71503a") if side==0 else Color("#514032")
 var wall=Color("#a58059") if side==0 else Color("#785239")
 var roof_col=Color("#50677a") if side==0 else Color("#805032")
 var size=R.SITES[kind].size
 var slab=box(root,Vector3(0,0.14,0),Vector3(size.x+0.20,0.30,size.y+0.20),Color("#737569"))
 skin(slab,Color("#737569"),2)
 if scaffold:
  for x in [-size.x/2+0.15,size.x/2-0.15]:
   for z in [-size.y/2+0.15,size.y/2-0.15]:
    box(root,Vector3(x,1.20,z),Vector3(0.21,2.4,0.21),wall)
  beam(root,Vector3(-size.x/2,2.3,-size.y/2),Vector3(size.x/2,2.3,-size.y/2),0.20,timber)
  return
 if kind=="tower":
  for x in [-1.6,1.6]:
   for z in [-1.6,1.6]:
    var column=box(root,Vector3(x,2.66,z),Vector3(0.36,5.25,0.36),timber)
    skin(column,timber,1)
    var pier=box(root,Vector3(x,.41,z),Vector3(.71,.55,.72),Color("#7e7c68"))
    skin(pier,Color("#7e7c68"),2)
  for z in [-1.55,1.55]:
   beam(root,Vector3(-1.6,0.52,z),Vector3(1.6,4.8,z),0.22,wall)
  box(root,Vector3(0,5.10,0),Vector3(4.10,0.28,4.10),wall)
  for z in [-1.85,1.85]:
   box(root,Vector3(0,5.9,z),Vector3(3.83,.14,.12),timber)
   for x in [-1.64,-.83,0,.83,1.64]:
    box(root,Vector3(x,5.51,z),Vector3(.16,.82,.16),wall)
  for i in range(14):
   box(root,Vector3(1.02,.37+i*.331,1.98),Vector3(.52,.095,.15),wall)
  lantern(root,Vector3(1.6,4.94,1.69),1.25,false)
  roof(root,Vector3(0,6.75,0),4.45,4.45,1.25,roof_col)
  flag(root,Vector3(1.55,5.15,1.69),side,2.1)
  return
 var ht = 3.45 if kind=="hq" else 2.60
 var body=box(root,Vector3(0,ht/2+0.27,0),Vector3(size.x-0.70,ht,size.y-0.64),wall)
 skin(body,wall,1)
 for z in [-size.y*.5+.28,size.y*.5-.28]:
  if side==0:
   for j in range(ceili(size.x/.39)-1):
    var x=-size.x*.5+.47+j*.39
    box(root,Vector3(x,ht*.50+.36,z),Vector3(.031,ht-.43,.038),timber.lightened(.05))
  else:
   for j in range(8):
    var y=.44+j*(ht-.38)/8
    var round_log=box(root,Vector3(0,y,z),Vector3(size.x-.42,.15,.13),timber.lightened(j%3*.065))
    skin(round_log,wall.darkened(.11+(j%3)*.06),1)
  for j in range(ceili(size.x/.92)):
   var x=-size.x*.5+.47+j*.92
   var col=Color("#7d7a65").lightened((j%3)*.065)
   var footing=box(root,Vector3(x,.31,z),Vector3(.83,.37,.31),col,0)
   skin(footing,col,2)
 for side_wall in [-1,1]:
  for z in [-1.28,1.3]:
   var x=side_wall*(size.x*.5-.24)
   box(root,Vector3(x,ht*.62,z),Vector3(.19,.62,.56),Color("#43392c"))
   box(root,Vector3(x+side_wall*.11,ht*.62,z),Vector3(.024,.42,.34),Color("#d49f62"))
 for x in [-size.x/2+0.44,0.0,size.x/2-0.44]:
  for z in [-size.y/2+0.37,size.y/2-0.37]:
   box(root,Vector3(x,ht/2+0.29,z),Vector3(0.32,ht+0.1,0.20),timber)
 for k in range(2):
  box(root,Vector3(0,0.7+k*1.49,size.y/2-0.24),Vector3(size.x-0.58,0.21,0.21),timber)
 box(root,Vector3(0,1.27,size.y/2-0.16),Vector3(1.44,2.28,0.18),Color("#342a21"))
 for x in [-.84,.84]:
  var doorpost=box(root,Vector3(x,1.35,size.y*.5-.04),Vector3(.22,2.62,.24),timber)
  skin(doorpost,timber,1)
  lantern(root,Vector3(x*1.6,0.0,size.y*.5+.20),1.93,false)
 beam(root,Vector3(-.96,2.56,size.y*.5-.03),Vector3(.96,2.56,size.y*.5-.03),.26,timber)
 roof(root,Vector3(0,ht+0.28,0),size.x+0.30,size.y+0.44,(2.25 if side==0 else 1.65),roof_col)
 flag(root,Vector3(-size.x/2+0.5,0,size.y/2+0.72),side,ht+1.5)
 if kind=="hq":
  for x in [-size.x/2-1.6,size.x/2+1.6]:
   for z in range(-5,7):
    pillar(root,Vector3(x,0.87,z),0.17,0.10,1.78,timber,5)
  for i in range(3):
   crate(root,Vector3(3.0+i*.93,0,size.y*.5+1.28),.54+i*.12)
  if side==0:
   roof(root,Vector3(-4.55,.61,-size.y*.5-2.65),3.0,3.8,1.48,Color("#a49574"))
  else:
   for i in range(7):
    var x=-size.x*.47+i*size.x*.15
    var fang=pillar(root,Vector3(x,ht+1.41,-size.y*.5-.13),.18,.014,.68,Color("#b09a72"),5)
    fang.rotation.z=(i-3)*.13

func mine(root:Node3D)->void:
 for i in range(18):
  var a=i*TAU/18.0
  if sin(a)>0.58 and absf(cos(a))<0.62:continue
  var p=Vector3(cos(a)*4.0,0.48,sin(a)*3.1)
  stone(root,p,Vector3(rng.randf_range(2.5,4.4),rng.randf_range(2.3,3.7),3.0),Color("#727872").darkened(rng.randf()*0.16))
 for i in range(10):
  var row=float(i/5)
  var x=float(i%5-2)*1.12
  var y=1.92+row*.43
  var z=-1.52+row*2.35+sin(x)*.25
  stone(root,Vector3(x,y,z),Vector3(2.40,2.22-row*.43,2.32),Color("#666a61").lightened(rng.randf()*0.13))
 box(root,Vector3(0,1.46,2.15),Vector3(3.5,2.7,0.27),Color("#292823"))
 for x in [-1.78,1.78]:
  var post=box(root,Vector3(x,1.5,2.45),Vector3(0.4,3.0,0.39),Color("#694a35"))
  skin(post,Color("#694a35"),1)
  lantern(root,Vector3(x-.31,0,2.65),1.98,false)
  beam(root,Vector3(x,2.44,2.66),Vector3(x*.62,2.91,2.66),.16,Color("#9a7550"))
 crate(root,Vector3(2.84,0,3.38),.72)
 crate(root,Vector3(3.65,0,2.92),.55)
 for i in range(10):
  var z=rng.randf_range(3.1,5.7)
  stone(root,Vector3(rng.randf_range(-4.6,-2.8),.16,z),Vector3(.44+rng.randf()*.51,.44,.54),Color("#77756d"))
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
