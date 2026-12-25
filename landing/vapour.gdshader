shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
uniform sampler2D wash: repeat_enable,filter_linear_mipmap;
uniform float opacity=.5;
uniform float seed=0.;
uniform float spread=1.;
void vertex(){
 vec3 z=normalize(vec3(INV_VIEW_MATRIX[2].x,0.,INV_VIEW_MATRIX[2].z));
 vec3 x=cross(vec3(0.,1.,0.),z);
 MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(x,0.),vec4(0.,1.,0.,0.),vec4(z,0.),MODEL_MATRIX[3]);
}
void fragment(){
 float y=1.-UV.y;
 float t=TIME+seed;
 vec2 uv=vec2(UV.x*.031,.064*y-.014*t);
 vec3 n=texture(wash,uv+vec2(seed,.0)).rgb-.5;
 vec3 m=texture(wash,uv*vec2(1.7,1.45)+n.br*.009+vec2(.008*t,.0)).rgb-.5;
 float drift=y*(.126*sin(8.*y-1.5*t)+.083*cos(13.*y-1.64*t)+.152*n.y+.28*m.g+.12);
 float alpha=0.;
 for(int j=-1;j<2;j++){
   float f=float(j);
   float x=UV.x-.5-(.052*f+drift+.054*f*sin(y*12.-1.1*t)+.19*m.r*y);
   float breadth=(.009+.086*y+.07*y*y)*spread;
   alpha+=exp(-x*x/(breadth*breadth))*(.62+.8*n.r+.42*m.g);
 }
 ALBEDO=vec3(.84,.784,.664);
 ALPHA=opacity*min(1.,alpha)*smoothstep(.0,.089,y)*(1.-smoothstep(.14,1.,y))*smoothstep(.0,.12,UV.x)*(1.-smoothstep(.88,1.,UV.x));
}
