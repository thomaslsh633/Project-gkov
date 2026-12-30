## 게임 화면 위에 겹쳐 그리는 표시: 사격각(AimView), 상호작용 원(Ring), 체력 막대와 적의 상태(HealthBars).
## raid_hud.gd가 화면 좌표로 바꾼 값을 넣어 준다. 히트마커·데미지 숫자·방향 표시는 fx_overlay.gd.
extends RefCounted


## 사격각: 탄퍼짐만큼 벌어진 반투명 부채꼴 하나. 멈춰 겨눌수록 좁아져 끝내 한 줄의 사격선이 된다.
## 내 총알 위에 겹치므로 총알이 비쳐 보일 만큼만: 면은 거의 투명하게, 테두리 선은 조금 진하게. 맞는 적이 있으면 진해진다. 조준 중이 아니면 그리지 않는다.
## 부채꼴 끝의 눈금 4개는 퍼짐만큼 벌어지고, 모일수록 붙는다 (십자선이 아니라 부채꼴의 일부).
class AimView extends Control:
	const LINE_PX := 3.0  # 끝 폭이 이보다 좁으면 선으로 그린다
	const TICK := 10.0
	const TICK_PX := 300.0  # 총의 사거리 끝은 화면 밖일 수 있어 눈금은 이 거리 안에 그린다
	var origin := Vector2.ZERO
	var fan := PackedVector2Array()  # 바깥 테두리. 벽을 따라 꺾인다
	var end := Vector2.ZERO
	var on_enemy := false
	var foot := Vector2.ZERO  # end의 바로 아래 땅
	var story := ""     # 겨누는 층의 이름. 비어 있으면 높이를 그리지 않는다
	var laser := false  # 레이저 부착물: 가운데 사격선을 늘 그린다

	func _draw() -> void:
		if fan.is_empty():
			return
		var edge := Color(1, 1, 1, 0.3 if on_enemy else 0.18)
		if laser:
			draw_line(origin, end, Color(1, 1, 1, 0.35), 1.5, true)
			draw_circle(end, 3.5, Color(1, 1, 1, 0.8))
		if absf(origin.direction_to(fan[0]).angle_to(origin.direction_to(fan[-1]))) * origin.distance_to(end) < LINE_PX:
			draw_line(origin, end, edge, 2.0, true)
		else:
			var pts := PackedVector2Array([origin]) + fan
			var tris := PackedInt32Array()  # 벽에 붙어 점이 겹쳐도 실패하지 않게 삼각형을 직접 나눈다
			for i in range(1, fan.size()):
				tris.append_array([0, i, i + 1])
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), tris, pts, [Color(1, 1, 1, 0.05 if on_enemy else 0.03)])
			pts.append(origin)
			draw_polyline(pts, edge, 1.5, true)
		for i in 4:
			var at := fan[i * (fan.size() - 1) / 3]
			var d := origin.direction_to(at)
			var far := minf(TICK_PX, origin.distance_to(at))
			draw_line(origin + d * maxf(0.0, far - TICK), origin + d * far, Color(1, 1, 1, 0.45), 2.5, true)
		if story != "":
			var at := origin + (end - origin).limit_length(INF if on_enemy else TICK_PX)
			if on_enemy:  # 맞는 곳에서 바닥까지: 화면만 보고 얼마나 높은지 알 수 있게
				draw_line(end, foot, Color(1, 1, 1, 0.6), 1.5, true)
				draw_line(foot - Vector2(7, 0), foot + Vector2(7, 0), Color(1, 1, 1, 0.6), 1.5, true)
			draw_string_outline(get_theme_default_font(), at + Vector2(22, 6), story, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color(0, 0, 0, 0.7))
			draw_string(get_theme_default_font(), at + Vector2(22, 6), story, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)


## 상호작용 표시: 대상 한가운데 작은 흰 원. 수색이 진행되면 차오르고 끝나면 꽉 찬 원
class Ring extends Control:
	const R := 10.0
	var ratio := -1.0

	func _draw() -> void:
		draw_circle(Vector2.ZERO, R, Color(0, 0, 0, 0.3))
		draw_arc(Vector2.ZERO, R, 0, TAU, 32, Color(1, 1, 1, 0.95), 2.0, true)
		if ratio >= 1.0:
			draw_circle(Vector2.ZERO, R, Color(1, 1, 1, 0.9))
		elif ratio > 0.0:
			var pts := PackedVector2Array([Vector2.ZERO])
			for i in 25:
				pts.append(Vector2.from_angle(-PI / 2.0 + TAU * ratio * i / 24.0) * (R - 1.0))
			draw_colored_polygon(pts, Color(1, 1, 1, 0.8))


