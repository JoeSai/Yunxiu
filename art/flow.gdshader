shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D brush : repeat_enable,filter_linear_mipmap;
uniform vec3 walker;
varying vec3 w;
void vertex(){w=VERTEX;}
void fragment(){
 float t=TIME;
 float cascade=1.-smoothstep(.18,.87,abs((INV_VIEW_MATRIX*vec4(NORMAL,0.)).y));
 vec2 p=vec2(UV.x*1.85,UV.y);
 float n=texture(brush,p*vec2(.42,.15)-vec2(0.,t*.21)).r;
 float m=texture(brush,p*vec2(.94,.27)-vec2(0.,t*.38)).b;
 float f=texture(brush,p*vec2(.35,.74)-vec2(.02,t*.99)).r;
 float foam=smoothstep(.57,.72,.44*n+.35*m+.21*f+.13*cascade+.129*smoothstep(.53,1.,abs(UV.x)));
 float wake=distance(walker.xz,w.xz);
 foam+=.27*smoothstep(.65,.94,sin(wake*19.-TIME*7.+n))*(1.-smoothstep(.15,1.32,wake))*(1.-smoothstep(.0,.45,walker.y-w.y));
 float streak=smoothstep(.59,.71,f*.6+n*.4);
 float edge=1.-smoothstep(70.,74.,w.z);
 ALBEDO=mix(vec3(.018,.234,.228),vec3(.079,.43,.362),n)*(.72+.65*m);
 ALBEDO=mix(ALBEDO,vec3(.74,.92,.88),clamp(foam+streak*.45,0.,1.));
 EMISSION=ALBEDO*(.14+.19*cascade);
 ROUGHNESS=.32;
 ALPHA=(.8+foam*.2)*edge;
}
