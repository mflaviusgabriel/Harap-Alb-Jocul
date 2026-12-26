shader_type canvas_item;
uniform float strength;
uniform float flicker;
void fragment(){
 float d=distance(UV,vec2(.115,.36));
 float edge=smoothstep(.35,.76,length((UV-vec2(.45,.48))*vec2(1.,.89)));
 float a=(.055+.51*edge+.23*d+(1.-flicker)*1.6)*strength;
 COLOR=vec4(.022,.009,.006,a);
}
