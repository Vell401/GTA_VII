shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/life/walker_rig.gdshaderinc"
global uniform float city_twilight;

// Keep the anisotropic BRDF and strand gradients out of the street LODs.
void vertex() {
	rest_point = VERTEX;
	surface = int(floor(UV.x*32.));
	identity = INSTANCE_CUSTOM.x;
	vec4 dye = texelFetch(wardrobe,ivec2(surface,int(identity+.5)),0);
	pigment = dye.rgb * (OUTPUT_IS_SRGB ? sqrt(UV.y) : UV.y);
	pose_walker(VERTEX,NORMAL,UV2,INSTANCE_CUSTOM,int(round(dye.a*255.)) & 7);
#ifdef WALKER_FADE
	cover = lens_cover(INSTANCE_CUSTOM.y,VERTEX);
#endif
}

void fragment() {
#ifdef WALKER_FADE
	fade_pixel(FRAGCOORD.xy,cover);
#endif
	bool hair = surface == 7 || surface == 26 || surface == 27;
	float roots = 1.-smoothstep(1.608,1.718,rest_point.y);
	ALBEDO = pigment*(hair ? 1.-.064*roots : 1.);
	ROUGHNESS = surface == 23 ? .3 : .56;
	METALLIC = surface == 23 ? .62 : 0.;
	SPECULAR = hair ? .26 : .43;
	EMISSION = pigment*city_twilight*.025*float(hair)*vec3(.88,.96,1.08);
}
