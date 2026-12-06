shader_type spatial;
render_mode cull_disabled;
uniform bool is_road = false;
uniform vec3 deep_green : source_color = vec3(0.12,0.17,0.087);
uniform vec3 dry_grass : source_color = vec3(0.27,0.26,0.137);
uniform vec3 stone_tone : source_color = vec3(0.19,0.194,0.145);
uniform vec3 track_tone : source_color = vec3(0.29,0.205,0.125);
varying vec3 world_p;
float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float n2(vec2 p){
 vec2 i=floor(p),f=fract(p);
 f=f*f*(3.0-2.0*f);
 return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);
}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 NORMAL=normalize((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz);
 vec2 p=world_p.xz;
 float region=n2(p*0.055)*0.63+n2(p*0.24)*0.26+n2(p*0.68)*0.11;
 float grit=n2(p*4.8);
 float pebble=n2(p*10.0);
 float patches=smoothstep(0.60,0.84,n2(p*1.52)*0.75+0.25*grit);
 vec3 turf=mix(deep_green,dry_grass,smoothstep(0.24,0.77,region));
 turf=mix(turf,stone_tone,patches*0.65);
 turf*=0.80+0.38*grit+0.12*pebble;
 vec3 dirt=track_tone*(0.83+0.21*grit+0.12*n2(p*0.8)+0.1*pebble);
 float tire=abs(abs(UV.x-0.5)-0.165);
 dirt*=0.89+0.14*smoothstep(0.018,0.10,tire);
 dirt=mix(dirt,stone_tone,patches*0.23);
 float outside=abs(UV.x-0.5)*2.0;
 float edge=smoothstep(0.50,0.95,outside+(n2(p*2.7)-0.42)*0.2);
 ALBEDO=is_road?mix(dirt,turf,edge):turf;
 ROUGHNESS=0.94;
}
