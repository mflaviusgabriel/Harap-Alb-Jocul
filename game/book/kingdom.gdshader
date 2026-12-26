shader_type canvas_item;
render_mode unshaded;
uniform sampler2D hills: source_color, filter_linear;
uniform sampler2D palace: source_color, filter_linear;
uniform sampler2D oak: source_color, filter_linear;
uniform sampler2D clouds: source_color, filter_linear;
uniform float ink;
uniform float travel;
uniform float seconds;
uniform float heading;
uniform bool simple;

float noise(vec2 p){
 vec2 a=floor(p), b=fract(p);
 b=b*b*(3.-2.*b);
 vec4 d=dot(a,vec2(17.,131.))+vec4(0.,17.,131.,148.);
 vec4 h=fract(sin(d)*4375.1);
 return mix(mix(h.x,h.y,b.x),mix(h.z,h.w,b.x),b.y);
}
void fragment(){
 vec2 uv=UV;
 vec2 ray=uv-vec2(.46,.51);
 vec3 col=texture(hills,uv).rgb;
 vec2 winds=uv*vec2(1.33,2.1)+vec2(-.008*seconds+.08,.012);
 vec4 mist=texture(clouds,clamp(winds,vec2(.001),vec2(.999)));
 col=mix(col,mist.rgb,mist.a*.57);
 // Layers move at different depths as the eye crosses the paper.
 vec2 p=uv-ray*(.095*travel)+vec2(-.018*travel,.018*travel);
 vec4 wall=texture(palace,p);
 col=mix(col,wall.rgb,wall.a);
 vec2 f=uv-ray*(.235*travel)+vec2(.046,-.057)*travel;
 if(!simple) f.x+=sin(f.y*23.+seconds*1.7)*.0018;
 vec4 tree=texture(oak,f);
 col=mix(col,tree.rgb,tree.a);
 if(ink<1.){
  float n=noise(uv*16.)*.14+noise(uv*75.)*.05+noise(uv*450.)*.035;
  float edge=length((uv-vec2(.56,.54))*vec2(.84,1.))+.18*uv.x+n;
  float reveal=smoothstep(edge-.15,edge+.03,ink*1.25);
  vec3 sepia=vec3(.99,.88,.68)*dot(col,vec3(.3,.56,.14));
  col=mix(vec3(.935,.825,.63)+noise(uv*350.)*.04,mix(sepia,col,smoothstep(.15,.55,ink*1.25-edge)),reveal);
 }
 float shade=1.-smoothstep(.22,.62,uv.x);
 col=mix(col,vec3(.043,.070,.075),heading*shade*.83);
 COLOR=vec4(col,1.);
}
