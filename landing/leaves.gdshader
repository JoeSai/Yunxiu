shader_type spatial;
render_mode cull_disabled,diffuse_lambert_wrap,specular_disabled;
uniform sampler2D brush: repeat_enable,filter_linear_mipmap_anisotropic;
uniform float gust=1.;
uniform vec3 focus=vec3(0.);
varying vec3 pos;
varying float exposure;
void vertex(){
 pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 vec3 v=pos;
 float w1=sin(TIME*1.73-v.x*.57-v.z*.31);
 float w2=sin(TIME*2.65+v.z*.76+v.x*.9);
 float flutter=sin(TIME*3.23+v.z*5.21-v.y*4.6);
 VERTEX.x+=gust*(w1*.052+w2*.023+flutter*.018*(1.-UV.y));
 VERTEX.y+=gust*(w2*.028+flutter*.017*(1.-UV.y));
 exposure=dot(NORMAL,vec3(-.53,.71,-.46));
}
void fragment(){
 vec2 p=UV*2.-1.;
 vec3 v=pos-CAMERA_POSITION_WORLD;
 float d=length(v);
 if(!IN_SHADOW_PASS && CAMERA_POSITION_WORLD.y>0.){
  vec3 sight=focus-CAMERA_POSITION_WORLD;
  float u=dot(v,sight)/max(.01,dot(sight,sight));
  if(u<.94 && (length(v-sight*clamp(u,0.,1.))<.68+d*.14 || d<1.77))discard;
 }
 // Silhouette, central fold, irregular teeth and lateral veins of one leaf.
 float x=abs(p.x+.073*(1.-p.y*p.y));
 float size=(1.-p.y*p.y)*(.86+.2*p.y)+.045*sin(p.y*21.-x*2.);
 float edge=size-x*x;
 ALPHA=clamp(edge/max(.001,fwidth(edge))+.5,0.,1.);
 ALPHA_SCISSOR_THRESHOLD=.47;
 float nerve=1.-smoothstep(.0,.07,x);
 float ribs=smoothstep(.77,1.,sin((p.y+.65*x)*19.));
 float fleck=texture(brush,pos.xz*.12+.057*pos.y).g;
 float rim=.82+.17*(1.-UV.y)+.083*nerve+.04*ribs+.073*p.x;
 float branch=texture(brush,pos.xz*.018+.024*pos.y).b;
 float gap=smoothstep(.32,.66,branch*.75+.25*fleck);
 vec3 c=COLOR.rgb*rim*(.87+.24*fleck)*mix(vec3(.78,.83,.9),vec3(1.07,1.044,1.01),gap);
 float autumn=smoothstep(.046,.19,c.r-c.g);
 float lum=dot(c,vec3(.28,.6,.12));
 c=mix(c,vec3(lum),mix(.19,.16,autumn));
 vec3 col=pow(max(c,vec3(.001)),vec3(2.2));
 float high=smoothstep(-.48,.92,exposure);
 float fog=1.-exp(-.008*max(0.,d-3.));
 ALBEDO=col*mix(vec3(.76,.8,.83),vec3(.92,.91,.84),high)*(1.-fog);
 EMISSION=(col*vec3(.23,.21,.155)*(.53+.58*high)+vec3(.011,.01,.008))*(1.-fog)+fog*vec3(.176,.184,.182);
 ROUGHNESS=1.;
}
