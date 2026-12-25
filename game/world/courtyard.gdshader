shader_type spatial;
render_mode unshaded;
uniform sampler2D blocks : source_color, filter_linear_mipmap, repeat_enable;

// 整条街共用一张地面。主道和檐下交错铺石，向街沿渐变为苔色。
varying vec2 ground;
void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz;
}

void fragment() {
	vec2 p = ground;
	float lane = smoothstep(1.65,1.76,abs(p.y-1.55));
	vec2 uv = p / 8.8;
	vec3 stone = texture(blocks,uv).rgb;
	vec3 slabs = texture(blocks, (p + vec2(2.5, 0.6)) / vec2(12.2, 15.8)).rgb;
	float mottling = texture(blocks, uv * 0.32, 4.).g;
	float fringe = smoothstep(6.9,9.5,abs(p.y-1.6)+mottling*6.);
	vec3 base = mix(stone,slabs * vec3(0.72,0.81,0.84),lane);
	base = mix(base,base*vec3(0.34,0.61,0.26),fringe);
	// 午后的斜光。暗部限制冷暖对比，保持脚底轮廓。
	float patch = sin(p.x*0.91 + p.y*0.83) + sin(p.x*1.21 - p.y*0.65) + 0.32*sin(p.y*2.4);
	float sun = smoothstep(-1.6,1.45,patch+0.25+2.8*(mottling-0.15));
	float awning = smoothstep(-3.7,-0.15,p.y + 0.15*sin(p.x*3.1));
	float bank = 1.0-smoothstep(4.1,10.3,p.y + 0.38*patch);
	float leaf = texture(blocks, (p + vec2(sin(TIME*0.46)*0.11,0.0))/7.6, 2.4).g;
	float shade = smoothstep(0.1,0.42,leaf) * smoothstep(0.25,1.5,patch);
	vec3 tint = mix(vec3(0.26,0.34,0.52),vec3(1.89,1.48,0.91),sun*0.84+0.07);
	tint *= 1.0 - shade*0.35;
	tint *= mix(0.39,1.0,awning) * (0.45+0.55*bank);
	vec2 door = vec2(abs(p.x)-2.12,(p.y+2.9)*1.2);
	float pool = 1.0 / (1.0 + dot(door,door));
	ALBEDO = base * (tint+vec3(1.9,0.76,0.19)*pool);
}
