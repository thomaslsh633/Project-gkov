## 재질이 있는 엄폐물과 벽: 총알이 뚫거나 막히고, 내구도가 다하면 부서진다. sim = RaidSim.
## 재질은 data/props.json에 있다: pen 뚫는 데 필요한 관통(없으면 못 뚫음), keep 뚫고 난 총알에 남는 피해, hp 한 칸의 내구도(없으면 안 부서짐).
## 놓인 물건은 sim.props에, 칸마다의 주인은 sim.prop_on에 있다. 석고 벽은 물건이 아니라 경계(Grid.THIN)다. 주인 없는 낮은 엄폐물과 일반 벽은 콘크리트다
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Heights = preload("res://core/heights.gd")

const THIN := "plaster"  # Grid.THIN의 재질
const EDGE := 0.002  # 뚫고 나온 총알을 경계에서 떼어 놓는 거리 (m)
const KINDS := ["wood", "sandbag", THIN]  # 코드가 이름으로 쓰는 재질 (나무는 실내의 낮은 물건)


## 배치(layout.props의 {kind, rect})를 놓는다. 낮은 엄폐물이 실제로 선 칸만 차지한다
static func setup(sim) -> void:
	for p in sim.layout.get("props", []):
		var cells := []
		for i in p.rect.get_area():
			var c: Vector2i = p.rect.position + Vector2i(i % p.rect.size.x, i / p.rect.size.x)
			if Grid.at(sim.layout.walls, sim.layout.size, c) == Grid.COVER and not sim.prop_on.has(c):
				cells.append(c)
				sim.prop_on[c] = sim.props.size()
		sim.props.append({"kind": p.kind, "rect": p.rect, "cells": cells, "hp": float(sim.db.props[p.kind].get("hp", INF)) * cells.size(), "whole": cells.size()})


## 총알 b가 stop에서 멈췄다. 무엇에 맞았는지 따져 피해를 주고, 뚫으면 그 너머의 자리와 줄어든 무기를 돌려준다
## {surface: 재질("" = 콘크리트), line: 석고 벽의 경계(아니면 ZERO), at: 맞은 자리, out: 뚫고 나온 자리(못 뚫으면 없음), w: 그 뒤의 무기}
static func strike(sim, b: Dictionary, stop: Vector2, alt: float) -> Dictionary:
	var walls: PackedByteArray = sim.layout.walls
	var size: Vector2i = sim.layout.size
	var row := Vector2.ZERO  # 높이로 나는 총알은 평면 자리에 있다: 그 높이의 층에서 찾는다
	if b.lofty:
		var k := 0 if alt < Heights.TOP else clampi(int(alt / Grid.STORY), 1, sim.sky.size() - 1)  # Heights.ray와 같은 층
		row.y = k * sim.rows
		if k > 0:
			walls = sim.sky[k].low
			size.y = sim.rows
	var met := Grid.struck(walls, size, stop, b.dir)
	if met.is_empty():
		return {"surface": "", "line": Vector2i.ZERO, "at": stop + row}
	var i: int = -1 if met.dir != Vector2i.ZERO else sim.prop_on.get(met.cell + Vector2i(row), -1)
	var kind: String = THIN if met.thin else sim.props[i].kind if i >= 0 else ""
	var out := {"surface": kind, "line": met.dir if met.thin else Vector2i.ZERO, "at": stop + b.dir * met.dist + row if met.thin else stop + row}
	if kind == "":
		return out
	var m: Dictionary = sim.db.props[kind]
	var keep := float(m.keep) if m.has("pen") and float(b.w.penetration) >= float(m.pen) else 0.0
	if i >= 0:
		var force := float(b.w.damage) / int(b.w.get("pellets", 1))
		hurt(sim, i, force)
		if sim.props[i].cells.is_empty():  # 부순 총알은 쓰고 남은 힘으로 지나간다
			keep = maxf(keep, -sim.props[i].hp / force)
	if keep <= 0.0:
		return out
	# 나온 자리는 늘 들어간 경계의 너머다: 2mm도 못 지나는 모서리나 벽과 나란한 총알이 제자리에서 다시 부딪히지 않게 그 안쪽으로 맞춘다
	# 석고 벽은 경계를 막 넘은 곳. 그 칸이 막혔으면 거기서 끝난다. 물건은 그 자리를 벗어나기 직전 (바로 뒤의 벽은 다음 번에 부딪힌다)
	if met.thin:
		var axis := 0 if met.dir.x != 0 else 1
		out.out = stop + b.dir * met.dist
		out.out[axis] = met.cell[axis] + EDGE * signf(b.dir[axis])
		if Grid.is_wall(walls, size, Grid.cell_of(out.out)):
			out.erase("out")
			return out
	else:
		var r := Rect2(sim.props[i].rect)
		r.position -= row
		out.out = (stop + b.dir * maxf(met.dist + EDGE, Grid.ray(walls, size, stop, b.dir, _leaves(r, stop, b.dir)))).clamp(r.position + Vector2.ONE * EDGE, r.end - Vector2.ONE * EDGE)
	out.w = b.w.merged({"damage": float(b.w.damage) * keep}, true)
	return out


## at에서 dir로 뻗은 선이 네모 r을 벗어나는 거리
static func _leaves(r: Rect2, at: Vector2, dir: Vector2) -> float:
	var out := INF
	for k in 2:
		if dir[k] != 0.0:
			out = minf(out, ((r.end[k] if dir[k] > 0.0 else r.position[k]) - at[k]) / dir[k])
	return out


## 폭발 d(반지름 radius, 피해 damage)가 at 둘레의 물건을 부순다. 벽 뒤의 것은 안전하고, 낮은 것끼리는 가리지 않는다. 드러난 칸마다 피해를 받는다
static func blast(sim, at: Vector2, d: Dictionary) -> void:
	var near := Rect2i(Grid.cell_of(at), Vector2i.ONE).grow(ceili(float(d.radius)))
	var hits := {}
	for k in near.get_area():
		var c := near.position + Vector2i(k % near.size.x, k / near.size.x)
		var i: int = sim.prop_on.get(c, -1)
		if i < 0:
			continue
		var p := at.clamp(Vector2(c) + Vector2(0.05, 0.05), Vector2(c) + Vector2(0.95, 0.95))
		var gap := at.distance_to(p)
		if gap <= float(d.radius) and Grid.line_of_sight(sim.layout.walls, sim.layout.size, at, p):
			hits[i] = hits.get(i, 0.0) + float(d.damage) * lerpf(1.0, float(sim.rules.blast_edge_mult), gap / float(d.radius))
	for i in hits:
		hurt(sim, i, hits[i])


static func hurt(sim, i: int, damage: float) -> void:
	var p: Dictionary = sim.props[i]
	p.hp -= damage
	if p.hp > 0.0:
		sim.events.append({"type": "chipped", "index": i})
		return
	for c in p.cells:
		sim.prop_on.erase(c)
		sim.open_cell(c)
	p.cells = []
	sim.events.append({"type": "broken", "index": i, "surface": p.kind, "rect": p.rect})


## 남은 내구도 (1 = 멀쩡함, 0 = 부서짐)
static func left(sim, p: Dictionary) -> float:
	var m: Dictionary = sim.db.props[p.kind]
	return 0.0 if p.cells.is_empty() else p.hp / (float(m.hp) * p.whole) if m.has("hp") else 1.0
