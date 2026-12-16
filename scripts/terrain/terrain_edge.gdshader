shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Cast concrete, coping, town brick, split stone, bluff, earthen bank.
uniform int finish = 0;
uniform sampler2D albedo_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;

#include "res://shaders/site_noise.gdshaderinc"

varying vec3 site;
varying vec3 face;

void vertex() {
	site = VERTEX;
	face = NORMAL;
}

// The same rock strata continue along a bend, across its end and up to the
// crest. Blend projections instead of stretching a planar scan up the cliff.
vec3 scan(vec3 p, vec3 w) {
	return texture(albedo_map, p.zy).rgb * w.x
			+ texture(albedo_map, p.xz).rgb * w.y
			+ texture(albedo_map, p.xy).rgb * w.z;
}

vec3 relief(vec3 p, vec3 w) {
	vec2 x = texture(normal_map, p.zy).rg * 2.0 - 1.0;
	vec2 y = texture(normal_map, p.xz).rg * 2.0 - 1.0;
	vec2 z = texture(normal_map, p.xy).rg * 2.0 - 1.0;
	return vec3(0.0, x.y, x.x) * w.x + vec3(y.x, 0.0, y.y) * w.y + vec3(z, 0.0) * w.z;
}

// Distance to a split and the mineral tint on its near side. Use a skewed
// two-dimensional cut through the beds, independent of the scanned textures.
vec2 fracture(vec2 p) {
	vec2 base = floor(p);
	vec2 f = fract(p);
	vec2 nearest = vec2(8.0);
	float oxide = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 cell = vec2(float(x), float(y));
			vec2 seed = vec2(site_cell(base + cell), site_cell(base + cell + 31.7));
			vec2 r = cell + .06 + .88 * seed - f;
			float d = dot(r, r);
			if (d < nearest.x) {
				nearest = vec2(d, nearest.x);
				oxide = fract(dot(seed, vec2(7.4, 17.1)));
			} else {
				nearest.y = min(nearest.y, d);
			}
		}
	}
	return vec2(sqrt(nearest.y) - sqrt(nearest.x), oxide);
}

