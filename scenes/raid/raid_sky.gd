## 하늘: 시간대와 날씨마다의 해(방향·색·그림자), 그늘의 색, 안개. 밤과 지하에는 해가 없고 모두 군청에 잠긴다.
## 시간대가 없는 지도(거점, 테스트)는 늘 같은 회색 빛이다. 색은 raid_fx.gd의 팔레트(SUN, SHADE, AWAY)에 있다
extends Node3D

const RaidFx = preload("res://scenes/raid/raid_fx.gd")

const BANDS := {  # 시간대 (data/conditions.json). turn: 해의 [내려다보는 각, 돌린 각], sun: 해의 세기, shade: 그늘의 밝기, haze: 안개의 짙기
	"dawn": {"turn": [-26, 70], "sun": 1.7, "shade": 1.1, "haze": 0.3},
	"day": {"turn": [-48, -62], "sun": 2.1, "shade": 1.6, "haze": 0.0},
	"dusk": {"turn": [-24, -72], "sun": 2.1, "shade": 1.0, "haze": 0.15}}
const HAZES := {"rain": 0.35, "fog": 0.55}  # 흐린 날씨마다 더하는 안개. 해가 가려 그림자가 없다
const OVERCAST := 0.5      # 흐린 날 해의 세기
const DIFFUSE := 1.5       # 흐린 날 그늘의 밝기 배율: 온 하늘이 고르게 밝다
const OVERLAY := 0.7       # 흐린 날의 색이 시간대의 색을 덮는 정도
const HAZE_FROM := 17.0    # 안개가 끼기 시작하는 거리와 가장 짙은 거리 (카메라에서, m)
const HAZE_TO := 42.0
const SHADOW_M := 42.0     # 그림자를 그리는 거리 (카메라에서). 짧을수록 가장자리가 곱다
const FLAT_SUN := 2.2      # 그림자를 끄면 엔진이 해를 덜 밝게 더한다: 그만큼 세게

var env := Environment.new()
var sun := DirectionalLight3D.new()
var level := -1.0          # 불빛이 없는 자리의 밝기: 땅 위는 시간과 날씨, 지하는 늘 어둡다
var night := 0.0           # 등불이 눈에 띄는 정도 0 ~ 1
var gloom := 0.0           # 군청에 잠긴 정도. 새벽과 저녁은 등이 켜져도 0이다
var away := Color.BLACK    # 보이지 않는 자리에 섞는 색, 지도 바깥의 색
var _low := false          # 저사양 모드: 그림자를 그리지 않는다
var _below := false


func setup(low: bool) -> void:
	_low = low
	var world := WorldEnvironment.new()
	world.environment = env
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = HAZE_FROM
	env.fog_depth_end = HAZE_TO
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = SHADOW_M
	sun.shadow_blur = 1.6
	sun.shadow_opacity = 0.92
	add_child(world)
	add_child(sun)


## 시각과 날씨(cond: Weather.condition), 밝기, 지하인지에 맞춘다. 바뀌었으면 true
func change(cond: Dictionary, p_level: float, below: bool) -> bool:
	if p_level == level and below == _below:
		return false
	level = p_level
	_below = below
	var band: Dictionary = {} if below else BANDS.get(cond.get("band", ""), {})
	var weather: String = "" if below else cond.get("weather", "")
	var haze: float = HAZES.get(weather, 0.0)
	night = clampf((1.0 - level) * 2.0, 0.0, 1.0) if band.is_empty() or cond.get("lamps", false) else 0.0
	gloom = night if band.is_empty() else 0.0
	sun.shadow_enabled = not band.is_empty() and haze == 0.0 and not _low
	if band.is_empty():
		var tone := Color.WHITE.lerp(RaidFx.GLOOM, gloom)
		sun.rotation_degrees = Vector3(-60, 30, 0)
		sun.light_color = tone
		sun.light_energy = level
		env.ambient_light_color = Color(0.5, 0.5, 0.5) * level * tone
		env.ambient_light_energy = 1.0
		env.fog_light_color = RaidFx.NIGHT_HAZE
		away = Color.BLACK.lerp(RaidFx.ABYSS, gloom)
	else:
		var over := OVERLAY if haze > 0.0 else 0.0
		sun.rotation_degrees = Vector3(band.turn[0], band.turn[1], 0)
		sun.light_color = RaidFx.SUN[cond.band].lerp(RaidFx.SUN.get(weather, Color.WHITE), over)
		sun.light_energy = OVERCAST if haze > 0.0 else band.sun * (FLAT_SUN if _low else 1.0)
		env.ambient_light_color = RaidFx.SHADE[cond.band].lerp(RaidFx.SHADE.get(weather, Color.WHITE), over)
		env.ambient_light_energy = band.shade * (DIFFUSE if haze > 0.0 else 1.0)
		env.fog_light_color = env.ambient_light_color
		away = RaidFx.AWAY[cond.band].lerp(RaidFx.AWAY.get(weather, Color.WHITE), over)
		haze += band.haze
	env.fog_enabled = haze > 0.0
	env.fog_density = haze
	return true
