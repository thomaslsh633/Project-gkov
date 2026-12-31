"""군 병원 지구 도면: docs/hospital-map.json을 위에서 본 그림 두 장(건물·도로, 지하·출구)으로 그리고 배치를 검사한다.
쓰는 법: python3 tools/site_plan.py docs/hospital-map.png docs/hospital-map-under.png  (Pillow 필요)
"""
import heapq, json, math, os, sys
from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
M = json.load(open(os.path.join(ROOT, "docs/hospital-map.json"), encoding="utf-8"))
RULES = json.load(open(os.path.join(ROOT, "data/rules.json"), encoding="utf-8"))
OLD = json.load(open(os.path.join(ROOT, "data/maps.json"), encoding="utf-8"))[0]["size"]
W, H = M["size"]
C = 14           # 1m의 화소. 그린 뒤 반으로 줄인다
MX, MT = 90, 210
X, Y = (lambda x: MX + x * C), (lambda y: MT + y * C)
INK, FAINT = "#111", "#8a8a8a"


def disc(dr, x, y, r, **how):
    dr.ellipse((X(x - r), Y(y - r), X(x + r), Y(y + r)), **how)


def strip(dr, pts, width, fill):  # 모서리가 둥근 띠
    p = [(X(x), Y(y)) for x, y in pts]
    dr.line(p, fill=fill, width=round(width * C), joint="curve")
    for x, y in pts:
        disc(dr, x, y, width / 2, fill=fill)


def rects(dr, areas, fill, grow=0):
    for x, y, w, h in areas:
        dr.rectangle((X(x) - grow, Y(y) - grow, X(x + w) + grow - 1, Y(y + h) + grow - 1), fill=fill)


def dashed(dr, pts, fill, width, on=1.6, off=1.0):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        far = math.dist((x0, y0), (x1, y1))
        dx, dy, at = (x1 - x0) / far, (y1 - y0) / far, 0
        while at < far:
            end = min(at + on, far)
            dr.line((X(x0 + dx * at), Y(y0 + dy * at), X(x0 + dx * end), Y(y0 + dy * end)), fill=fill, width=width)
            at += on + off


