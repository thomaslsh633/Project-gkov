## 레이드 화면 위 2D 연출: 히트마커, 데미지 숫자, 소리 난 방향, 화면 밖 공격자 화살표, 동료가 알린 적, 화면 밖 탈출 지점.
## UI라서 무채색만 쓴다. 노드를 만들지 않고 _draw로만 그린다. 좌표는 모두 화면 좌표로 받는다.
extends Control

const MARK_SEC := 0.15
const KILL_SEC := 0.3
const NUM_SEC := 0.6
const NUM_RISE := 24.0
const MAX_NUMS := 12
const SOUND_SEC := 0.8
const SOUND_R := 170.0     # 소리 방향 호: 캐릭터에서 떨어진 거리. 그쪽 화면 끝이 가까우면 당기되 몸은 가리지 않는다
const SOUND_R_MIN := 56.0
const SOUND_LEN := 120.0   # 호의 길이
const SOUND_MERGE := deg_to_rad(20.0)  # 이보다 가까운 방향의 소리는 하나로 본다
const SOUND_BLUR := 28.0   # 가장 희미한 소리가 번지는 폭
const EXIT_GAP := 80.0     # 탈출 표시가 캐릭터와 떨어지는 거리
const SPOT_R := 11.0       # 동료가 알린 적: 마름모의 크기
const EDGE := 36.0         # 화면 밖 화살표: 가장자리에서 들어온 거리

var origin := Vector2.ZERO # 캐릭터의 화면 좌표 (매 프레임 갱신). 방향 표시는 모두 여기서 잰다
var numbers := true        # 데미지 숫자 표시 (설정)
var attackers := PackedVector2Array()  # 화면 밖 공격자의 화면 좌표 (매 프레임 갱신)
var spots: Array = []                  # 동료가 알린 적: [화면 좌표(화면 밖이면 가장자리), 거리, 진하기, 화면 밖인지] (매 프레임 갱신)
var exit_area := Rect2()               # 탈출 표시가 움직이는 영역 (버튼 없는 안쪽)
var exit_dir := Vector2.ZERO           # 화면 밖 탈출 지점 쪽 (화면에 보이면 0: 바닥 이름표로 충분하다)
var exit_text := ""
var _marks: Array = []     # {pos, t, kill}
var _nums: Array = []      # {pos, text, t, big, head}
var _sounds: Array = []    # {angle, clear, t}


## 내가 맞힌 적: 화면 좌표, 피해량(소수 첫째 자리까지), 이번 탄에 죽었는지, 머리에 맞았는지. 숫자는 체력 막대를 가리지 않게 그 오른쪽에
func hit(pos: Vector2, damage: float, kill: bool, head := false) -> void:
	_marks.append({"pos": pos, "t": KILL_SEC if kill else MARK_SEC, "kill": kill})
	if numbers:
		if _nums.size() >= MAX_NUMS:
			_nums.pop_front()
		_nums.append({"pos": pos + Vector2(randf_range(38.0, 52.0), randf_range(-34.0, -14.0)), "text": "%.1f" % damage, "t": NUM_SEC, "big": kill or head, "head": head})
	queue_redraw()


## 보이지 않는 곳에서 난 소리: 화면에서의 방향과 선명도(0~1). 같은 쪽에서는 지금 더 선명한 것 하나만 남는다
func sound(angle: float, clear: float) -> void:
	var near := _sounds.filter(func(s): return absf(angle_difference(s.angle, angle)) < SOUND_MERGE)
	if near.any(func(s): return s.clear * s.t / SOUND_SEC > clear):
		return
	for s in near:
		_sounds.erase(s)
	_sounds.append({"angle": angle, "clear": clear, "t": SOUND_SEC})
	queue_redraw()


func set_origin(p: Vector2) -> void:
	if not p.is_equal_approx(origin):
		origin = p
		queue_redraw()


func set_attackers(points: PackedVector2Array) -> void:
	if points.is_empty() and attackers.is_empty():
		return
	attackers = points
	queue_redraw()


func set_spots(list: Array) -> void:
	if list.is_empty() and spots.is_empty():
		return
	spots = list
	queue_redraw()


func set_exit(dir: Vector2, text: String) -> void:
	if dir == exit_dir and text == exit_text:
		return
	exit_dir = dir
	exit_text = text
	queue_redraw()


## 화면 밖 target을 가리키는 가장자리 점: center에서 target으로 가는 선이 (안쪽으로 margin만큼 줄인) 화면 사각형과 만나는 곳
static func edge_point(rect: Rect2, center: Vector2, target: Vector2, margin: float) -> Vector2:
	var r := rect.grow(-margin)
	var d := target - center
	var t := INF
	if d.x != 0.0:
		t = minf(t, ((r.end.x if d.x > 0.0 else r.position.x) - center.x) / d.x)
	if d.y != 0.0:
		t = minf(t, ((r.end.y if d.y > 0.0 else r.position.y) - center.y) / d.y)
	return center + d * clampf(t, 0.0, 1.0)


func _process(dt: float) -> void:
	if _marks.is_empty() and _nums.is_empty() and _sounds.is_empty():
		return
	for list in [_marks, _nums, _sounds]:
		for it in list:
			it.t -= dt
		list.assign(list.filter(func(it): return it.t > 0.0))
	queue_redraw()


