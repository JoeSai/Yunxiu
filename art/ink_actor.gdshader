shader_type spatial;
render_mode cull_disabled,specular_disabled,depth_prepass_alpha;
uniform sampler2D sprite:source_color,filter_linear,repeat_disable;
uniform float sunlight=1.0;
uniform bool foot_contact=false;
void fragment(){
 vec2 grid=vec2(textureSize(sprite,0));
 vec2 p=UV*grid;
 vec2 smoothed=floor(p+.5)+clamp((fract(p+.5)-.5)/max(fwidth(p)*.82,vec2(.04)),vec2(-.5),vec2(.5));
 vec2 uv=smoothed/grid;
 vec4 col=texture(sprite,uv);
 float contour=0.;
 if(!foot_contact){
   vec2 e=vec2(1.05,0.)/grid;
   vec2 n=vec2(0.,1.05)/grid;
   contour=max(max(texture(sprite,uv+e).a,texture(sprite,uv-e).a),max(texture(sprite,uv+n).a,texture(sprite,uv-n).a));
 }
 ALPHA=max(col.a,contour*.79);
 ALPHA_SCISSOR_THRESHOLD=.46;
 vec3 dye=col.rgb;
 float rim=1.-texture(sprite,uv+vec2(-1.,-.68)/grid).a;
 float ivory=smoothstep(.16,.76,dye.g);
 vec3 tone=mix(vec3(.84,.93,1.),vec3(1.,.956,.84),sunlight);
 vec3 tint=mix(vec3(.77,.89,1.01),tone,.88-UV.y*.38);
 float red=smoothstep(.1,.43,dye.r-dye.g);
 dye=dye*tint+vec3(.016,.019,.036)*(1.-ivory)+vec3(.27,.008,.002)*red;
 if(foot_contact){
   vec2 delta=(p-grid*.5-vec2(0.,.8))/vec2(12.,4.);
   dye*=1.-.49*(1.-smoothstep(.25,1.,length(delta)));
 }
 if(!foot_contact){
   float inside=smoothstep(.23,.68,col.a);
   dye=mix(vec3(.018,.023,.052),dye*vec3(1.09,1.055,1.04)+red*vec3(.16,.008,.006),inside);
   rim*=inside*.56;
 }
 NORMAL=normalize((VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz);
 ALBEDO=dye*.78;
 EMISSION=dye*(.27+.16*sunlight)+vec3(.49,.253,.058)*rim*sunlight*(1.-UV.y*.72);
}
