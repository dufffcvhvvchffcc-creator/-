shader_type spatial;
render_mode cull_disabled;
uniform vec3 deep : source_color = vec3(0.055,0.118,0.154);
uniform vec3 shallow : source_color = vec3(0.101,0.211,0.224);
uniform vec3 foam : source_color = vec3(0.51,0.61,0.58);
varying vec3 world_p;
float hash21(vec2 p){return fract(sin(dot(p,vec2(43.2,257.3)))*45758.453);}
float n2(vec2 p){
 vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);
}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 NORMAL=normalize((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz);
 vec2 p=world_p.xz;
 float side=abs(UV.x*2.0-1.0);
 vec2 move=vec2(p.x*0.53,p.y*1.45-TIME*1.42);
 float flow=n2(move)+n2(move*vec2(1.7,1.15)+vec2(32.3,1.1))*0.31;
 float ripple=sin(p.y*6.4-p.x*1.72-TIME*3.4+10.0*n2(move*0.61));
 float bank=smoothstep(0.54,0.96,side);
 float shallows=0.44*pow(max(0.0,cos((p.y+85.0)*3.14159/85.0)),23.0);
 vec3 water=mix(deep,shallow,max(bank,shallows));
 water*=0.78+0.33*flow+0.027*ripple;
 float streak=smoothstep(0.86,1.13,flow)*smoothstep(0.31,0.85,ripple);
 float shore=smoothstep(0.81,0.97,side)*streak;
 ALBEDO=mix(water,foam,max(0.48*shore,0.29*streak*(0.3+shallows)));
 ROUGHNESS=0.33+0.20*bank;
 SPECULAR=0.49;
}