func _draw() -> void:
	var view := get_viewport_rect()
	for m in _marks:  # 맞은 자리 둘레의 짧은 사선 4개. 처치는 더 크고 굵게
		var r: float = 9.0 if m.kill else 6.0
		var w: float = 3.0 if m.kill else 2.0
		for k in 4:
			var d := Vector2.from_angle(PI / 4.0 + k * PI / 2.0)
			draw_line(m.pos + d * r, m.pos + d * (r + 8.0), Color(1, 1, 1, 0.95), w, true)
	var font := get_theme_default_font()
	for n in _nums:  # 위로 떠오르며 사라진다
		var a: float = n.t / NUM_SEC
		var size: int = 22 if n.big else 17
		var p: Vector2 = n.pos - Vector2(0, NUM_RISE * (1.0 - a))
		var w := font.get_string_size(n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		draw_string_outline(font, p - Vector2(w / 2.0, 0), n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.7 * a))
		for k in 2 if n.head else 1:  # 머리 명중은 한 번 더 겹쳐 굵게
			draw_string(font, p - Vector2(w / 2.0 - k, 0), n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 1, 1, a))
	for s in _sounds:  # 캐릭터 둘레의 호. 선명한 소리는 밝고 굵은 선, 희미한 소리는 옅게 번진 띠
		var rim := edge_point(view, origin, origin + Vector2.from_angle(s.angle) * view.size.length(), EDGE)
		var r := clampf(origin.distance_to(rim), SOUND_R_MIN, SOUND_R)
		var half := minf(SOUND_LEN / r, PI / 2.0) / 2.0
		var a: float = lerpf(0.05, 0.6, s.clear) * s.t / SOUND_SEC
		var pts := PackedVector2Array()
		var tint := PackedColorArray()
		for i in 21:
			pts.append(origin + Vector2.from_angle(s.angle + half * (i / 10.0 - 1.0)) * r)
			tint.append(Color(1, 1, 1, a * sin(PI * i / 20.0)))  # 양 끝은 옅어진다
		for k in 5:  # 겹친 가운데가 가장 밝다
			draw_polyline_colors(pts, tint, lerpf(4.0, 10.0, s.clear) + k / 4.0 * SOUND_BLUR * (1.0 - s.clear), true)
	if exit_dir != Vector2.ZERO:  # 속이 빈 꺾쇠 두 개 + 거리
		var from := origin.clamp(exit_area.position, exit_area.end)
		var p := edge_point(exit_area, from, from + exit_dir * view.size.length(), 0.0)
		if p.distance_to(origin) < EXIT_GAP:  # 캐릭터가 그쪽 가장자리에 있다: 겹치지 않게 옆에, 화면 안쪽으로
			var side := exit_dir.orthogonal()
			p = origin + side * (EXIT_GAP if side.dot(exit_area.get_center() - origin) >= 0.0 else -EXIT_GAP)
		for k in 2:
			var tip := p + exit_dir * (10.0 - k * 9.0)
			var s := exit_dir.orthogonal() * 9.0
			draw_polyline(PackedVector2Array([tip - exit_dir * 9.0 + s, tip, tip - exit_dir * 9.0 - s]), Color(1, 1, 1, 0.9 - 0.4 * k), 3.0, true)
		var w := font.get_string_size(exit_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var at := p - exit_dir * (16.0 + w / 2.0) + Vector2(-w / 2.0, 5.0)
		draw_string_outline(font, at, exit_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.6))
		draw_string(font, at, exit_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.9))
	var named := []
	for s in spots:  # 속이 빈 마름모 안의 느낌표 + 거리. 붙어 있으면 거리는 하나만. 화면 밖이면 그쪽을 가리키는 꺾쇠를 더한다
		var d := PackedVector2Array([Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP])
		for i in d.size():
			d[i] = s[0] + d[i] * SPOT_R
		draw_colored_polygon(d.slice(0, 4), Color(0, 0, 0, 0.5 * s[2]))
		draw_polyline(d, Color(1, 1, 1, 0.95 * s[2]), 2.0, true)
		draw_line(s[0] - Vector2(0, 5), s[0] + Vector2(0, 1), Color(1, 1, 1, s[2]), 2.0)
		draw_circle(s[0] + Vector2(0, 4.5), 1.3, Color(1, 1, 1, s[2]))
		var out: Vector2 = (s[0] - origin).normalized() if s[3] else Vector2.ZERO
		if s[3]:
			var tip: Vector2 = s[0] + out * (SPOT_R + 14.0)
			var side := out.orthogonal() * 9.0
			draw_polyline(PackedVector2Array([tip - out * 9.0 + side, tip, tip - out * 9.0 - side]), Color(1, 1, 1, 0.95 * s[2]), 3.0, true)
		if named.any(func(p): return p.distance_to(s[0]) < 48.0):
			continue
		named.append(s[0])
		var w := font.get_string_size(s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var at: Vector2 = s[0] + Vector2(-w / 2.0, SPOT_R + 16.0 if out.y <= 0.3 else -SPOT_R - 6.0)  # 꺾쇠와 겹치지 않는 쪽
		draw_string_outline(font, at, s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.6 * s[2]))
		draw_string(font, at, s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.9 * s[2]))
	for t in attackers:  # 가장자리 삼각형이 공격자 쪽을 가리킨다
		var p := edge_point(view, origin, t, EDGE)
		var f := (t - origin).normalized()
		var s := f.orthogonal()
		var tri := PackedVector2Array([p + f * 12.0, p - f * 6.0 + s * 9.0, p - f * 6.0 - s * 9.0])
		draw_colored_polygon(tri, Color(0, 0, 0, 0.5))
		draw_polyline(tri + PackedVector2Array([tri[0]]), Color(1, 1, 1, 0.9), 2.0, true)

