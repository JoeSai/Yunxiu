shader_type spatial;
render_mode cull_disabled,diffuse_lambert_wrap,specular_disabled;
uniform sampler2D brush: repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D stamp: source_color,filter_linear_mipmap;
// Occlusion belongs to the viewing camera only. Never carve holes in the sun caster.
uniform bool camera_clearance = true;
uniform vec3 focus=vec3(0.);
uniform float gust=1.;
uniform int style=0;
uniform bool airborne=false;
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
uniform bool built_quay=false;
void fragment(){
 // Cut the old terrain and vegetation back from the rooms, even in shadow passes.
 if(built_quay){
  vec2 q=w.xz-vec2(43.,-46.5);
  bool apron=(abs(q.x)<2.29 && q.y> -22.54 && q.y< -20.) || (q.x>-31.49 && q.x<16.99 && q.y> -20.18 && q.y<18.38) ||
      (abs(q.x)<6.33 && q.y>18.36 && q.y<24.28);
  if(apron && w.y>1.49 && w.y<18.2)discard;
 }
 if(!IN_SHADOW_PASS && CAMERA_POSITION_WORLD.y<0. && w.y<-.02) discard;
 vec3 rgb=COLOR.rgb;
 vec3 v=w-CAMERA_POSITION_WORLD;
 float dist=length(v);
 float sun=max(dot(normalize(v),normalize(vec3(-.25,.30,-1.))),0.);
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
   // A darker, broken underside and bent normals tie overlapping planes
   // into a single canopy, while each stamped leaf keeps its own value.
   vec2 wood=vec2(w.x+.54*w.z,w.y-.37*w.z+.11*w.x);
   vec3 bough=texture(brush,wood*vec2(.031,.049)).rgb;
   vec3 chip=texture(brush,wood*vec2(.154,.233)).rgb;
   float blade=clamp(o.r*.88+.13,0.,1.);
   vec3 normal=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
   vec2 curve=(UV-vec2(.5,.5))*vec2(1.,-1.);
   vec2 facet=vec2(.46*curve.x,.29*curve.y)+.35*(bough.rg-.5)+.21*(chip.gb-.5);
   normal=normalize(mix(normal,vec3(facet.x,.89,facet.y),.33)+vec3(.33*(blade-.65),.16*curve.y,.24*(chip.r-.5)));
   NORMAL=normalize((VIEW_MATRIX*vec4(normal,0.)).xyz);
   float soft=smoothstep(.18,.86,.4*bough.r+.26*chip.b+.34*blade+.19*curve.y);
   float value=dot(rgb,vec3(.282,.60,.118));
   float red=smoothstep(.02,.22,rgb.r-rgb.g);
   vec3 grey=vec3(value);
   vec3 green=mix(rgb*vec3(1.18,.91,.87),grey*vec3(1.06,.991,.88),.39);
   vec3 amber=mix(rgb*vec3(.97,.93,.76),grey*vec3(1.24,1.06,.84),.39);
   rgb=mix(green,amber,red);
   rgb*=mix(vec3(.705,.778,.78),vec3(1.23,1.13,1.04),soft);
   float facing=clamp(dot(normal,normalize(vec3(-.295,.372,-1.))),0.,1.);
   float edge=pow(max(.87-UV.y,0.),1.7);
   light=vec3(.105,.121,.095)+vec3(.345,.214,.084)*(facing+.41*warmth)*edge+
    vec3(.057,.041,.016)*soft;
  }else{
   light=vec3(.134,.14,.044)*pow(max(1.-UV.y,.0),1.25)*(.47+.65*warmth);
   rgb*=1.-.28*UV.y;
   float straw=dot(rgb,vec3(.28,.61,.11));
   rgb=mix(rgb*vec3(1.04,.94,.87),vec3(straw)*vec3(1.074,.972,.81),.32);
  }
 }else if(style==11||style==9){
  rgb=mix(rgb,vec3(dot(rgb,vec3(.32,.56,.12)))*vec3(1.19,.99,.81),.34);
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
  if(airborne && (style==0 || style==1 || style==8) && dist<76.){
   // Rain stains and broken bedding follow world-space cliffs. Restrict
   // the wash to steep stone faces and leave flat paths and greenery alone.
   vec3 nw=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
   float steep=1.-smoothstep(.42,.78,abs(nw.y));
   float gray=1.-smoothstep(.09,.25,max(rgb.r,max(rgb.g,rgb.b))-min(rgb.r,min(rgb.g,rgb.b)));
   float stone=steep*gray*(1.-smoothstep(36.,74.,dist));
   float plane=w.x*.81+w.z*.72;
   vec2 bed=vec2(plane,w.y+.16*plane);
   vec3 veins=texture(brush,bed*vec2(.009,.012)).rgb;
   vec3 striae=texture(brush,(bed.yx+vec2(1.32,.89)*veins.rg)*vec2(.006,.0125)).rgb;
   float run=texture(brush,(bed+1.25*veins.gb)*vec2(.014,.027)).g;
   float layer=.63*striae.r+.22*striae.b+.15*run;
   float ledge=smoothstep(.32,.54,layer)+.34*smoothstep(.56,.65,run);
   float shade=smoothstep(.34,.62,.62*veins.b+.38*run);
   vec3 strata=vec3(.64,.74,.83)+vec3(.34,.27,.203)*ledge;
   vec3 stain=mix(strata,vec3(.44,.61,.51),smoothstep(.46,.71,veins.g)*pow(1.-shade,2.));
   rgb*=mix(vec3(1.),stain*(.82+.32*shade),stone*.47);
   // A narrow band of darker wet strata at the waterline.
   float wet=1.-smoothstep(.22,1.20,w.y-.32*(run-.46));
   rgb*=mix(vec3(1.),vec3(.59,.72,.81),wet*stone*.71);
  }
 }
 if(style<=3 || style==8 || style==12){
  float luma=dot(rgb,vec3(.29,.59,.12));
  float grass=smoothstep(.003,.123,rgb.g-rgb.b)*smoothstep(-.069,.032,rgb.g-rgb.r);
  float vermilion=smoothstep(.018,.176,rgb.r-rgb.g);
  rgb=mix(rgb,vec3(luma)*vec3(1.176,1.008,.821),vermilion*.363);
  rgb=mix(rgb,rgb*vec3(1.05,.931,.886)*.56+vec3(luma)*vec3(.465,.425,.369),grass);
  if(style==8 || style==0){
   vec2 plane=vec2(.85*w.x+.66*w.z,w.y+.113*w.x-.138*w.z);
   float mica=texture(brush,plane*vec2(.039,.053)).b;
   float vein=texture(brush,plane.yx*vec2(.006,.032)+.042*mica).r;
   float close=1.-smoothstep(44.,112.,dist);
   vec3 stoneNW=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
   float cliff=(1.-smoothstep(.55,.91,abs(stoneNW.y)))*(1.-grass);
   rgb*=mix(vec3(1.),vec3(1.05,.992,.926)*(.754+.294*vein+.194*mica),cliff*close);
   float moss=smoothstep(.568,.773,mica*.43+vein*.57);
   rgb=mix(rgb,rgb*vec3(.862,.858,.678),moss*cliff*close);
  }
 }
 float height=max(0.,w.y);
 float valley=exp(-height*.052);
 float band=exp(-pow(abs(w.y-15.+sin(w.z*.064)*2.4)*.12,2.));
 float fog=1.-exp(-max(0.,dist-9.)*(.00131+valley*.00149+.000007*min(dist,380.)+band*.00066));
 vec3 tint=mix(vec3(.124,.169,.176),vec3(.514,.613,.636),smoothstep(107.,518.,dist));
 tint=mix(tint,vec3(.969,.693,.433),warmth*.384);
 tint+=vec3(.33,.24,.16)*pow(sun,85.);
 vec3 pigment=pow(max(rgb,vec3(.001)),vec3(2.2));
 if(style==3)light=vec3(.93,.65,.31);
 if(style==3 && w.z < -50.) light*=.37;
 if(style==11){light=vec3(.22,.17,.07);pigment*=.62;}
 ALBEDO=pigment*(1.-fog);
 EMISSION=pigment*light*(1.-fog)+tint*fog;
 float falloff=smoothstep(34.,125.,dist)*(1.-smoothstep(290.,510.,dist));
 float plume=texture(brush,vec2(.002*w.x+.002*w.z-TIME*.00072,.012*w.y)).r;
 float ribbons=smoothstep(.265,.71,plume)*exp(-pow(abs(height-21.2-5.2*sin(w.z*.051)-w.x*.022)*.12,2.));
 float breath=smoothstep(.413,.752,texture(brush,w.xz*.019-vec2(.001,.00046)*TIME).r);
 float wisp=breath*exp(-.45*abs(w.y-2.6-1.7*plume));
 float layer=falloff*(ribbons*.202+.048*valley)+wisp*smoothstep(21.,86.,dist)*.087;
 vec3 dir=normalize(v);
 float beam=texture(brush,vec2((dir.x+.31)/max(.13,.66-dir.y)*.136,.46)).r;
 float scatter=smoothstep(.365,.675,beam)*pow(sun,24.)*smoothstep(9.,124.,dist);
 EMISSION+=scatter*vec3(.18,.085,.026);
 if(style==4){ALBEDO=mix(ALBEDO,vec3(dot(ALBEDO,vec3(.28,.64,.08))),.132);}
 
 float cloud=smoothstep(-.52,.43,sin(w.z*.121+.8)+.44*sin(w.x*.195)+.26*cos(w.x*.13+w.z*.06));
 vec3 shade=mix(vec3(.729,.765,.831),vec3(1.09,1.045,.996),cloud);
 ALBEDO*=shade*(1.-layer);
 EMISSION+=pigment*vec3(.093,.05,.01)*cloud*(1.-fog);
 
 EMISSION=mix(EMISSION,mix(vec3(.376,.479,.486),vec3(1.,.742,.472),warmth),layer);
 ROUGHNESS=1.;
}
