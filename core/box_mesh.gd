## 픽셀 스킨용 박스 메시 생성.
## 박스 전개도(텍셀 단위, 원점 uv=(u,v), 크기 w×h×d):
##   윗줄  [u+d, v] 윗면 w×d | [u+d+w, v] 아랫면 w×d
##   아랫줄 [u, v+d] 오른쪽 d×h | 앞 w×h | 왼쪽 d×h | 뒤 w×h
## 캐릭터 앞면은 +Z, 캐릭터의 오른쪽은 -X.
extends RefCounted


## origin: 박스 최소 모서리(텍셀, 피벗 기준) / inflate: 바깥 레이어 팽창(텍셀)
static func build(size: Array, uv: Array, origin: Array, inflate: float, texture_size: float, meters_per_texel: float) -> ArrayMesh:
	var w := float(size[0])
	var h := float(size[1])
	var d := float(size[2])
	var u := float(uv[0])
	var v := float(uv[1])
	var m := meters_per_texel
	var x0 := (float(origin[0]) - inflate) * m
	var y0 := (float(origin[1]) - inflate) * m
	var z0 := (float(origin[2]) - inflate) * m
	var x1 := (float(origin[0]) + w + inflate) * m
	var y1 := (float(origin[1]) + h + inflate) * m
	var z1 := (float(origin[2]) + d + inflate) * m

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 각 면: 바깥에서 봤을 때 좌상, 우상, 우하, 좌하 순서 + 텍셀 사각형
	_quad(st, Vector3.BACK, [Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3(x0, y0, z1)],
			Rect2(u + d, v + d, w, h), texture_size)  # 앞 (+Z)
	_quad(st, Vector3.LEFT, [Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(x0, y0, z0)],
			Rect2(u, v + d, d, h), texture_size)  # 오른쪽 (-X)
	_quad(st, Vector3.RIGHT, [Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1)],
			Rect2(u + d + w, v + d, d, h), texture_size)  # 왼쪽 (+X)
	_quad(st, Vector3.FORWARD, [Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(x0, y0, z0), Vector3(x1, y0, z0)],
			Rect2(u + 2 * d + w, v + d, w, h), texture_size)  # 뒤 (-Z)
	_quad(st, Vector3.UP, [Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1)],
			Rect2(u + d, v, w, d), texture_size)  # 윗면
	_quad(st, Vector3.DOWN, [Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x0, y0, z0)],
			Rect2(u + d + w, v, w, d), texture_size)  # 아랫면
	return st.commit()


## Godot는 시계 방향 감김이 앞면이다: (좌상, 우상, 우하), (좌상, 우하, 좌하)
static func _quad(st: SurfaceTool, normal: Vector3, c: Array, r: Rect2, tex: float) -> void:
	var uvs := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(normal)
		st.set_uv(uvs[i] / tex)
		st.add_vertex(c[i])