## 캐릭터 머리 위 체력 막대와 상태 표시. items: [{id: 누구인지, pos: 머리 꼭대기의 화면 좌표, ratio: 0~1 (없으면 막대 없음),
## mark: "" | "?"(의심) | "!"(발견) | "reload"(재장전 중), fill: 나를 알아본 정도 0~1(배지의 테두리가 차오른다), say: 외침 말풍선, story: 위층에 있으면 "▲2층"}]. 머리에서 GAP만큼 띄워 캐릭터를 가리지 않는다.
## 줄어든 체력은 옅은 잔상으로 잠깐 남는다.
class HealthBars extends Control:
	const W := 48.0
	const H := 6.0
	const GAP := 14.0
	const HOLD := 0.12        # 맞은 만큼을 밝고 굵게 보여 주며 멈춰 있는 시간
	const DRAIN := 1.2        # 그 뒤 깎여 나가는 빠르기 (초당 비율)
	const HIT := 0.01         # 이보다 작게 줄면 맞은 것이 아니다 (출혈은 조금씩 줄어든다)
	var items: Array = []
	var _cuts := {}           # id -> {ratio: 지난번 체력, ghost: 깎이는 중인 막대, t: 맞고 지난 시간}

	func _process(dt: float) -> void:
		for it in items:
			var r: float = it.get("ratio", -1.0)
			var c: Dictionary = _cuts.get_or_add(it.id, {"ratio": 1.0, "ghost": 1.0, "t": HOLD})  # 막대가 없던 적은 가득 찬 상태에서 줄어든다
			r = 1.0 if r < 0.0 else r
			c.t = 0.0 if c.ratio - r > HIT else c.t + dt
			c.ratio = r
			c.ghost = maxf(r, c.ghost - (DRAIN * dt if c.t >= HOLD else 0.0))

	func _draw() -> void:
		for it in items:
			var top: Vector2 = it.pos - Vector2(0, GAP)
			if it.get("ratio", -1.0) >= 0.0:
				var r := Rect2(top - Vector2(W / 2.0, H), Vector2(W, H))
				draw_rect(r, Color(0, 0, 0, 0.55))
				var left := W * clampf(it.ratio, 0.0, 1.0)
				draw_rect(Rect2(r.position, Vector2(left, H)), Color(1, 1, 1, 0.8))
				var c: Dictionary = _cuts.get(it.id, {"ghost": 0.0, "t": HOLD})
				var pop := maxf(0.0, 1.0 - c.t / HOLD)  # 맞은 순간 굵게 튀어나왔다가 가라앉는다
				if W * c.ghost > left:
					draw_rect(Rect2(r.position + Vector2(left, 0), Vector2(W * c.ghost - left, H)).grow_individual(0, 3.0 * pop, 0, 3.0 * pop), Color(1, 1, 1, lerpf(0.45, 1.0, pop)))
				top.y -= H + 4.0
			var story: String = it.get("story", "")
			if story != "":  # 막대나 배지의 오른쪽
				var at: Vector2 = it.pos - Vector2(-W / 2.0 - 5.0, GAP - 3.0)
				draw_string_outline(get_theme_default_font(), at, story, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0, 0, 0, 0.7))
				draw_string(get_theme_default_font(), at, story, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
			var mark: String = it.get("mark", "")
			if it.get("say", "") != "":
				_bubble(top - Vector2(0, 28.0 if mark != "" else 0.0), it.say)
			if mark == "":
				continue
			var c := top - Vector2(0, 13)  # 지름 24 배지
			draw_circle(c, 12.0, Color(0, 0, 0, 0.6))
			draw_arc(c, 12.0, -PI / 2.0, -PI / 2.0 + TAU * it.get("fill", 1.0), 24, Color(1, 1, 1, 0.9), 1.5 if mark == "?" and it.get("fill", 1.0) >= 1.0 else 2.5, true)
			if mark == "reload":  # 돌아가는 화살표
				draw_arc(c, 6.0, -PI * 0.4, PI * 1.2, 16, Color.WHITE, 2.0, true)
				var tip := c + Vector2.from_angle(-PI * 0.4) * 6.0
				draw_colored_polygon(PackedVector2Array([tip + Vector2(-4, -3), tip + Vector2(3, -4), tip + Vector2(1, 3)]), Color.WHITE)
			else:
				var font := get_theme_default_font()
				var w := font.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
				draw_string(font, c + Vector2(-w / 2.0, 6.5), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)

	## 말풍선: at = 아래쪽 가운데
	func _bubble(at: Vector2, text: String) -> void:
		var font := get_theme_default_font()
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_rect(Rect2(at - Vector2(w / 2.0 + 8.0, 26.0), Vector2(w + 16.0, 24.0)), Color(0, 0, 0, 0.65))
		draw_string(font, at + Vector2(-w / 2.0, -8.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.95))
