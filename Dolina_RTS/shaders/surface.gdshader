shader_type spatial;
render_mode cull_disabled;
uniform vec4 pigment : source_color = vec4(0.45,0.35,0.22,1.0);
uniform int material_type = 0;
varying vec3 coord;
float hash31(vec3 p){return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);}
float grain(vec3 p){
 vec3 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);
 float a=mix(hash31(i),hash31(i+vec3(1,0,0)),f.x);
 float b=mix(hash31(i+vec3(0,1,0)),hash31(i+vec3(1,1,0)),f.x);
 float c=mix(hash31(i+vec3(0,0,1)),hash31(i+vec3(1,0,1)),f.x);
 float d=mix(hash31(i+vec3(0,1,1)),hash31(i+vec3(1,1,1)),f.x);
 return mix(mix(a,b,f.y),mix(c,d,f.y),f.z);
}
void vertex(){coord=VERTEX;}
void fragment(){
 float detail=grain(coord*14.75);
 float base=grain(coord*2.1);
 if (material_type==1){
  float fiber=grain(coord*vec3(15.0,0.96,12.0));
  float rings=grain(coord*vec3(6.6,0.45,7.8));
  ALBEDO=pigment.rgb*(0.63+0.52*fiber+0.28*rings+0.11*detail);
  ROUGHNESS=0.93;
 }else if (material_type==2){
  float moss=smoothstep(0.59,0.83,base*0.77+0.23*detail);
  ALBEDO=mix(pigment.rgb*(0.70+0.42*base+0.18*detail),vec3(0.23,0.29,0.16),moss*0.60);
  ROUGHNESS=0.98;
 }else{
  ALBEDO=pigment.rgb*(0.80+0.38*base+0.12*detail);
  ROUGHNESS=0.89;
 }
}
