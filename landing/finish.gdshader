shader_type spatial;
render_mode cull_disabled,diffuse_lambert_wrap,specular_disabled;
uniform sampler2D pigment:repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 loc;
varying float kind;
void vertex(){
 loc=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 kind=round(COLOR.a*255.);
 if(kind==4.){
  VERTEX.x+=.022*sin(loc.x*1.7+TIME*2.1+loc.z*.83);
  VERTEX.y+=.019*sin(loc.z*2.2+TIME*1.7+loc.x*.27);
 }
}
void fragment(){
 if(!FRONT_FACING) NORMAL=-NORMAL;
 if(!IN_SHADOW_PASS && CAMERA_POSITION_WORLD.y<0. && loc.y<-.02) discard;
 float k=round(kind);
 if(!IN_SHADOW_PASS && k==8. && distance(loc,CAMERA_POSITION_WORLD)<1.85)discard;
 float h=loc.y-1.72;
 vec3 n=abs((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
 vec2 p=vec2(n.x>n.z?loc.z:loc.x,loc.y);
 if(n.y>.63)p=loc.xz;
 vec3 wash=texture(pigment,p*vec2(.054,.041)).rgb;
 vec3 fine=texture(pigment,p*vec2(.19,.27)).rgb;
 vec3 runs=texture(pigment,p.yx*vec2(.011,.083)).rgb;
 float low=1.-smoothstep(-.15,.77,h-.53*(wash.g-.5));
 float damp=smoothstep(.37,.66,.62*wash.b+.38*fine.r);
 vec3 rgb=COLOR.rgb;
 vec3 light=vec3(.062,.048,.031);
 float gr=texture(pigment,p*.66).b;
 float stains=smoothstep(.44,.63,.31*wash.g+.29*gr+.40*fine.b);
 float patina=clamp((stains-.18)*1.6,0.,1.);
 if(k==0.|| k==8.){
  vec3 fibre=texture(pigment,p*vec2(.017,.25)).rgb;
  float line=mix(.67*runs.b+.33*runs.g,fibre.r,n.y);
  float terrace=smoothstep(.16,.51,abs(h-3.4));
  float peel=smoothstep(.54,.69,.54*line+.18*gr+.28*wash.g);
  rgb*=.46+.18*wash.r+.73*line+.13*fine.b;
  rgb*=1.-.27*stains;
  rgb=mix(rgb,vec3(.55,.505,.407),peel*.32);
  rgb*=.92+.07*terrace;
  rgb*=mix(vec3(.62,.68,.54),vec3(1.),smoothstep(-.05,.72,h-.17*gr));
  if(k==8.){
   float flute=texture(pigment,p.yx*vec2(.032,.35)+.009*fine.rb).g;
   rgb=mix(rgb*vec3(.69,.68,.65),rgb*1.14,smoothstep(.27,.70,flute));
   rgb=mix(rgb,vec3(.28,.29,.163),.58*patina);
  }
 }else if(k==1.){
  rgb*=.57+.34*wash.r+.22*fine.b+.13*runs.g;
  rgb*=.84+.28*gr;
  rgb=mix(rgb,rgb*vec3(.58,.51,.42),smoothstep(.49,.7,mix(wash.r,fine.b,.34))*.67);
  rgb*=mix(vec3(.83,.83,.72),vec3(1.),damp);
  vec2 path=loc.xz-vec2(43.,-46.5);
  float lane=smoothstep(2.64,3.96,abs(path.x))*smoothstep(7.35,10.1,abs(path.y)+.36*wash.b);
  float rim=1.-smoothstep(.0,.5,abs(abs(path.y)-4.32));
  float grime=smoothstep(.29,.67,.4*gr+.22*fine.g+.38*wash.b);
  rgb=mix(rgb,rgb*vec3(.51,.48,.34),.94*grime*max(lane,rim));
  rgb*=mix(vec3(.50,.56,.58),vec3(1.),smoothstep(.19,1.68,loc.y+.35*(wash.b-.5)));
 }else if(k==3.){
  vec2 uv=vec2(p.x+.09*wash.r,p.y+.08*wash.b);
  float grime=texture(pigment,uv*.084).g;
  rgb*=.49+.48*wash.g+.27*fine.r+.17*gr;
  rgb=mix(rgb,vec3(.33,.334,.198),smoothstep(.56,.83,.63*grime+.37*gr)*.55);
  rgb*=vec3(.88,.938,.993);
 }else if(k==6.){
  float streak=smoothstep(.32,.78,runs.g*.47+wash.r*.53);
  rgb*=.49+.23*wash.b+.195*streak+.175*fine.r;
  rgb*=1.-.19*smoothstep(.5,.74,mix(wash.b,runs.r,.67));
  float eave=max(smoothstep(2.19,2.9,h)*(1.-smoothstep(3.,3.7,h)),smoothstep(4.62,5.88,h));
  rgb*=1.-.28*eave;
  rgb=mix(rgb,vec3(.47,.398,.27),low*.72);
  rgb=mix(rgb,vec3(.42,.375,.295),stains*(.19+.28*eave+.19*low));
 }else if(k==5.){
  rgb*=.76+.23*wash.r+.19*fine.r;
  light+=vec3(.225,.134,.061);
 }else if(k==2.){
  // Candlelight falls off along the ribs and on the oblique faces of silk.
  float face=abs(dot(NORMAL,VIEW));
  float paper=.94+.10*(gr-.5)+.17*(fine.r-.5)+.04*sin(TIME*3.1+loc.x*1.3);
  light+=vec3(2.18,1.29,.67)*paper*(.49+.81*face*face)*(1.-.36*n.y);
  rgb*=mix(vec3(.89,.786,.67),vec3(1.03,1.,.995),face);
 
 }else if(k==9.){
  float d=length(loc.xz-vec2(44.76,-52.056));
  float crest=pow(max(0.,sin(d*68.-TIME*7.3)),5.);
  light+=vec3(.64,.82,.75)*crest*(1.-smoothstep(.1,.47,d));
  rgb*=.82+.15*wash.r;
 }else if(k==10.){
  light+=vec3(.26,.32,.29)*(.73+.46*sin(h*49.+TIME*21.));
 }else if(k==7.){
  float fleck=texture(pigment,p*vec2(.27,.012)+.009*wash.br).g;
  rgb*=.41+.21*wash.r+.32*fine.b+.45*fleck+.058*gr;
  float under=smoothstep(.32,.46,h);
  float around=1.;
  if(h<.335 && n.y>.98){
   vec2 q=loc.xz-vec2(52.8,-57.50);
   float table=length(q-vec2(-2.38,-3.14));
   float joint=length(vec2(q.x-2.42,(q.y+5.35)*1.64));
   float stools=min(length(q-vec2(-2.38,-2.38)),length(q-vec2(-2.38,-3.9)));
   around*=.57+.43*smoothstep(.21,.78,table);
   around*=.54+.46*smoothstep(.09,.33,stools);
   around*=.64+.36*smoothstep(.47,.95,joint);
   float sunlit=(1.-smoothstep(.66,1.08,abs(q.x+.33*q.y-.15)))*smoothstep(-3.3,-2.47,q.y)*(1.-smoothstep(-1.84,-.85,q.y));
   float lattice=smoothstep(.23,.61,.5+.5*sin((q.x+.33*q.y)*25.7));
   light+=vec3(.63,.49,.225)*sunlit*lattice;
  }
  rgb*=around;
  light+=vec3(.185,.113,.06)*(.72+.28*under);
 }
 if(k==0. || k==6.)rgb*=mix(vec3(1.),vec3(.74,.76,.62),low*damp);
 float lum=dot(rgb,vec3(.289,.60,.111));
 rgb=mix(rgb,vec3(lum),.12);
 float cloud=smoothstep(-.52,.43,sin(loc.z*.121+.8)+.44*sin(loc.x*.195)+.26*cos(loc.x*.13+loc.z*.06));
 vec3 shade=mix(vec3(.655,.74,.86),vec3(1.09,1.045,.996),cloud);
 vec3 col=pow(max(rgb,vec3(.001)),vec3(2.2));
 float dist=distance(loc,CAMERA_POSITION_WORLD);
 float fog=1.-exp(-max(0.,dist-1.4)*.0126);
 ALBEDO=col*shade*(1.-fog);
 EMISSION=col*(light+vec3(.093,.05,.01)*cloud)*(1.-fog)+vec3(.19,.196,.183)*fog+vec3(.009,.009,.011);
 ROUGHNESS=.99;
}
