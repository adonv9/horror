shader_type canvas_item;
uniform sampler2D frame : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 motion;
uniform float gain=1.0;
void fragment(){
 vec2 uv=SCREEN_UV;
 vec2 v=clamp(motion,vec2(-.009),vec2(.009));
 vec3 c=texture(frame,uv).rgb*.4;
 c+=(texture(frame,uv+v*.5).rgb+texture(frame,uv-v*.5).rgb)*.2;
 c+=(texture(frame,uv+v).rgb+texture(frame,uv-v).rgb)*.1;
 float grain=fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.005837))+floor(TIME*18.)*.032));
 c=mix(vec3(dot(c,vec3(.2126,.7152,.0722))),c,.84);
 COLOR=vec4((c*(1.-.52*dot(uv-.5,uv-.5))+(grain-.5)*.016)*gain,1.);
}
