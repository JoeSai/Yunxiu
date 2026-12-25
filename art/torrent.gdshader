shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D brush : repeat_enable,filter_linear_mipmap;
void fragment(){
 float t=TIME*.38;
 float h=UV.y*UV.y;
 float d=length(VERTEX);
 float a=texture(brush,vec2(UV.x*.92,h*1.15-t)).r;
 float b=texture(brush,vec2(UV.x*1.1,h*2.5-t*2.)).b;
 ALBEDO=mix(vec3(.127,.56,.62),vec3(1.15,1.36,1.5),smoothstep(.24,.76,.5*(a+b)));
 ALPHA=(1.-smoothstep(.55,.98,abs(UV.x)+.31*(b-.5)))*(.57+.29*b)*(1.-smoothstep(.24,.95,h+.31*(a-.5)))*(1.-smoothstep(100.,340.,d));
}
