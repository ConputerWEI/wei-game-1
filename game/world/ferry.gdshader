shader_type spatial;
render_mode unshaded;

// 以地面坐标组织纹理，河水与岸石跨格连续。三种地块沿用原有 MultiMesh 颜色。
uniform sampler2D moss : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D slab : source_color, repeat_enable, filter_linear_mipmap;
uniform int surface = 0; // 0 土地 1 水 2 栈桥
uniform bool grid = true;
uniform bool yard = false;
varying vec2 ground;
varying vec2 local;

void vertex() {
	local = VERTEX.xz;
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = ground;
	vec2 tile = local / 1.59 + 0.5;
	vec3 turf = texture(moss, p * 0.084).rgb;
	float light = 0.49 + 0.22*sin(p.x*1.2 + p.y*0.9) + 0.14*sin(p.y*1.71 - p.x*0.8);
	light = smoothstep(0.1, 0.96, light + (turf.g - 0.32) * 0.8);
	float shade = 1.0 - smoothstep(3.0, 8.4, abs(p.y) + (1.0-light)*1.7);
	vec3 rgb;
	if (surface == 0) {
		vec3 gravel = texture(slab, p*0.145).rgb;
		float trail = (p.y + 0.57*sin(p.x*0.83) + turf.r*1.5 - 0.6);
		float pass = 1.0 - smoothstep(0.25, 2.15, abs(trail) + gravel.g*1.3);
		vec3 path = mix(turf * vec3(1.04,0.94,0.82), gravel*vec3(1.42,1.12,0.83), 0.78*pass);
		rgb = path * mix(vec3(0.34,0.52,0.68),vec3(1.10,1.05,0.90),light);
		if (yard) {
			rgb = mix(gravel*vec3(1.2,1.05,0.86),turf*0.47,0.25*smoothstep(1.9,5.4,abs(p.y))) * (0.76+0.56*light);
		}
		if (grid) {
			rgb = COLOR.r > 0.9 ? mix(rgb*0.78,vec3(1.00,0.64,0.10),0.52) : rgb * COLOR.rgb * 2.72;
		}
	} else if (surface == 1) {
		// 两层不同流速的反光；横向量化，避免出现整片白线。
		vec2 q = floor(p*vec2(22.0,38.0))/vec2(22.0,38.0);
		float bank = (grid ? 0.795 : 2.25) - abs(local.x);
		float t = TIME * 0.18;
		float rip = texture(moss, q*vec2(0.086,0.48) + vec2(0.0,t*0.5)).r;
		float wave = texture(moss,q*vec2(0.052,0.32) + vec2(0.14*t,-t*0.19)).g;
		float edge = bank - 0.11 - turf.r*0.33 + 0.066*sin(q.y*5.5);
		float shine = smoothstep(0.54,0.72,rip + wave*0.55);
		vec3 shallows = mix(vec3(0.022,0.115,0.135),vec3(0.064,0.237,0.209),smoothstep(-0.06,0.72,edge));
		vec3 water = shallows * (0.65 + 0.8*rip + 0.62*wave);
		water += vec3(0.65,0.79,0.72) * shine * (0.3 + 0.7*light);
		vec3 stone = texture(slab, q*0.32).rgb * vec3(0.67,0.82,0.63);
		rgb = mix(stone, water, smoothstep(-0.017,0.016,edge));
		rgb += vec3(0.40,0.52,0.43) * (1.0-smoothstep(0.02,0.060,abs(edge-0.08))) * wave;
	} else {
		float x = tile.x*7.0;
		float split = fract(x);
		float grain = texture(moss, vec2(p.x*1.12, p.y*0.07)).g;
		float plank = (0.83+0.14*sin(17.0*floor(x))) + 0.8*grain;
		float rim = min(tile.y,1.0-tile.y);
		plank *= smoothstep(0.02,0.10,split)*0.76 + 0.24;
		plank += 0.48*step(0.88,split);
		plank *= mix(0.48,1.0,smoothstep(0.015,0.042,rim));
		plank *= 1.0-0.89*step(length(vec2(split-0.5,(rim-0.104)*7.0)),0.105);
		rgb = vec3(0.28,0.129,0.054)*plank * (COLOR.r > 1.2 ? vec3(2.4,2.7,1.0) : vec3(1.0));
	}
	if (grid) {
		float edge = min(min(tile.x,1.0-tile.x),min(tile.y,1.0-tile.y));
		rgb *= mix(0.50,1.0,smoothstep(0.005,0.014,edge));
	}
	ALBEDO = rgb * mix(vec3(0.38,0.50,0.65), vec3(1.0),shade);
}
