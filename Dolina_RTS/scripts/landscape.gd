extends RefCounted
const R=preload("res://scripts/rules.gd")
const EARTH=preload("res://shaders/earth.gdshader")
const RIVER=preload("res://shaders/river.gdshader")
var art
var rng=RandomNumberGenerator.new()

func setup(root:Node3D,a)->void:
 art=a
 rng.seed=20261206
 lighting(root)
 terrain(root)
 waterways(root)
 cover(root)
 lanes_and_camps(root)

func lighting(root:Node3D)->void:
 var sun=DirectionalLight3D.new()
 sun.rotation_degrees=Vector3(-43,-40,0)
 sun.light_color=Color("#ffe1b3")
 sun.light_energy=1.04
 sun.shadow_enabled=true
 sun.directional_shadow_max_distance=170
 sun.shadow_bias=0.19
 sun.shadow_normal_bias=0.73
 root.add_child(sun)
 var fill=WorldEnvironment.new()
 var env=Environment.new()
 env.background_mode=Environment.BG_COLOR
 env.background_color=Color("#51656a")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("#cad6c9")
 env.ambient_light_energy=0.56
 env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
 env.tonemap_exposure=0.95
 env.tonemap_white=1.7
 fill.environment=env
 root.add_child(fill)

func node_mesh(root:Node3D,mesh:Mesh,material:Material)->MeshInstance3D:
 var n=MeshInstance3D.new()
 n.mesh=mesh
 n.material_override=material
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 root.add_child(n)
 return n

func terrain(root:Node3D)->void:
 var grass=ShaderMaterial.new()
 grass.shader=EARTH
 var plane=PlaneMesh.new()
 plane.size=Vector2(360,320)
 var g=node_mesh(root,plane,grass)
 g.position.y=-0.047
 var track=ShaderMaterial.new()
 track.shader=EARTH
 track.set_shader_parameter("is_road",true)
 for i in range(R.ROADS.size()):
  var pts:Array=R.ROADS[i]
  var smooth:Array=[]
  for j in range(pts.size()-1):
   var a=pts[j]
   var b=pts[j+1]
   var c=pts[maxi(0,j-1)]
   var d=pts[mini(pts.size()-1,j+2)]
   var steps=maxi(2,ceili(a.distance_to(b)/2.0))
   for k in range(steps):
    smooth.append(a.cubic_interpolate(b,c,d,float(k)/steps))
  smooth.append(pts[-1])
  var mesh=SurfaceTool.new()
  mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
  for j in range(smooth.size()-1):
   var p:Vector2=smooth[j]
   var q:Vector2=smooth[j+1]
   var back:Vector2=smooth[maxi(0,j-1)]
   var fwd:Vector2=smooth[mini(smooth.size()-1,j+2)]
   var e1=(q-back).orthogonal().normalized()
   var e2=(fwd-p).orthogonal().normalized()
   var t1=(3.31 if i<2 else 1.86)*(1.0+sin(j*0.52+i)*0.095)
   var t2=(3.31 if i<2 else 1.86)*(1.0+sin((j+1)*0.52+i)*0.095)
   quad(mesh,[p+e1*t1,p-e1*t1,q-e2*t2,q+e2*t2],0.007+float(i)*0.007,float(j))
  node_mesh(root,mesh.commit(),track)

func quad(s:SurfaceTool,pts:Array,y:float,v:float)->void:
 var uv=[Vector2(0,v),Vector2(1,v),Vector2(1,v+1),Vector2(0,v+1)]
 for i in [0,1,2,0,2,3]:
  s.set_normal(Vector3.UP)
  s.set_uv(uv[i])
  s.add_vertex(R.world(pts[i],y))

func river_strip(root:Node3D,width:float,h:float,material:Material)->void:
 var s=SurfaceTool.new()
 s.begin(Mesh.PRIMITIVE_TRIANGLES)
 for j in range(-154,155,2):
  var z=float(j)
  var a=R.river_x(z)
  var b=R.river_x(z+2)
  var w=width+0.54*sin(z*0.23)+0.34*sin(z*0.55)
  var w2=width+0.54*sin((z+2)*0.23)+0.34*sin((z+2)*0.55)
  quad(s,[Vector2(a-w,z),Vector2(a+w,z),Vector2(b+w2,z+2),Vector2(b-w2,z+2)],h,z/2)
 node_mesh(root,s.commit(),material)

