shader_type spatial;
varying vec3 tile_pos;
void vertex() {
	tile_pos = VERTEX;
}
void fragment() {
	vec2 p = tile_pos.xz * vec2(8.74,16.75);
	float phase = TIME*0.55;
	float edge = min(4.37-abs(p.x),8.375-abs(p.y));
	float depth = smoothstep(0.08,1.9,edge);
	vec2 refracted = vec2(sin(p.y*2.7+phase+sin(p.x*1.25)),cos(p.x*2.4-phase+sin(p.y*0.95)));
	vec2 cells = (p+refracted*(0.014+0.030*depth))*3.25;
	vec2 line = min(fract(cells),1.0-fract(cells));
	float grout = 1.0-smoothstep(0.016,0.036+length(fwidth(cells))*0.5,min(line.x,line.y));
	float tone = fract(sin(dot(floor(cells),vec2(17.31,7.23)))*292.3);
	float border = min(4.37-abs(p.x),8.375-abs(p.y));
	vec3 glaze = mix(vec3(0.031,0.22,0.24),vec3(0.084,0.37,0.34),tone);
	if (border>0.35 && border<0.63) {
		glaze = mix(vec3(0.031,0.14,0.20),vec3(0.27,0.49,0.43),step(0.5,fract((floor(cells.x)+floor(cells.y))*0.5)));
	}
	float caustic = pow(1.0-abs(sin(p.x*3.1+p.y*1.4+sin(p.y*2.7-TIME*0.39)+TIME*0.42)),7.0);
	vec3 tiled = mix(glaze,vec3(0.14,0.33,0.31),grout*0.62);
	ALBEDO = mix(tiled,tiled*vec3(0.57,0.75,0.82),depth)+caustic*vec3(0.020,0.036,0.032);
	ROUGHNESS = 0.62;
	SPECULAR = 0.18;
}

