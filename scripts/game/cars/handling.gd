extends RefCounted

## Physical quantities are in SI units. The table uses km/h for the speed
## limiter, Hz for the suspension and fractions for the front axle loads.
##                   kg    km/h   m/s²   μ    Hz   front weight, front drive
const CLASSES := {
	"compact":   [1020, 157, 5.25, 1.01, 1.94, .59, 1.0],
	"hatchback": [1220, 171, 5.65, 1.05, 2.02, .58, 1.0],
	"sedan":     [1530, 192, 6.05, 1.07, 2.00, .54, .57],
	"wagon":     [1680, 186, 5.80, 1.04, 1.94, .54, .49],
	"taxi":      [1840, 162, 5.10, 1.00, 1.90, .55, .72],
	"classic":   [1870, 175, 5.25,  .98, 1.78, .54, 0.0],
	"sport":     [1370, 230, 7.70, 1.17, 2.34, .51, .17],
	"supercar":  [1520, 282, 9.40, 1.24, 2.62, .43, .19],
	"suv":       [2070, 178, 5.50, 1.00, 1.91, .54, .46],
	"pickup":    [2190, 171, 5.30,  .98, 1.84, .56, .28],
	"van":       [2470, 148, 4.35,  .96, 1.81, .55, .51],
	"utility":   [3670, 129, 3.65,  .94, 1.78, .50, .19],
	"service":   [3020, 135, 4.15,  .95, 1.83, .52, .35],
	"transit":   [6090, 106, 3.15,  .90, 1.72, .46, .10],
	"camper":    [4780, 122, 3.30,  .91, 1.74, .48, .13],
}

var mass: float
var top_speed: float
var acceleration: float
var coast: float
var grip: float
var corner_grip: float
var spring: float
var damper: float
var front_weight: float
var front_drive: float
var wheelbase: float
var center: Vector3
var inertia: Vector3
var steering_lock: float
var steering_rate: float
var electric: bool
var power_bias := 0.0


func _init(spec: Dictionary) -> void:
	var length: float = spec.length
	var width: float = spec.width
	var height: float = spec.height
	var axles: Vector2 = spec.axles
	wheelbase = axles.y - axles.x
	var category: String = spec.category
	if spec.id == "tidepool":
		category = "suv"
	if spec.id == "oriole":
		category = "wagon"
	var tuning: Array = CLASSES.get(category, CLASSES.sedan)
	mass = tuning[0] * clampf(pow(length / 4.67, .42), .87, 1.17)
	top_speed = tuning[1] / 3.6
	acceleration = tuning[2]
	grip = tuning[3]
	var frequency: float = tuning[4]
	front_weight = tuning[5]
	front_drive = tuning[6]
	electric = spec.id in ["arcflash", "kelp"]
	match category:
		"classic":
			power_bias = .55
		"sport", "supercar":
			power_bias = 1.0
	match spec.id:
		"seawall":
			top_speed = 16.0
			acceleration = 2.85
		"arcflash":
			front_drive = .4
			acceleration = 10.4
			power_bias = .06
		"redtail":
			acceleration = 6.85
			power_bias = 1.0
		"alta_rally":
			front_drive = .50
			frequency = 2.16
			power_bias = .15
		"kelp":
			mass = 890.0
			top_speed = 34.0
	coast = 1.66 if electric else lerpf(1.25, 1.57, smoothstep(3., 9., acceleration))
	# Wheel travel includes tyre compliance. Keep the rack response tied
	# to the nominal setup while the body rides on a softer effective rate.
	var omega := TAU * frequency * .88
	# Extra lateral grip at speed is smaller on commercial tyres.
	corner_grip = lerpf(.105, .035, smoothstep(1600., 3100., mass))
	spring = omega * omega
	damper = 2.0 * .70 * omega
	# Front/rear static loads follow the actual, often asymmetric, axle offsets.
	# Keep enough weight on the inside wheels of tall vehicles. The battery
	# pack of the short EV sits low between the axles.
	var height_limit := .34 if electric else .385
	center = Vector3(0, clampf(height * .315, .315, float(spec.track) * height_limit),
		lerpf(axles.y, axles.x, front_weight))
	var pitch := pow(length * .265, 2.0)
	var roll := pow(width * .29, 2.0)
	var vertical := pow(height * .20, 2.0)
	inertia = mass * Vector3(pitch + vertical, pitch + roll, roll + vertical)
	steering_lock = deg_to_rad(clampf(35.0 + (wheelbase - 2.7) * 3.0, 32.0, 41.0))
	steering_rate = clampf(2.0 * frequency - .56, 2.72, 4.46)


## Let rear-drive cars use more of the tyre for thrust when the driver
## commits to a bend. Return lateral reserve on lift, countersteer or a slide.
func power_oversteer(forward: float, pedal: float, steer: float, side: float) -> float:
	if power_bias == 0.0 or pedal < .55 or forward < 5.0 or forward > 32.0:
		return 0.0
	var angle := -signf(steer) * side / forward
	var corner := smoothstep(.22, .76, absf(steer)) * smoothstep(.55, 1.0, pedal)
	var speed := smoothstep(5.0, 10.0, forward) * (1.0 - smoothstep(22.0, 32.0, forward))
	var catch := smoothstep(-.10, -.01, angle) * (1.0 - smoothstep(.14, .28, angle))
	return power_bias * corner * speed * catch
