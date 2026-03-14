shader_type canvas_item;

uniform float wave_strength = 0.0025; // subtle wobble
uniform float wave_scale = 3.0;       // size of the waves
uniform float wave_speed = 0.5;       // how fast the wobble animates

uniform float ripple_strength = 0.001; // micro ripple
uniform float ripple_scale = 8.0;      // ripple detail
uniform float ripple_speed = 0.8;

float hash(vec2 p){
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p){
    vec2 i = floor(p);
    vec2 f = fract(p);
    float a = hash(i);
    float b = hash(i + vec2(1.0, 0.0));
    float c = hash(i + vec2(0.0, 1.0));
    float d = hash(i + vec2(1.0, 1.0));
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(a, b, u.x) + (c - a) * u.y * (1.0 - u.x) + (d - b) * u.x * u.y;
}

void fragment() {
    vec2 uv = UV;
    float t = TIME;

    // Big slow wave wobble (in-place)
    float w1 = sin((uv.y * wave_scale + t * wave_speed) * 6.28318);
    float w2 = sin((uv.x * (wave_scale * 0.8) + t * (wave_speed * 0.7)) * 6.28318);
    vec2 wave_offset = vec2(w1, w2) * wave_strength;

    // Small noisy ripple (in-place)
    float n = noise(uv * ripple_scale + vec2(t * ripple_speed, t * ripple_speed * 0.7)) - 0.5;
    vec2 ripple_offset = vec2(n, -n) * ripple_strength;

    vec4 col = texture(TEXTURE, uv + wave_offset + ripple_offset);
    COLOR = col;
}
