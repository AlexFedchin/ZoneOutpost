// Windows opened while you are inside: up to 16 boxes (world -> unit box) through which the
// wall layers (room wall, plain wall, facade) are cut away. interiors.gd sets them.
// cut_inv holds each box as four vec4 (the columns of a mat4; a mat4 array crashes Godot 4.7).
uniform int cut_count = 0;
uniform vec4 cut_inv[64];

bool cut_out(vec3 p) {
	for (int i = 0; i < cut_count; i++) {
		int k = i * 4;
		vec3 q = (mat4(cut_inv[k], cut_inv[k + 1], cut_inv[k + 2], cut_inv[k + 3]) * vec4(p, 1.0)).xyz;
		if (abs(q.x) < 1.0 && abs(q.y) < 1.0 && abs(q.z) < 1.0) return true;
	}
	return false;
}
