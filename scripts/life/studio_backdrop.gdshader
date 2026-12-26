shader_type canvas_item;
render_mode unshaded;

// The overlook is shared with the transport showroom. Only this menu uses
// the filtered copy. The texture and studio disappear when the menu closes.
uniform float focus = 0.;
uniform int light_mode = 0;
uniform float aspect = 1.7778;

void fragment() {
	vec2 ratio = vec2(aspect,1.) / (vec2(textureSize(TEXTURE,0)));
	vec2 fit = ratio / max(ratio.x,ratio.y);
	vec2 uv = (UV-.5)*fit*(1.-.085*focus)+.5;
	vec3 scene = textureLod(TEXTURE,uv,mix(1.48,4.14,focus)).rgb;
	float depth = smoothstep(.44,.94,UV.x);
	vec3 sky = vec3(.38,.57,.65) + .25*(1.-UV.y);
	if (light_mode == 1) {
		scene = mix(scene*vec3(.98,1.04,1.14),sky,.29);
	} else if (light_mode == 2) {
		scene *= vec3(.43,.50,.66);
		scene += vec3(.048,.036,.055)*depth;
	}
	float top = 1.-smoothstep(.0,.22,UV.y);
	float bottom = smoothstep(.76,1.,UV.y);
	float left = 1.-smoothstep(.21,.56,UV.x);
	scene *= 1.-.44*top-.61*bottom;
	scene = mix(scene,vec3(.058,.046,.039),pow(left,.74)*.87);
	COLOR = vec4(scene,1.);
}
