shader_type spatial;
uniform sampler2D stone : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D bake : source_color,filter_linear,repeat_disable;
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec2 st=vec2((world.x+4.15)/6.86,1.+world.z/36.);
 vec3 color=texture(stone,UV).rgb;
 vec3 light=texture(bake,st).rgb;
 ALBEDO=color*.61;
 ROUGHNESS=.82;
 EMISSION=color*light*.3;
}
