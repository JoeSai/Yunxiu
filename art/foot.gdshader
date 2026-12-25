shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
void fragment(){
 vec2 p=UV*2.-1.;
 float r=length(p);
 float circle=1.-smoothstep(.01,.043,abs(r-.68));
 float arc=1.-smoothstep(.02,.07,abs(r-.9));
 float shadow=.27*(1.-smoothstep(.03,.59,r));
 ALBEDO=mix(vec3(.034,.057,.03),vec3(1.34,1.06,.64),circle+arc);
 ALPHA=shadow+circle*.79+arc*.91*(1.-smoothstep(.02,.25,abs(p.x)))*step(.65,-p.y);
}
