shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Each laminated pane is a single sheet, viewed from the road or the seats.
#include "res://scripts/vehicles/laminated_glass.gdshaderinc"
