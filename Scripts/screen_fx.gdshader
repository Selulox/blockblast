shader_type canvas_item;
// Scrolls a picture forever with no visible jump.
//  inside_screens OFF: the node's whole image moves.
//  inside_screens ON:  the console stays still and scroll_image moves in its screens.

uniform vec2 speed = vec2(0.02, 0.01); // image widths / heights per second
uniform bool mirror = true;            // hides the edges of non-tiling pictures

uniform bool inside_screens = false;
uniform sampler2D scroll_image : source_color, filter_linear, repeat_enable;
uniform vec4 screen_color : source_color = vec4(0.620, 0.769, 0.106, 1.0); // #9ec41b
uniform float tolerance = 0.06;
uniform float opacity : hint_range(0.0, 1.0) = 0.35;

vec2 moving(vec2 uv) {
	uv += TIME * speed;
	return mirror ? 1.0 - abs(mod(uv, 2.0) - 1.0) : fract(uv);
}

varying vec4 node_tint;

void vertex() {
	node_tint = COLOR;
}

void fragment() {
	if (inside_screens) {
		vec4 base = texture(TEXTURE, UV);
		if (distance(base.rgb, screen_color.rgb) < tolerance) {
			vec4 art = textureLod(scroll_image, moving(UV), 0.0);
			COLOR.rgb = mix(COLOR.rgb, art.rgb, art.a * opacity);
		}
	} else {
		COLOR = textureLod(TEXTURE, moving(UV), 0.0) * node_tint;
	}
}