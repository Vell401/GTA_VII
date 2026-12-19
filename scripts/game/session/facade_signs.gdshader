shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_prepass_alpha;

// Keep each original texture and mip chain. The labels differ in resolution
// and aspect ratio, so sharing an atlas would change the thinnest strokes.
uniform sampler2D label0 : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D label1 : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D label2 : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D label3 : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D label4 : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D label5 : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D label6 : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D label7 : source_color, filter_linear_mipmap, repeat_enable;

varying flat vec4 paint;
varying flat vec4 glow;
varying flat int slot;

void vertex() {
	paint = CUSTOM0;
	glow = CUSTOM1;
	slot = int(UV2.x);
}

void fragment() {
	// Compute gradients before branching, even on a subpixel letter.
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	vec4 ink;
	if (slot == 0) ink = textureGrad(label0, UV, dx, dy);
	else if (slot == 1) ink = textureGrad(label1, UV, dx, dy);
	else if (slot == 2) ink = textureGrad(label2, UV, dx, dy);
	else if (slot == 3) ink = textureGrad(label3, UV, dx, dy);
	else if (slot == 4) ink = textureGrad(label4, UV, dx, dy);
	else if (slot == 5) ink = textureGrad(label5, UV, dx, dy);
	else if (slot == 6) ink = textureGrad(label6, UV, dx, dy);
	else ink = textureGrad(label7, UV, dx, dy);
	ALBEDO = ink.rgb * paint.rgb;
	ALPHA = ink.a * UV2.y;
	ROUGHNESS = paint.a;
	EMISSION = glow.rgb;
	METALLIC = glow.a;
}
