shader_type spatial;
render_mode cull_disabled,diffuse_lambert_wrap,specular_disabled;
uniform sampler2D brush: repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D stamp: source_color,filter_linear_mipmap;
// Occlusion belongs to the viewing camera only. Never carve holes in the sun caster.
uniform bool camera_clearance = true;
uniform vec3 focus=vec3(0.);
uniform float gust=1.;
uniform int style=0;
varying vec3 w;
void vertex(){
 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 if(style>=4 && style<=6 || style==11){
  float t=style==11?UV.y:1.-UV.y;
  VERTEX.x+=gust*t*(sin(TIME*1.73-w.x*.57-w.z*.31)+.45*sin(TIME*2.65+w.z*.76))*(style==4?.052:.034);
 }
 if(style==9){
  VERTEX.x+=gust*UV.y*(sin(TIME*2.51-w.y*2.+w.x*1.5)*.169+.11*sin(TIME*1.6+w.x));
  VERTEX.z+=UV.y*.11*cos(w.x+TIME*3.15-w.y);
 }
}
void fragment(){
 if(!IN_SHADOW_PASS && CAMERA_POSITION_WORLD.y<0. && w.y<-.02) discard;
 vec3 rgb=COLOR.rgb;
 vec3 v=w-CAMERA_POSITION_WORLD;
 float dist=length(v);
 float sun=max(dot(normalize(v),normalize(vec3(-.31,.402,-1.))),0.);
 float warmth=pow(sun,13.);
 vec3 light=vec3(0.);
 if(camera_clearance && !IN_SHADOW_PASS && style==12 && CAMERA_POSITION_WORLD.y>0. && w.y>focus.y+.8){
  vec3 sight=focus-CAMERA_POSITION_WORLD;
  float u=dot(v,sight)/max(.01,dot(sight,sight));
  if(u<.96 && (dist<2.8 || length(v-sight*u)<1.23+dist*.22)) discard;
 }
 if(style>=4 && style<=6){
  vec4 o=texture(stamp,UV);
  ALPHA=o.a*(IN_SHADOW_PASS ? 1. : smoothstep(.3,1.35,dist));
  if(camera_clearance && !IN_SHADOW_PASS && style==4 && CAMERA_POSITION_WORLD.y>0.){
   vec3 sight=focus-CAMERA_POSITION_WORLD;
   float near_t=dot(v,sight)/max(.01,dot(sight,sight));
   float radius=length(v-sight*clamp(near_t,0.,1.));
   if(near_t<1.04 && (radius<1.15+dist*.19 || dist<2.15)) discard;
  }
  ALPHA_SCISSOR_THRESHOLD=.45;
  rgb*=.86+.2*o.r;
  vec3 N=normalize(vec3(.29*(UV.x-.5),1.,.37*(o.r-.56)));
  if(style!=4) NORMAL=normalize((VIEW_MATRIX*vec4(N,0.)).xyz);
  if(style==4){
   light=vec3(.09,.096,.04)*(.25+warmth*.72)+vec3(.116,.063,.024)*smoothstep(.39,.69,rgb.r-rgb.g*.45);
  }else{
   light=vec3(.134,.14,.044)*pow(max(1.-UV.y,.0),1.25)*(.47+.65*warmth);
   rgb*=1.-.28*UV.y;
  }
 }else if(style==11||style==9){
  light=vec3(.95,.73,.39);
 }else{
  vec3 n=texture(brush,UV*.47).rgb-.5;
  if(style==2||style==12){rgb*=1.+n.g*.77+n.r*.24;}
  else if(style==8){
   vec3 rock=texture(brush,vec2(w.y*.035+w.z*.011,w.x*.0067+w.z*.0043)).rgb-.5;
   float stain=texture(brush,w.xz*.036+vec2(.008*w.y,.0)).r-.5;
   float grain=texture(brush,w.xz*.27+w.y*.18).r-.5;
   rgb*=1.+.38*stain+.35*grain+.32*rock.g+.48*rock.r;
  }else{rgb*=1.+.51*n.r+.21*(texture(brush,w.xz*.23+w.y*.31).r-.5);}
  if(!FRONT_FACING){NORMAL=-NORMAL;}
 }
 float height=max(0.,w.y);
 float valley=exp(-height*.052);
 float band=exp(-pow(abs(w.y-15.+sin(w.z*.064)*2.4)*.12,2.));
 float fog=1.-exp(-max(0.,dist-18.)*(.00138+valley*.0017+.000007*min(dist,380.)+band*.00066));
 vec3 tint=mix(vec3(.046,.147,.216),vec3(.47,.622,.72),smoothstep(107.,518.,dist));
 tint=mix(tint,vec3(.915,.637,.381),warmth*.43);
 tint+=vec3(.33,.24,.16)*pow(sun,85.);
 vec3 pigment=pow(max(rgb,vec3(.001)),vec3(2.2));
 if(style==3)light=vec3(1.2,.73,.31);
 if(style==3 && w.z < -50.) light*=.37;
 if(style==11){light=vec3(.22,.17,.07);pigment*=.62;}
 ALBEDO=pigment*(1.-fog);
 EMISSION=pigment*light*(1.-fog)+tint*fog;
 float falloff=smoothstep(34.,125.,dist)*(1.-smoothstep(290.,510.,dist));
 float plume=texture(brush,vec2(.002*w.x+.002*w.z-TIME*.00072,.012*w.y)).r;
 float ribbons=smoothstep(.265,.71,plume)*exp(-pow(abs(height-15.2-5.2*sin(w.z*.051)-w.x*.022)*.12,2.));
 float layer=falloff*(ribbons*.215+.089*valley);
 vec3 dir=normalize(v);
 float beam=texture(brush,vec2((dir.x+.31)/max(.13,.66-dir.y)*.136,.46)).r;
 float scatter=smoothstep(.365,.675,beam)*pow(sun,24.)*smoothstep(9.,124.,dist);
 EMISSION+=scatter*vec3(.107,.059,.016);
 if(style==4){ALBEDO=mix(ALBEDO,vec3(dot(ALBEDO,vec3(.28,.64,.08))),.132);}
 
 ALBEDO*=1.-layer;
 EMISSION=mix(EMISSION,mix(vec3(.39,.549,.627),vec3(1.,.7,.408),warmth),layer);
 ROUGHNESS=1.;
}
