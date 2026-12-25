shader_type spatial;
render_mode cull_disabled,unshaded,depth_draw_always;
uniform sampler2D brush : repeat_enable,filter_linear_mipmap;
uniform sampler2D reflection : filter_linear;
uniform sampler2D coast : repeat_disable,filter_linear;
uniform vec3 wake=vec3(0.,25.,0.);
uniform vec3 flow_track[9];
uniform vec3 lift_axis[9];
uniform sampler2D wing_mask : filter_linear, repeat_disable;
uniform float flight_gain=0.;
varying vec3 w;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec2 p=w.xz;
 vec3 v=w-CAMERA_POSITION_WORLD;
 float d=length(v);
 vec3 ray=normalize(v);
 vec3 a=texture(brush,p*vec2(.011,.061)-vec2(TIME*.006,.008)).rgb;
 vec3 b=texture(brush,p*vec2(.024,.117)+vec2(TIME*.019,.003)).rgb;
 vec3 c=texture(brush,p*.003+TIME*.001).rgb;
 vec2 jitter=(a.rb+b.rr-1.)*vec2(.011,.036);
 vec2 uv=vec2(SCREEN_UV.x,1.-SCREEN_UV.y)+jitter;
 vec3 ref=texture(reflection,clamp(uv,vec2(.002),vec2(.998))).rgb;
 ref=pow(max(ref,vec3(.001)),vec3(2.2));
 float shore=max(0.,5.-texture(coast,p/512.+.5).r*7.);
 vec3 lake=mix(vec3(.048,.135,.133),vec3(.084,.245,.215),.67*(1.-smoothstep(.02,3.4,shore))+.24*c.b);
 lake*=.67+.25*a.r+.15*b.r+.34*c.r;
 float sun=distance(ray,normalize(vec3(-.25,-.30,-1.)));
 float grain=texture(brush,p*vec2(.126,.47)+vec2(.034,-.06)*TIME).r;
 float fleck=.5+.5*sin(p.y*13.+4.2*a.r+TIME*1.73+sin(p.x*1.6+TIME*.91)*.84+b.r*4.);
 float fire=smoothstep(.571,.735,a.r*.32+b.r*.19+grain*.25+fleck*.24);
 float path=exp(-abs(ray.x+.226)*17.-abs(ray.y+.279)*3.9);
 float lines=smoothstep(.678,.755,a.r*.47+b.r*.34+grain*.19);
 float white=(1.-smoothstep(.021,.34,shore+.28*(b.r-.42)))*.034;
 vec3 wave=mix(lake,ref,.334+.216*pow(1.+ray.y,4.)) + vec3(.61,.804,.78)*(lines*.48+white);
 wave+=vec3(1.,.552,.184)*((fire*2.6+.125)*path+exp(-sun*13.)*.38);
 float radius=distance(w.xz,wake.xz);
 float ripples=smoothstep(.66,.98,sin(radius*13.-TIME*6.+a.r))*(1.-smoothstep(.28,1.9,radius));
 wave+=vec3(.34,.52,.49)*ripples*(1.-smoothstep(.0,.34,wake.y));
 float splash=length((p-vec2(-22.7,-2.9))*vec2(.58,1.));
 wave+=vec3(.48,.65,.59)*(1.-smoothstep(.4,2.8,splash))*(.5*a.r+.9*grain);
 float sunbreak=smoothstep(-.52,.43,sin(w.z*.121+.8)+.44*sin(w.x*.195)+.26*cos(w.x*.13+w.z*.06));
 wave*=mix(vec3(.79,.81,.94),vec3(1.22,1.045,.9),sunbreak);
 // A shallow, crossed wind sea. Use world coordinates: a patch must remain
 // behind the bird as the camera advances. Leave distant reflections intact.
 if(flight_gain>.001 && d<50.){
 vec2 swell=mat2(vec2(.974,-.227),vec2(.227,.974))*p;
 vec2 cross_swell=mat2(vec2(.67,.742),vec2(-.742,.67))*p;
 vec3 broad=texture(brush,swell*vec2(.0086,.021)-vec2(.0009,.0025)*TIME).rgb;
 // No camera-aligned grid. Crossed capillary waves shear the two brush
 // layers even as the camera turns across the wind.
 vec2 warp=(broad.rb-.47)*vec2(.85,1.28);
 float roll_a=sin(dot(p,vec2(.91,1.27))+1.15*TIME+2.9*broad.r);
 float roll_b=sin(dot(p,vec2(-.79,1.73))-1.29*TIME+3.2*c.g);
 float riffle=sin(dot(swell,vec2(1.32,5.9))+.9*roll_a+.31*roll_b-1.67*TIME+2.5*a.b);
 vec2 shear=vec2(.27*roll_a+.12*roll_b,.094*roll_b+.080*roll_a+.034*riffle);
 warp+=shear;
 float bank=texture(brush,(swell+warp)*vec2(.025,.047)+TIME*vec2(-.001,.012)).g;
 vec3 fractal=texture(brush,(cross_swell+warp*.42)*vec2(.031,.061)-TIME*vec2(.002,.008)).rgb;
 float shortwave=texture(brush,(swell+warp*.46)*vec2(.067,.139)+TIME*vec2(.004,.022)).r;
 float nearwave=flight_gain*(1.-smoothstep(16.,48.,d));
 float steep=smoothstep(.1,.42,-ray.y);
 // The reflected crane falls on the segment from the eye to the rider.
 // Its contrast survives inside the broken mirror of the wind riffles.
 float eye_height=max(flow_track[0].y,0.);
 vec2 mirror_pt=mix(flow_track[0].xz,CAMERA_POSITION_WORLD.xz,eye_height/max(.05,eye_height+CAMERA_POSITION_WORLD.y));
 vec2 line=normalize(flow_track[0].xz-CAMERA_POSITION_WORLD.xz+vec2(.00001));
 vec2 ruv=p-mirror_pt;
 vec2 blob=vec2(dot(ruv,line),dot(ruv,vec2(line.y,-line.x)));
 float keep=(1.-smoothstep(.42,1.2,length(blob/vec2(1.7,3.5))))*(1.-smoothstep(3.,7.,eye_height));
 float rough=nearwave*(.33+.67*steep)*(1.-.53*keep);
 float crest_wave=sin(5.6*cross_swell.y+2.1*roll_b+1.25*roll_a+3.3*fractal.r-2.3*TIME);
 float facet=.27*bank+.32*fractal.r+.29*shortwave+.06+.039*riffle+.021*crest_wave;
 float wash=smoothstep(.30,.72,.68*broad.b+.32*b.g);
 float crest=smoothstep(.532,.705,facet);
 float lipline=smoothstep(.614,.73,shortwave+.26*(fractal.r-.43));
 vec3 blue=vec3(.038,.131,.128);
 vec3 jade=vec3(.087,.263,.235);
 vec3 body=mix(blue,jade,clamp(.26+.45*wash+.31*broad.r,.1,.94));
 vec3 transmission=body*(.56+.86*facet+.16*fractal.g);
 vec3 wind=mix(transmission,ref,.16+.40*(1.-steep));
 // Lighter shoulders on the sunward side, dark narrow troughs.
 wind*=clamp(.99+1.07*(facet-.5)+.48*(fractal.r-.47)+.25*(bank-.5),.42,1.70);
 float whitewater=crest*(.086+.36*lipline)*(.40+.88*wash);
 float curved=smoothstep(.84,1.,riffle)*smoothstep(.14,.7,crest_wave);
 wind+=vec3(.236,.316,.309)*curved*smoothstep(.33,.76,fractal.b);
 wind+=vec3(.629,.787,.722)*whitewater;
 wind+=vec3(.166,.224,.216)*smoothstep(.6,.74,fractal.b)*smoothstep(.45,.62,bank);
 wind+=vec3(1.,.74,.43)*(fire*1.57+.10)*path;
 wave=mix(wave,wind,rough*.80);
 // Map the current wing silhouette onto the disturbed surface under the mount.
 if(eye_height<5. && d<21.){
   vec2 across=normalize(lift_axis[0].xz+vec2(.00001));
   vec2 along=vec2(-across.y,across.x);
   vec2 local=p-flow_track[0].xz-vec2(.23,.79)*eye_height;
   vec2 projected=vec2(dot(local,across),dot(local,along));
   projected+=.075*vec2(roll_a,roll_b)+.18*(fractal.rg-.5);
   vec2 coord=projected/vec2(6.34,6.92)+.5;
   vec2 softness=vec2(.011,.018)*eye_height;
   float shade=texture(wing_mask,coord).a*.28;
   shade+=.18*(texture(wing_mask,coord+softness).a+texture(wing_mask,coord-softness).a);
   softness.x=-softness.x;
   shade+=.18*(texture(wing_mask,coord+softness).a+texture(wing_mask,coord-softness).a);
   float falloff=1.-smoothstep(1.94,4.9,eye_height);
   wave*=1.-vec3(.56,.48,.37)*falloff*(shade+.235*exp(-dot(projected,projected)*.41));
 }
 // Downwash expands from the previous flight path. Each section fades by height.
 if(d<30. && radius<20. && eye_height<11.){
   float best=1e5;
   float age=0.;
   float height=0.;
   float side=0.;
   float tip_height=10.;
   float halfspan=2.;
   for(int i=0;i<8;i++){
     vec3 start=flow_track[i];
     vec3 step3=flow_track[i+1]-start;
     vec2 delta=p-start.xz;
     float h=clamp(dot(delta,step3.xz)/max(.001,dot(step3.xz,step3.xz)),0.,1.);
     vec2 r=delta-step3.xz*h;
     float sq=dot(r,r);
     if(sq<best){
       best=sq;age=(float(i)+h)*.125;height=start.y+step3.y*h;
       vec3 axis=mix(lift_axis[i],lift_axis[i+1],h);
       halfspan=max(.05,length(axis.xz));
       side=dot(r,axis.xz/halfspan);
       tip_height=height+sign(side)*axis.y-.126;
     }
   }
   float spread=sqrt(best)-(.48+age*2.92)+.60*(grain-.5)+.30*(shortwave-.5);
   float gust=flight_gain*(1.-smoothstep(2.,4.3,height))*smoothstep(.02,.24,age)*(1.-smoothstep(.36,.98,age));
   float lip=exp(-abs(spread)*6.5)+.4*exp(-abs(spread+.61)*6.);
   float spray=smoothstep(.38,.74,.61*shortwave+.39*grain);
   wave*=1.-gust*.19*exp(-abs(spread-.35)*3.);
   wave+=vec3(.42,.78,.77)*gust*lip*(.064+.66*spray*spray);
   wave+=vec3(.4,.63,.68)*gust*(1.-smoothstep(.1,1.25,abs(spread)))*crest*.14;
   // The lower wing sends a short, asymmetric bow wave across the mirror.
   // Stay attached to the historical path while the crane changes banks.
   float load=1.-smoothstep(.53,1.71,tip_height);
   float agitation=load*smoothstep(.003,.082,age)*(1.-smoothstep(.26,.80,age));
   float arc=abs(side)-halfspan-.97*age+.21*(grain-.5)+.28*(shortwave-.47);
   float seam=exp(-abs(arc)*8.8);
   float foam=exp(-abs(arc+.28)*4.4);
   float ragged=smoothstep(.27,.71,.59*shortwave+.31*grain+.10*fleck);
   wave*=1.-agitation*.34*exp(-abs(arc-.2)*5.);
   wave+=vec3(.49,.79,.80)*agitation*(.28+2.05*ragged*ragged)*(seam+.46*foam);
   // Air immediately below the body breaks up the reflection only slightly.
   float eddy=exp(-abs(side)*1.3)*smoothstep(.025,.24,age)*(1.-smoothstep(.34,.79,age));
   wave+=vec3(.16,.32,.37)*eddy*lipline*(1.-smoothstep(1.9,3.1,height));
  }
 }
 // Darken the banks and soften cerulean sky reflections in the morning mist.
 float lum=dot(wave,vec3(.293,.589,.118));
 float green=1.-smoothstep(.015,.126,wave.r-wave.g);
 vec3 oil=mix(wave,vec3(lum)*vec3(.957,1.,.952),.24*green);
 float shelf=1.-smoothstep(.11,1.66,shore);
 float ink=shelf*(.86+.22*c.r);
 oil*=mix(vec3(1.),vec3(.782,.77,.695),ink);
 float sheen=smoothstep(.67,.81,.48*grain+.31*a.b+.21*b.r);
 oil+=sheen*(.45+fire)*vec3(.322,.245,.123)*max(.14,path);
 ALBEDO=mix(oil,vec3(.344,.461,.448),smoothstep(86.,315.,d)*.72);
}