func waterways(root:Node3D)->void:
 var banks=ShaderMaterial.new()
 banks.shader=EARTH
 banks.set_shader_parameter("track_tone",Color("#837d66"))
 banks.set_shader_parameter("dry_grass",Color("#8b8b68"))
 banks.set_shader_parameter("deep_green",Color("#5c6754"))
 banks.set_shader_parameter("is_road",true)
 river_strip(root,8.0,0.046,banks)
 var water=ShaderMaterial.new()
 water.shader=RIVER
 river_strip(root,6.12,0.096,water)
 var log_col=Color("#624732")
 var bridge_col=Color("#a07850")
 for i in range(-8,9):
  var b=art.box(root,Vector3(30+float(i)*0.89,0.18,0),Vector3(0.875,0.18,6.17),bridge_col.lightened(rng.randf_range(-0.02,0.22)))
  art.skin(b,bridge_col.lightened(rng.randf_range(-0.04,0.16)),1)
 for z in [-3.02,3.02]:
  var rail=art.box(root,Vector3(30,0.95,z),Vector3(15.6,0.14,0.19),log_col)
  art.skin(rail,log_col,1)
  art.box(root,Vector3(30,0.57,z),Vector3(14.9,0.115,0.12),Color("#8e6844"))
  for i in range(-6,7,3):
   art.box(root,Vector3(30+i,0.58,z),Vector3(0.24,1.09,0.25),log_col)
   art.pillar(root,Vector3(30+i,1.18,z),0.18,0.07,0.18,Color("#a28767"))
 for x in [23.65,36.35]:
  for z in [-2.4,2.4]:
   for k in range(3):
    var pier=art.box(root,Vector3(x,0.02+k*0.12,z),Vector3(1.22-k*0.11,0.20,1.3-k*0.11),Color("#73756b").lightened(k*0.09))
    art.skin(pier,Color("#73756b").lightened(k*0.09),2)
 for z in [-85.0,85.0]:
  for i in range(-6,7,2):
   for j in [-1.4,1.0]:
    art.stone(root,Vector3(30+i,0.15,z+j),Vector3(2.4,0.22,1.8),Color("#899086"))
 for p in [Vector2(20.3,4.4),Vector2(40.5,-4.4)]:art.lantern(root,R.world(p),2.04)

func pine_foliage()->ArrayMesh:
 var st=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var start=1.44
 for t in range(7):
  var y=start+t*0.68
  var wide=lerpf(1.98,0.38,float(t)/7.0)
  for j in range(7):
   var a=j*TAU/7.0+t*.62
   var along=Vector3(cos(a),0,sin(a))
   var across=Vector3(-sin(a),0,cos(a))
   var core=Vector3(0,y+.61,0)
   var branch=wide*(1+0.12*sin(j*5.7+t))
   var tip=Vector3(0,y-.17,0)+along*branch
   var shoulder=Vector3(0,y-.08,0)+along*.56*branch
   var left=shoulder+across*wide*.32
   var right=shoulder-across*wide*.31
   var ridge=shoulder+Vector3.UP*.43
   for v in [core,left,ridge,left,tip,ridge,tip,right,ridge,right,core,ridge,core,right,left,left,right,tip]:
    st.add_vertex(v)
 var top=Vector3(0,6.83,0)
 for j in range(6):
  var a=j*TAU/6.0;var b=(j+1)*TAU/6.0
  for v in [Vector3(cos(a)*.35,5.25,sin(a)*.35),Vector3(cos(b)*.35,5.25,sin(b)*.35),top]:st.add_vertex(v)
 st.generate_normals()
 return st.commit()

func grass_mesh()->ArrayMesh:
 var st=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for j in range(7):
  var a=j*TAU/7.0
  var w=Vector3(cos(a),0,sin(a))
  var start=w*rng.randf_range(.02,.23)
  var height=rng.randf_range(.24,.56)
  for v in [start-Vector3(-w.z,0,w.x)*.06,start+Vector3(-w.z,0,w.x)*.06,start+w*.24+Vector3.UP*height]:
   st.add_vertex(v)
 st.generate_normals()
 return st.commit()

