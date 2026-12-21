## 세이브 파일 입출력. 쓰는 도중 앱이 꺼져도 마지막 정상 세이브가 남는다.
##   쓰기: path.tmp에 쓰기 -> 기존 path를 path.bak으로 -> path.tmp를 path로
##   읽기: path, path.bak 순서로 후보를 돌려준다 (호출 측이 해석 가능한 첫 번째를 쓴다)
extends RefCounted


static func write_atomic(path: String, text: String) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("세이브 쓰기 실패: %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(text)
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path + ".bak")
		DirAccess.rename_absolute(path, path + ".bak")
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		push_error("세이브 교체 실패: %s (%s)" % [path, error_string(err)])
	return err == OK


static func candidates(path: String) -> Array:
	var out := []
	for p in [path, path + ".bak"]:
		if FileAccess.file_exists(p):
			out.append(FileAccess.get_file_as_string(p))
	return out


## 읽을 수 없는 세이브는 지우지 않고 옆으로 옮겨 둔다 (복구 가능성 보존).
static func quarantine(path: String) -> void:
	var stamp := str(int(Time.get_unix_time_from_system()))
	for p in [path, path + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.rename_absolute(p, "%s.corrupt-%s" % [p, stamp])
