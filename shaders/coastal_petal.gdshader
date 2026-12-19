shader_type spatial;
render_mode cull_disabled, diffuse_burley, depth_draw_opaque;

// Fan leaves and petals have solid geometry and no texture mask.
#define SOLID_FOLIAGE
#include "res://shaders/coastal_foliage.gdshaderinc"
