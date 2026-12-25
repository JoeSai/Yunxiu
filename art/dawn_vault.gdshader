shader_type sky;
render_mode use_debanding;
uniform sampler2D brush: repeat_enable,filter_linear_mipmap;
void sky(){
 vec3 dir=normalize(EYEDIR);
 float y=max(.0,dir.y);
 float s=distance(dir,normalize(vec3(-.238,.305,-1.)));
 float aureole=exp(-s*3.2);
 vec3 low=mix(vec3(.94,.806,.665),vec3(1.28,.908,.564),aureole);
 vec3 high=mix(vec3(.041,.243,.451),vec3(.022,.106,.31),smoothstep(.24,.97,y));
 vec3 hue=mix(low,high,1.-exp(-y*6.2));
 vec2 p=dir.xz/(y+.102)*vec2(.044,.123);
 float a=texture(brush,p+TIME*.00047).b;
 float b=texture(brush,p*2.17-TIME*.00027).r;
 float c=texture(brush,p*7.41).b;
 float cloud=a*.64+b*.26+c*.10;
 float cover=smoothstep(.492,.64,cloud)*.86*smoothstep(.024,.16,y);
 vec3 cream=mix(vec3(1.42,1.068,.792),vec3(.515,.48,.593),smoothstep(.516,.78,cloud));
 hue=mix(hue,cream+vec3(.42,.214,.085)*aureole,cover);
 hue+=vec3(1.52,.68,.18)*exp(-s*7.8)+vec3(1.42,.951,.37)*exp(-s*29.);
 hue+=vec3(7.,5.1,3.4)*(1.-smoothstep(.024,.027,s));
 COLOR=hue;
}