void fragment() {
	vec3 n = normalize(face);
	float pixel = max(.0001, length(fwidth(site)));
	float close = 1.0 - smoothstep(.032, .24, pixel);
	vec3 color;
	vec3 bump;
	float rough = .91;
	if (finish < 4) {
		vec2 m = UV;
		vec2 uv = vec2(m.x, -m.y) / (finish == 2 ? vec2(1.44, 1.36) : vec2(2.4));
		vec3 tex = texture(albedo_map, uv).rgb;
		vec2 grain = texture(normal_map, uv).rg * 2.0 - 1.0;
		float dirt = site_noise(vec2(m.x * 2.1, m.y * .28));
		float base = 1.0 - smoothstep(.0, .48, m.y + .18 * dirt);
		if (finish == 2) {
			// Six stretchers by sixteen courses in one local town-brick scan.
			float mortar = 1.0 - smoothstep(.40, .49, tex.g);
			color = mix(vec3(.50, .174, .092), vec3(.245, .17, .124), mortar * .74);
			color *= clamp(1.0 + 1.65 * (tex.g - .5), .48, 1.36);
			grain *= .69;
		} else if (finish == 3) {
			color = COLOR.rgb * (.62 + .91 * tex.g);
			grain *= .42;
		} else {
			vec2 bay = finish == 0 ? vec2(2.4, 1.2) : vec2(1.8, 10.0);
			vec2 edge = (fract(m / bay + .5) - .5) * bay;
			float joint = min(abs(edge.x), finish == 0 ? abs(edge.y) : 1.0);
			float seam = (1.0 - smoothstep(.006, .012 + pixel * .5, joint)) * min(1.0, .019 / pixel);
			float panel = site_cell(floor(m / bay));
			color = finish == 0 ? vec3(.445, .4, .337) : vec3(.602, .553, .464);
			color *= .96 + panel * .08 + (tex.g - .39) * .79;
			color *= 1.0 - .61 * seam;
			grain *= .29;
			grain.x -= sign(edge.x) * .18 * seam;
			if (finish == 0) {
				vec2 tie = mod(m, vec2(.8, .6)) - vec2(.4, .3);
				float hole = (1.0 - smoothstep(.011, .017 + pixel * .5, length(tie))) * min(1.0, .022 / pixel);
				color *= 1.0 - .66 * hole;
				grain -= 12.0 * tie * hole;
			}
		}
		color *= .952 + dirt * .08 - base * (.12 + dirt * .16);
		vec3 along = abs(n.y) < .96 ? normalize(cross(n, vec3(0.0, 1.0, 0.0))) : vec3(1.0, 0.0, 0.0);
		bump = grain.x * along + grain.y * cross(along, n);
		rough -= .07 * tex.g;
	} else {
		vec3 w = pow(abs(n), vec3(4.0));
		w /= max(dot(w, vec3(1.0)), .001);
		vec3 p = site / (finish == 4 ? 4.7 : 1.75);
		vec3 grit = scan(p, w);
		float field = site_noise(site.xz * .19);
		if (finish == 4) {
			// Wind the bedding through the cliff. Individual fissures fade
			// before they become subpixel, but broad broken faces persist.
			vec2 bed = vec2(UV.x - .38 * UV.y, UV.y + .18 * UV.x) / vec2(2.85, 1.64);
			float fold = site_noise(bed * .52);
			float chip = site_noise(bed * 5.3);
			vec2 fault = fracture(bed + vec2(.34 * field, .55 * fold) + (chip - .5) * .068);
			float aa = max(.004, fwidth(fault.x));
			float crack = (1.0 - smoothstep(.009, .036 + aa, fault.x)) * min(1.0, .051 / aa);
			crack *= smoothstep(.14, .6, .69 * chip + .31 * field);
			float oxide = smoothstep(.11, .87, .43 * fault.y + .38 * fold + .19 * COLOR.g);
			color = mix(vec3(.202, .184, .166), vec3(.55, .403, .262), oxide);
			vec3 flake = scan(p * 3.17 + vec3(1.62, .83, 4.9), w);
			color *= clamp(1.0 + (grit.g - .39) * 2.42 + (flake.r - .47) * 1.11, .32, 1.76);
			vec3 plane = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
			plane *= sign(dot(plane, NORMAL));
			NORMAL = normalize(mix(NORMAL, plane, .62));
			float sky = clamp((INV_VIEW_MATRIX * vec4(plane, 0.0)).y, 0.0, 1.0);
			color *= (.79 + .38 * sky) * (.66 + .49 * COLOR.r) * (1.0 - .79 * crack);
			// Loose grit softens the transition onto the uncut upper shelf.
			float shoulder = smoothstep(.86, 1.02, COLOR.b + .12 * (chip - .5));
			color = mix(color, vec3(.317, .24, .148) * (.63 + field * .66), shoulder * .77);
			bump = relief(p, w) * .77;
			rough = .895 + .07 * crack - .05 * oxide;
		} else {
			float scrub = site_noise(site.xz * .78 + field * 1.8);
			float cover = smoothstep(.26, .64, field * .6 + scrub * .4) * smoothstep(.2, .92, n.y);
			vec2 grass_uv = site.xz / 2.2;
			float grass = texture(grass_map, grass_uv).g;
			vec3 leaf = mix(vec3(.079, .121, .039), vec3(.218, .254, .096), scrub);
			vec3 loam = mix(vec3(.252, .152, .082), vec3(.362, .284, .166), field);
			color = mix(loam * (.28 + 1.26 * grit.g), leaf * (.5 + grass * 1.23), cover);
			vec2 blades = texture(grass_normal, grass_uv).rg * 2.0 - 1.0;
			bump = mix(relief(p, w), vec3(blades.x, 0.0, blades.y), cover) * .55;
			rough = .97;
		}
	}
	ALBEDO = OUTPUT_IS_SRGB ? pow(max(color, vec3(.001)), vec3(1.0 / 2.2)) : color;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump * close, 0.0)).xyz);
	ROUGHNESS = rough;
	SPECULAR = .21;
}