def text(dr, at, s, size, fill=INK, anchor="mm", bold=0, halo=None):
    font = ImageFont.truetype(os.path.join(ROOT, "fonts/NotoSansKR-Regular.ttf"), size)
    bold = min(bold, size // 30)  # 작은 한글은 굵게 하면 뭉갠다
    if halo:
        dr.text(at, s, font=font, fill=halo, anchor=anchor, stroke_width=7, stroke_fill=halo)
    dr.text(at, s, font=font, fill=fill, anchor=anchor, stroke_width=bold, stroke_fill=fill)


def mask(draw):
    m = Image.new("1", (X(W) + MX, Y(H) + MT))
    draw(ImageDraw.Draw(m))
    return m


# ---------- 배치 검사 ----------
B = M["buildings"]
road = mask(lambda dr: [strip(dr, r["points"], r["width"], 1) for r in M["roads"]] + [disc(dr, *M["roundabout"], fill=1)])
outside = mask(lambda dr: (dr.rectangle((0, 0, X(W) + MX, Y(H) + MT), fill=1), dr.polygon([(X(x), Y(y)) for x, y in M["fence"]], fill=0)))
each = [mask(lambda dr, b=b: rects(dr, b["areas"], 1)) for b in B]
bad = []
for i, b in enumerate(B):
    if any(v % 4 for a in b["areas"] for v in a[2:]):
        bad.append("%s: 크기가 4의 배수가 아님" % b["name"])
    if ImageChops.logical_and(each[i], road).getbbox():
        bad.append("%s: 도로와 겹침 %s" % (b["name"], ImageChops.logical_and(each[i], road).getbbox()))
    if ImageChops.logical_and(each[i], outside).getbbox():
        bad.append("%s: 울타리 밖" % b["name"])
    bad += ["%s: %s와 겹침" % (b["name"], B[j]["name"]) for j in range(i) if ImageChops.logical_and(each[i], each[j]).getbbox()]
assert not bad, "\n".join(bad)

solid = {(x + i, y + j) for b in B for x, y, w, h in b["areas"] for i in range(w) for j in range(h)}


def walk(at):  # 건물을 돌아가는 걸음 거리(m). 건물을 가로지르면 더 짧다
    far, heap = {at: 0.0}, [(0.0, at)]
    while heap:
        d, (x, y) = heapq.heappop(heap)
        if d > far[(x, y)]:
            continue
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            c, n = (x + dx, y + dy), d + math.hypot(dx, dy)
            if 0 <= c[0] < W and 0 <= c[1] < H and c not in solid and n < far.get(c, 1e9):
                far[c] = n
                heapq.heappush(heap, (n, c))
    return far


run = RULES["player"]["move_speed"]
ground = [e for e in M["exits"] if (e[1], e[2]) not in solid]
for s in M["starts"]:
    far = walk(tuple(s))
    print("시작 %s:" % s, ", ".join("%s %dm(%d초)" % (n, far[(x, y)], far[(x, y)] / run) for n, x, y in ground))
covered = sum(a[2] * a[3] for b in B for a in b["areas"])
print("맵 %d × %d m = %.1f배, 건물 %d동 바닥 %d㎡ (%.0f%%), 모든 층 %d㎡" % (W, H, W * H / (OLD[0] * OLD[1]), len(B), covered, 100 * covered / (W * H), sum(b["floors"] * a[2] * a[3] for b in B for a in b["areas"])))


# ---------- 그리기 ----------
def sheet(path, under):
    im = Image.new("RGB", (X(W) + MX, Y(H) + (340 if under else 1190)), "#ffffff")
    dr = ImageDraw.Draw(im)
    dr.rectangle((X(0), Y(0), X(W), Y(H)), fill="#dfe6d8")  # 바깥 숲
    dr.polygon([(X(x), Y(y)) for x, y in M["fence"]], fill="#f1f3ec")
    dr.polygon([(X(x), Y(y)) for x, y in M["water"]], fill="#bcd3e2")
    rects(dr, M["lawns"], "#d9e6cb")
    rects(dr, [y["area"] for y in M["yards"]], "#dadada")
    for x, y, r in M["helipads"][:1]:
        disc(dr, x, y, r, fill="#dadada")
    for p in M["paths"]:
        strip(dr, p, 1.6, "#ffffff")
    disc(dr, *M["garden"], fill="#ffffff")
    disc(dr, M["garden"][0], M["garden"][1], 3, fill="#bcd3e2")
    for r in M["roads"]:
        strip(dr, r["points"], r["width"] + .5, FAINT)
    x, y, r = M["roundabout"]
    disc(dr, x, y, r + .25, fill=FAINT)
    for q in M["roads"]:
        strip(dr, q["points"], q["width"], "#c4c4c4")
    disc(dr, x, y, r, fill="#c4c4c4")
    disc(dr, x, y, r - 6, fill="#d9e6cb", outline=FAINT, width=4)
    for q in M["roads"]:
        if q["width"] >= 6:
            dashed(dr, q["points"], "#ffffff", 4, 2.4, 2.4)
    for line in M["rails"]:
        for (x0, y0), (x1, y1) in zip(line, line[1:]):
            far = math.dist((x0, y0), (x1, y1))
            nx, ny = (y1 - y0) / far, -(x1 - x0) / far
            for k in range(int(far / 1.5) + 1):
                px, py = x0 + (x1 - x0) * k * 1.5 / far, y0 + (y1 - y0) * k * 1.5 / far
                dr.line((X(px - nx * 1.4), Y(py - ny * 1.4), X(px + nx * 1.4), Y(py + ny * 1.4)), fill="#9a8f80", width=5)
            for o in (-.8, .8):
                dr.line((X(x0 + nx * o), Y(y0 + ny * o), X(x1 + nx * o), Y(y1 + ny * o)), fill="#4a4a4a", width=4)
    rects(dr, [M["platform"]], "#cfcac0")
    dr.rectangle((X(0) - MX, Y(0) - 60, X(0) - 1, Y(H) + 60), fill="#ffffff")  # 종이 밖으로 나간 도로
    dr.rectangle((X(W) + 1, Y(0) - 60, X(W) + MX, Y(H) + 60), fill="#ffffff")
    dr.rectangle((X(0), Y(0) - 110, X(W), Y(0) - 1), fill="#ffffff")
    f = M["fence"] + M["fence"][:1]
    dr.line([(X(x), Y(y)) for x, y in f], fill="#7a3b32", width=8, joint="curve")
    for x, y, *_ in M["gates"]:
        side = x in (6, 264)
        dr.rectangle((X(x - (.6 if side else 4)), Y(y - (4 if side else .6)), X(x + (.6 if side else 4)), Y(y + (4 if side else .6))), fill="#f0b429", outline=INK, width=3)
    for n in range(0, W + 1, 10):  # 10m 눈금
        dr.line((X(n), Y(0), X(n), Y(H)), fill="#cdd2c8" if n % 50 else "#a9afa3", width=1 if n % 50 else 2)
        text(dr, (X(n), Y(0) - 24), str(n), 24, "#555")
        text(dr, (X(n), Y(H) + 24), str(n), 24, "#555")
    for n in range(0, H + 1, 10):
        dr.line((X(0), Y(n), X(W), Y(n)), fill="#cdd2c8" if n % 50 else "#a9afa3", width=1 if n % 50 else 2)
        text(dr, (X(0) - 14, Y(n)), str(n), 24, "#555", "rm")
        text(dr, (X(W) + 14, Y(n)), str(n), 24, "#555", "lm")
    for i, b in enumerate(B):
        rects(dr, b["areas"], INK if not under else "#777", 4)
    for b in B:
        rects(dr, b["areas"], {1: "#ffffff", 2: "#ece7dc", 3: "#d9cfbb"}[b["floors"]] if not under else "#f7f7f7", -4)
        for i, a in enumerate(b["areas"]):  # 이어진 곳의 선을 지운다
            for q in b["areas"][:i]:
                x0, y0, x1, y1 = max(a[0], q[0]), max(a[1], q[1]), min(a[0] + a[2], q[0] + q[2]), min(a[1] + a[3], q[1] + q[3])
                if x1 >= x0 and y1 >= y0 and (x1 > x0) != (y1 > y0):
                    dr.rectangle((X(x0) + (4 if x1 > x0 else -5), Y(y0) + (4 if y1 > y0 else -5), X(x1) - (5 if x1 > x0 else -4), Y(y1) - (5 if y1 > y0 else -4)),
                                 fill={1: "#ffffff", 2: "#ece7dc", 3: "#d9cfbb"}[b["floors"]] if not under else "#f7f7f7")
    for b in M["bridges"]:
        x, y, w, h = b["area"]
        rects(dr, [b["area"]], "#ffffff")
        dr.rectangle((X(x), Y(y), X(x + w), Y(y + h)), outline=INK, width=5)
        for k in range(1, max(w, h) // 2):
            q = (X(x + 2 * k), Y(y), X(x + 2 * k), Y(y + h)) if w > h else (X(x), Y(y + 2 * k), X(x + w), Y(y + 2 * k))
            dr.line(q, fill=FAINT, width=2)
    for x, y, r in M["tanks"]:
        disc(dr, x, y, r, fill="#ffffff", outline=INK, width=6)
    for x, y, r in M["helipads"]:
        disc(dr, x, y, r - .6, outline=INK, width=5)
        if not under:
            text(dr, (X(x), Y(y)), "H", int(r * 15), bold=3)
    (over_ground if not under else over_under)(dr)
    foot(dr, under)
    im.resize((im.width // 2, im.height // 2), Image.LANCZOS).save(path)


def spot(b):
    if "label" in b:
        return b["label"]
    x, y, w, h = max(b["areas"], key=lambda a: a[2] * a[3])
    return x + w / 2, y + h / 2


NUMBER = {}  # 이름마다 번호 하나: 같은 이름의 건물은 같은 번호
for b in B:
    NUMBER.setdefault(b["name"], len(NUMBER) + 1)


def over_ground(dr):
    for y in M["yards"]:
        x, t, w, h = y["area"]
        n = y["name"].split(" ") if w < 16 else [y["name"]]
        for k, s in enumerate(n):
            text(dr, (X(x + w / 2), Y(t + h / 2) + (k - (len(n) - 1) / 2) * 36), s, 30, "#444")
    text(dr, (X(56), Y(76)), "정원", 30, "#46603a", halo="#d9e6cb")
    for r, at in (("중앙로", (70, 118)), ("정문로", (140, 176)), ("외부 도로", (60, 203))):
        text(dr, (X(at[0]), Y(at[1])), r, 32, "#333", halo="#c4c4c4")
    for r, at in (("서로", (95, 76)), ("동로", (185, 68)), ("순환 도로", (56, 37)), ("순환 도로", (56, 189))):
        text(dr, (X(at[0]), Y(at[1])), r, 28, "#333", halo="#c4c4c4")
    for _, _, n, x, y in M["gates"]:
        text(dr, (X(x), Y(y)), n, 34, bold=2)
    for s, x, y in (("연료 탱크", 243.5, 24), ("굴뚝", 239, 75), ("승강장", 246, 130), ("철로", 257, 100), ("수로", 2, 60), ("숲", 160, 3), ("숲", 268, 100)):
        text(dr, (X(x), Y(y)), s, 26, "#444", halo="#ffffff" if s in ("철로", "승강장") else None)
    for a, b in (("구름다리", (124, 111.5)), ("구름다리", (184, 81.5))):
        text(dr, (X(b[0]), Y(b[1])), a, 26, halo="#f1f3ec")
    for b in B:
        x, y = spot(b)
        area = max(b["areas"], key=lambda a: a[2] * a[3])
        n = "%d" % NUMBER[b["name"]]
        if b["name"] == "위병소":
            text(dr, (X(x), Y(y)), n, 34, bold=2)
        elif b["name"] == "입원 병동":
            text(dr, (X(140), Y(94)), "%s. %s" % (n, b["name"]), 40, bold=2)
            for s, px, py in b["parts"]:
                text(dr, (X(px), Y(py)), s, 64, bold=3)
        elif area[2] < 14 and b["name"] != "예배당":  # 세로로 긴 건물은 줄을 나눈다
            words = b["name"].replace("병원 열차 역", "병원 열차역").replace("·", " ").split(" ")
            for k, s in enumerate([n + "."] + words):
                text(dr, (X(x), Y(y) + (k - len(words) / 2) * 46), s, 38, bold=2)
        elif b["name"] == "예배당":
            text(dr, (X(82), Y(134)), n, 38, bold=2)
            text(dr, (X(82), Y(151)), b["name"], 28, halo="#f1f3ec")
        elif area[2] < 24:
            words = [n + ". " + b["name"].split("·")[0]] + b["name"].split("·")[1:]
            for k, s in enumerate(words):
                text(dr, (X(x), Y(y) + (k - (len(words) - 1) / 2) * 46), s, 36, bold=2)
        else:
            text(dr, (X(x), Y(y)), "%s. %s" % (n, b["name"]), 42, bold=2)


def over_under(dr):
    red, blue = "#c0392b", "#1f5f99"
    x, y, w, h = M["bunker"]
    dr.rectangle((X(x), Y(y), X(x + w), Y(y + h)), fill="#d6e4f0", outline=blue, width=8)
    text(dr, (X(x + w / 2), Y(y + h / 2) - 24), "지하 대피 병원", 40, blue, bold=2)
    text(dr, (X(x + w / 2), Y(y + h / 2) + 26), "%d × %d m" % (w, h), 32, blue)
    for t in M["tunnels"]:
        dashed(dr, t, blue, 14, 2.2, 1.0)
    for x, y in M["stairs"]:
        dr.rectangle((X(x - 1.6), Y(y - 1.6), X(x + 1.6), Y(y + 1.6)), fill=blue, outline="#ffffff", width=3)
    for b in B:
        if b["name"] != "위병소":
            x, y = spot(b)
            text(dr, (X(x), Y(y) - 38), "%d" % NUMBER[b["name"]], 30, "#555", bold=1, halo="#f7f7f7")
    for x, y in M["starts"]:
        dr.polygon([(X(x), Y(y - 2.6)), (X(x + 2.4), Y(y + 1.8)), (X(x - 2.4), Y(y + 1.8))], fill=INK, outline="#ffffff")
    for i, (n, x, y) in enumerate(M["exits"], 1):
        disc(dr, x, y, 3, fill=red, outline="#ffffff", width=4)
        text(dr, (X(x), Y(y)), str(i), 44, "#fff", bold=2)
        right = x < W - 40
        text(dr, (X(x + (4 if right else -4)), Y(y)), n, 36, red, "lm" if right else "rm", 2, halo="#f1f3ec")


def foot(dr, under):  # 제목, 축척, 건물 표
    text(dr, (X(0), 56), "%s 도면 %s" % (M["name"], "— 지하와 출구 (제안)" if under else "— 건물과 도로"), 68, anchor="lm", bold=2)
    text(dr, (X(0), 126), "%d × %d m · 눈금 한 칸 = 10m · 위가 북쪽" % (W, H), 38, "#333", "lm")
    top = Y(H) + 80
    # 축척: 50m 자, 한 화면, 지금 맵
    for k in range(5):
        dr.rectangle((X(k * 10), top, X(k * 10 + 10), top + 18), fill=INK if k % 2 == 0 else "#ffffff", outline=INK, width=3)
    for k in (0, 10, 50):
        text(dr, (X(k), top + 46), "%d m" % k, 30, "#333")
    text(dr, (X(56), top + 8), "달리기 %.0f초, 걷기 %.0f초" % (50 / run, 50 / run / RULES["player"]["walk_mult"]), 32, "#333", "lm")
    if under:
        y = top + 110
        rows = [("출구", " · ".join("%d %s" % (i, e[0]) for i, e in enumerate(M["exits"], 1))),
                ("시작 구역", "검은 삼각형 %d곳. 출격할 때마다 그중 한 곳에서 시작하고 먼 쪽 출구가 열림" % len(M["starts"])),
                ("지하", "파란 점선 = 폭 4m 통로, 파란 네모 = 내려가는 계단 (%d곳)" % len(M["stairs"]))]
        for a, b in rows:
            text(dr, (X(0), y), a, 38, anchor="lm", bold=2)
            text(dr, (X(16), y), b, 36, "#333", "lm")
            y += 62
        return
    x0, y0 = X(W - OLD[0]), top + 60  # 같은 축척으로 겹쳐 비교
    for (w, h), n in ((OLD, "지금 맵 %d × %d m" % tuple(OLD)), ((34, 19), "한 화면 34 × 19 m")):
        dr.rectangle((x0, y0, x0 + w * C, y0 + h * C), outline=INK, width=5)
        text(dr, (x0 + 16, y0 + h * C - 30), n, 30, anchor="lm")
    text(dr, (x0, y0 - 28), "같은 축척으로 본 크기", 32, "#333", "lm")
    y, col = top + 110, 0
    for k, (f, n) in enumerate((("#ffffff", "1층"), ("#ece7dc", "2층"), ("#d9cfbb", "3층"))):
        dr.rectangle((X(k * 20), y, X(k * 20 + 5), y + 36), fill=f, outline=INK, width=4)
        text(dr, (X(k * 20 + 6.5), y + 18), n, 34, anchor="lm")
    y += 90
    rows = {}
    for b in B:
        rows.setdefault(b["name"], []).append(b)
    per = math.ceil(len(rows) / 2)
    for i, (n, group) in enumerate(rows.items()):
        px, py = X((i // per) * 92), y + (i % per) * 62
        x = [a[0] for b in group[:1] for a in b["areas"]] + [a[0] + a[2] for b in group[:1] for a in b["areas"]]
        t = [a[1] for b in group[:1] for a in b["areas"]] + [a[1] + a[3] for b in group[:1] for a in b["areas"]]
        text(dr, (px, py), "%d. %s" % (NUMBER[n], n), 38, anchor="lm", bold=1)
        text(dr, (px + 25 * C, py), "%d × %d m, %d층%s" % (max(x) - min(x), max(t) - min(t), group[0]["floors"], " × %d동" % len(group) if len(group) > 1 else ""), 34, "#444", "lm")


sheet(sys.argv[1], False)
sheet(sys.argv[2], True)