func cover(root:Node3D)->void:
 var trunk=CylinderMesh.new()
 trunk.top_radius=.11;trunk.bottom_radius=.32;trunk.height=4.46;trunk.radial_segments=7
 var greens=[Color("#344930"),Color("#3d5537"),Color("#485b38"),Color("#526444"),Color("#616f43")]
 var trunks:Array=[]
 var foliage:Array=[[],[],[],[],[]]
 var sap=FastNoiseLite.new();sap.seed=2312;sap.frequency=.05
 for cluster in R.GROVES+[Vector3(-5,-52,17),Vector3(-24,-3,15),Vector3(10,22,12),Vector3(52,15,12)]:
  var density=ceili(cluster.z*3.1)
  for j in range(density):
   var a=rng.randf()*TAU
   var dist=sqrt(rng.randf())*cluster.z
   var p=Vector2(cluster.x,cluster.y)+Vector2(cos(a),sin(a)*.89)*dist
   if R.road_distance(p)<4.0 or absf(p.x-R.river_x(p.y))<9.5 or absf(p.x)>165 or absf(p.y)>144:continue
   var skip=false
   for h in R.HQ:
    if p.distance_to(h)<31.5:skip=true
   for h in R.WOOD+R.CONTROL+R.CAMPS:
    if p.distance_to(h)<9.0:skip=true
   if skip:continue
   var factor=rng.randf_range(.56,1.35)
   var basis=Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(factor,factor,factor))
   trunks.append(Transform3D(basis,R.world(p,2.1*factor)))
   var key=clampi(int((sap.get_noise_2d(p.x,p.y)*.5+.5)*5)+rng.randi_range(-1,1),0,4)
   foliage[key].append(Transform3D(basis,R.world(p)))
 var tree=pine_foliage()
 art.batch(root,trunk,trunks,Color("#5d4632"),true,1)
 for i in range(5):art.batch(root,tree,foliage[i],greens[i],true,0)
 var grasses:Array=[[],[],[]]
 var weeds=grass_mesh()
 for j in range(4500):
  var p=Vector2(rng.randf_range(-164,164),rng.randf_range(-144,144))
  var distance=R.road_distance(p)
  if distance<1.6 or R.wet(p):continue
  if distance>11 and rng.randf()<.30:continue
  var sz=rng.randf_range(.47,1.55)
  grasses[j%3].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(sz,sz,sz)),R.world(p,.013)))
 for i in range(3):art.batch(root,weeds,grasses[i],[Color("#778049"),Color("#91904d"),Color("#536444")][i],false,0)
 var reeds:Array=[]
 for n in range(350):
  var z=rng.randf_range(-141,141)
  if absf(z)<5.4 or absf(absf(z)-85)<5.7:continue
  var p=Vector2(R.river_x(z)+(1 if n%2==0 else -1)*rng.randf_range(6.6,8.5),z)
  var fac=rng.randf_range(.76,1.5)
  reeds.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(fac,fac*2.7,fac)),R.world(p,.016)))
 art.batch(root,weeds,reeds,Color("#858756"),false,0)
 for j in range(108):
  var z=rng.randf_range(-144,144)
  if absf(z)<5 or absf(absf(z)-85.0)<5:continue
  var x=R.river_x(z)+(1 if j%2==0 else -1)*rng.randf_range(6.5,9.3)
  art.stone(root,Vector3(x,.22,z),Vector3(rng.randf_range(.85,2.6),rng.randf_range(.55,1.35),rng.randf_range(.8,2.5)),Color("#75796b").lightened(rng.randf_range(-.11,.12)))
 for j in range(175):
  var p=Vector2(rng.randf_range(-156,156),rng.randf_range(-139,139))
  if R.wet(p) or R.road_distance(p)<2.2:continue
  var sz=rng.randf_range(.15,.80)
  art.stone(root,R.world(p,.04),Vector3(sz,sz*.55,sz*1.14),Color("#8d8a71").lightened(rng.randf_range(-.15,.15)))

func lanes_and_camps(root:Node3D)->void:
 art.terrain_details(root)
 for side in range(2):
  var p=R.HQ[side]
  var turn=1 if side==0 else -1
  for k in range(3):
   art.crate(root,R.world(p+Vector2(-turn*(9.7+k*1.16),6.1)),.64+k*.12)
  art.lantern(root,R.world(p+Vector2(turn*9.5,-5.7)),2.23)
  art.lantern(root,R.world(p+Vector2(turn*8.9,6.1)),2.23)
 for side in range(2):
  var p=R.WOOD[side]
  art.lantern(root,R.world(p+Vector2(-4.4,-1.7)),1.9)
  art.crate(root,R.world(p+Vector2(-4.07,1.1)),.85)
 for p in [Vector2(-18.5,30.5),Vector2(-26,49.5),Vector2(12.6,-11.2)]:
  var pl=art.pillar(root,R.world(p,1.09),.125,.1,2.18,Color("#6b4c32"),6)
  art.skin(pl,Color("#6b4c32"),1)
  art.box(root,R.world(p+Vector2(.23,0),1.72),Vector3(.88,.29,.12),Color("#9C784e"),.48)
