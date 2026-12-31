"""군 병원 지구 도면: docs/hospital-map.json을 위에서 본 그림으로 그리고, 건물과 길 사이의 간격을 검사한다.
쓰는 법: python3 tools/site_plan.py docs/hospital-map.png  (Pillow 필요)
"""
import json, math, os, random, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
M = json.load(open(os.path.join(ROOT, "docs/hospital-map.json"), encoding="utf-8"))
ME = json.load(open(os.path.join(ROOT, "data/rules.json"), encoding="utf-8"))["player"]
OLD = json.load(open(os.path.join(ROOT, "data/maps.json"), encoding="utf-8"))[0]["size"]
W, H = M["size"]
B = M["buildings"]
C = 12  # 1m의 화소. 그린 뒤 반으로 줄인다
MX, MT = 80, 190
GAP, ROAD_GAP = 12.0, 2.0  # 건물 사이, 건물과 도로 사이의 최소 간격(m)
X, Y = (lambda x: MX + x * C), (lambda y: MT + y * C)
INK, GROUND, LAWN, ROAD, EDGE = "#111", "#f3f3ee", "#dbe7cf", "#c6c6c6", "#8c8c8c"
FLOOR = {1: "#ffffff", 2: "#ece5d6", 3: "#d8ccb4"}


# ---------- 모양 ----------
def corners(x, y, w, h):
    return [(x, y), (x + w, y), (x + w, y + h), (x, y + h)]


def smooth(line):  # 도로의 꺾인 곳을 둥글게
    for _ in range(3):
        line = [line[0]] + [[a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t] for a, b in zip(line, line[1:]) for t in (.25, .75)] + [line[-1]]
    return line


def off(p, a, b):  # 점에서 선분까지
    t = ((p[0] - a[0]) * (b[0] - a[0]) + (p[1] - a[1]) * (b[1] - a[1])) / (math.dist(a, b) ** 2)
    t = min(max(t, 0), 1)
    return math.dist(p, (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))


def crosses(a, b, c, d):
    s = lambda p, q, r: (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])
    return s(a, b, c) * s(a, b, d) < 0 and s(c, d, a) * s(c, d, b) < 0


def apart(one, two):  # 두 변 묶음의 간격. 겹치면 0
    return min(0 if crosses(*a, *b) else min(off(a[0], *b), off(a[1], *b), off(b[0], *a), off(b[1], *a)) for a in one for b in two)


SHAPE = [[corners(b["at"][0] + a[0], b["at"][1] + a[1], a[2], a[3]) for a in b["areas"]] for b in B]
SIDES = [[(q[i], q[(i + 1) % 4]) for q in s for i in range(4)] for s in SHAPE]
ROADS = [smooth(r["points"]) for r in M["roads"]]
RAILS = [smooth(r) for r in M["rails"]]
WAYS = [(r["name"], r["width"], l) for r, l in zip(M["roads"], ROADS)] + [("철길", 3, l) for l in RAILS]

# ---------- 배치 검사 ----------
gaps = sorted((apart(SIDES[i], SIDES[j]), B[i]["name"], B[j]["name"]) for i in range(len(B)) for j in range(i))
near = sorted((apart(SIDES[i], list(zip(l, l[1:]))) - w / 2, b["name"], n) for i, b in enumerate(B) for n, w, l in WAYS)
bad = ["%s ↔ %s %.1fm" % (a, b, d) for d, a, b in gaps if d < GAP] + ["%s ↔ 길 %s %.1fm" % (a, b, d) for d, a, b in near if d < ROAD_GAP]
bad += ["%s: 크기가 4의 배수가 아님" % b["name"] for b in B if any(v % 4 for a in b["areas"] for v in a[2:4])]
print("\n".join(bad) or "간격 통과: 건물 사이 최소 %.1fm (%s ↔ %s), 도로와 최소 %.1fm (%s)" % (*gaps[0], *near[0][:2]))


# ---------- 그리기 ----------
def pts(line):
    return [(X(x), Y(y)) for x, y in line]


def disc(dr, x, y, r, **how):
    dr.ellipse((X(x - r), Y(y - r), X(x + r), Y(y + r)), **how)


def strip(dr, line, width, fill):
    dr.line(pts(line), fill=fill, width=round(width * C), joint="curve")
    for x, y in (line[0], line[-1]):
        disc(dr, x, y, width / 2, fill=fill)


def dashed(dr, line, fill, width, on, gap):
    at, pen = 0.0, []
    for a, b in zip(line, line[1:]):
        for k in range(max(1, int(math.dist(a, b) * 4))):
            t = k / max(1, int(math.dist(a, b) * 4))
            p = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
            at = (at + .25) % (on + gap)
            if at < on:
                pen.append(p)
            elif pen:
                dr.line(pts(pen), fill=fill, width=width)
                pen = []


def text(dr, at, s, size, fill=INK, anchor="mm", bold=0, halo=None):
    font = ImageFont.truetype(os.path.join(ROOT, "fonts/NotoSansKR-Regular.ttf"), size)
    if halo:
        dr.text(at, s, font=font, fill=halo, anchor=anchor, stroke_width=8, stroke_fill=halo)
    dr.text(at, s, font=font, fill=fill, anchor=anchor, stroke_width=bold, stroke_fill=fill)


im = Image.new("RGB", (X(W) + MX, Y(H) + 1130), "#ffffff")
dr = ImageDraw.Draw(im)
dr.rectangle((X(0), Y(0), X(W), Y(H)), fill=GROUND)
for l in M["lawns"]:
    dr.polygon(pts(l), fill=LAWN)
for y in M["yards"]:
    dr.polygon(pts(y["area"]), fill=LAWN if "grass" in y else "#dcdcdc", outline="#b5b5b5", width=4)
for l in M["paths"]:
    strip(dr, l, 2, "#ffffff")
for r, l in zip(M["roads"], ROADS):
    strip(dr, l, r["width"] + .6, EDGE)
for r, l in zip(M["roads"], ROADS):
    strip(dr, l, r["width"], ROAD)
for r, l in zip(M["roads"], ROADS):
    if r["width"] >= 6:
        dashed(dr, l, "#ffffff", 4, 3.0, 3.0)
for l in RAILS:
    strip(dr, l, 2.8, "#e0dbcf")
    dashed(dr, l, "#8d8371", 26, .5, 1.0)
    for side in (-.7, .7):
        dr.line(pts([(a[0] - (b[1] - a[1]) / math.dist(a, b) * side, a[1] + (b[0] - a[0]) / math.dist(a, b) * side) for a, b in zip(l, l[1:])] + [(l[-1][0] - (l[-1][1] - l[-2][1]) / math.dist(l[-1], l[-2]) * side, l[-1][1] + (l[-1][0] - l[-2][0]) / math.dist(l[-1], l[-2]) * side)]), fill="#333", width=5)
busy = Image.new("L", im.size, 0)  # 나무가 설 수 없는 자리
bd = ImageDraw.Draw(busy)
for _, w, l in WAYS:
    strip(bd, l, w + 5, 255)
for l in M["paths"]:
    strip(bd, l, 5, 255)
for q in (q for s in SHAPE for q in s):
    bd.polygon(pts(q), fill=255)
    bd.line(pts(q + q[:1]), fill=255, width=6 * C)
for x, y, r in M["helipads"]:
    disc(bd, x, y, r + 3, fill=255)
rng, trees = random.Random(4), 0
for area in M["lawns"] + M["groves"]:
    x0, x1, y0, y1 = min(p[0] for p in area), max(p[0] for p in area), min(p[1] for p in area), max(p[1] for p in area)
    zone = Image.new("L", im.size, 0)
    ImageDraw.Draw(zone).polygon(pts(area), fill=255)
    for _ in range(int((x1 - x0) * (y1 - y0) / 60)):
        x, y, r = rng.uniform(x0, x1), rng.uniform(y0, y1), rng.uniform(1.3, 2.4)
        at = (int(X(x)), int(Y(y)))
        if zone.getpixel(at) and not busy.getpixel(at):
            disc(dr, x, y, r, fill="#b9cfa4", outline="#8fab78", width=3)
            disc(bd, x, y, r + 2.6, fill=255)
            trees += 1
for x, y, r in M["helipads"][:1]:
    disc(dr, x, y, r, fill="#dcdcdc", outline=INK, width=5)
for q in ((0, 0, X(W) + MX, Y(0)), (0, Y(H), X(W) + MX, im.height), (0, 0, X(0), im.height), (X(W), 0, X(W) + MX, im.height)):  # 종이 밖으로 나간 길
    dr.rectangle(q, fill="#ffffff")
for n in range(0, max(W, H) + 1, 10):  # 10m 눈금
    shade, wide = ("#aeb3a8", 2) if n % 50 == 0 else ("#dadcd3", 1)
    if n <= W:
        dr.line((X(n), Y(0), X(n), Y(H)), fill=shade, width=wide)
        for y in (Y(0) - 22, Y(H) + 22):
            text(dr, (X(n), y), str(n), 22, "#555")
    if n <= H:
        dr.line((X(0), Y(n), X(W), Y(n)), fill=shade, width=wide)
        text(dr, (X(0) - 12, Y(n)), str(n), 22, "#555", "rm")
        text(dr, (X(W) + 12, Y(n)), str(n), 22, "#555", "lm")
for b, s in zip(B, SHAPE):
    union = Image.new("L", im.size, 0)
    for q in s:
        ImageDraw.Draw(union).polygon(pts(q), fill=255)
    box = union.getbbox()
    box = (box[0] - 8, box[1] - 8, box[2] + 8, box[3] + 8)
    union = union.crop(box)
    im.paste(INK, box, union.filter(ImageFilter.MaxFilter(5)))
    fill = Image.new("RGB", im.size, FLOOR[b["floors"]])
    for q, a in zip(s, b["areas"]):  # 층수가 다른 부분
        ImageDraw.Draw(fill).polygon(pts(q), fill=FLOOR[(a + [b["floors"]])[4]], outline="#a89c84" if len(a) > 4 else None, width=3)
    im.paste(fill.crop(box), box, union.filter(ImageFilter.MinFilter(5)))
for x, y, w, h in M["passages"]:
    dr.rectangle((X(x), Y(y) - 4, X(x + w), Y(y + h) + 4), fill="#dcdcdc")
    for side in (x, x + w):
        dashed(dr, [(side, y), (side, y + h)], INK, 5, 1.5, 1.0)
for x, y in M["tanks"]:
    disc(dr, x, y, 4, fill="#ffffff", outline=INK, width=5)
disc(dr, *M["chimney"], 2.5, fill="#ffffff", outline=INK, width=5)
for x, y, r in M["helipads"]:
    disc(dr, x, y, r - .8, outline=INK, width=4)
    text(dr, (X(x), Y(y)), "H", int(r * 13), bold=2)

NUMBER = {}  # 이름마다 번호 하나
for b in B:
    NUMBER.setdefault(b["name"], len(NUMBER) + 1)
for y in M["yards"]:
    text(dr, (X(sum(p[0] for p in y["area"]) / len(y["area"])), Y(sum(p[1] for p in y["area"]) / len(y["area"]))), y["name"], 26, "#444", halo=LAWN if "grass" in y else "#dcdcdc")
for r in M["roads"]:
    if r["name"]:
        text(dr, (X(r["at"][0]), Y(r["at"][1])), r["name"], 28, "#333", halo=ROAD)
for n, x, y in (*(("관통로", x + w / 2, y + h / 2) for x, y, w, h in M["passages"]), ("굴뚝", M["chimney"][0], M["chimney"][1] + 6), ("연료 탱크", M["tanks"][1][0] + 4, M["tanks"][1][1] + 8)):
    text(dr, (X(x), Y(y)), n, 24, "#333", halo="#ffffff")
for b in B:
    a = max(b["areas"], key=lambda q: q[2] * q[3])
    x, y = b.get("label", (a[0] + a[2] / 2, a[1] + a[3] / 2))
    x, y = b["at"][0] + x, b["at"][1] + y
    for q in b["areas"]:
        if len(q) > 5:  # 큰 건물의 부분 이름
            text(dr, (X(b["at"][0] + q[0] + q[2] / 2), Y(b["at"][1] + q[1] + q[3] / 2)), q[5], 30, "#444")
    small = b["name"] in ("초소", "감시탑", "주유소")
    words = [str(NUMBER[b["name"]])] if small else ["%d. %s" % (NUMBER[b["name"]], b["name"])]
    if not small and a[2] <= 16 and "label" not in b:  # 좁은 건물은 두 줄로
        words = words[0].replace("·", "\n").replace(". ", ".\n" if a[2] <= 12 else ". ").split("\n")
    for k, w in enumerate(words):
        text(dr, (X(x), Y(y) + (k - (len(words) - 1) / 2) * 36), w, 28 if small or len(words) > 1 else 34, bold=1)
for r, line in zip(M["roads"], ROADS):  # 밖으로 이어지는 길의 화살표
    for ends in (line, line[::-1]):
        walk = [(a[0] + (b[0] - a[0]) * k / 200, a[1] + (b[1] - a[1]) * k / 200) for a, b in zip(ends, ends[1:]) for k in range(200)]
        k = next(i for i, p in enumerate(walk) if 1 < p[0] < W - 1 and 1 < p[1] < H - 1)
        if k:
            p, back = walk[k], walk[k + 20]
            u = ((p[0] - back[0]) / math.dist(p, back), (p[1] - back[1]) / math.dist(p, back))
            dr.polygon(pts([p, (p[0] - u[0] * 7 - u[1] * 4, p[1] - u[1] * 7 + u[0] * 4), (p[0] - u[0] * 7 + u[1] * 4, p[1] - u[1] * 7 - u[0] * 4)]), fill=INK)
for s, x, y in [("빈 땅 · 다음 구역 자리", x, y) for x, y in ((264, 28), (463, 252), (240, 311), (26, 270))]:
    text(dr, (X(x), Y(y)), s, 30, "#8a8a80")

text(dr, (X(0), 50), "%s 도면 4안" % M["name"], 64, anchor="lm", bold=2)
text(dr, (X(0), 116), "%d × %d m · 눈금 한 칸 = 10m · 위가 북쪽 · 둘레에 담이 없고 길은 밖으로 이어짐" % (W, H), 34, "#333", "lm")
top, run = Y(H) + 74, ME["move_speed"]
for k in range(5):
    dr.rectangle((X(k * 10), top, X(k * 10 + 10), top + 16), fill=INK if k % 2 == 0 else "#ffffff", outline=INK, width=3)
for k in (0, 10, 50):
    text(dr, (X(k), top + 40), "%d m" % k, 28, "#333")
text(dr, (X(57), top + 8), "달리기 %.0f초, 걷기 %.0f초" % (50 / run, 50 / run / ME["walk_mult"]), 30, "#333", "lm")
for k, f in enumerate(FLOOR):
    dr.rectangle((X(k * 20), top + 84, X(k * 20 + 6), top + 118), fill=FLOOR[f], outline=INK, width=4)
    text(dr, (X(k * 20 + 8), top + 101), "%d층" % f, 30, anchor="lm")
rows = {}
for b in B:
    rows.setdefault(b["name"], []).append(b)
per = math.ceil(len(rows) / 2)
for i, (n, group) in enumerate(rows.items()):
    px, py = X((i // per) * 135), top + 170 + (i % per) * 60
    text(dr, (px, py), "%d. %s" % (NUMBER[n], n), 34, anchor="lm", bold=1)
    size = ["%d × %d" % (max(a[0] + a[2] for a in b["areas"]) - min(a[0] for a in b["areas"]), max(a[1] + a[3] for a in b["areas"]) - min(a[1] for a in b["areas"])) for b in group]
    text(dr, (px + 42 * C, py), "%s m, %s층%s" % (size[0], "%d~%d" % (min(a[4] for a in group[0]["areas"]), max(a[4] for a in group[0]["areas"])) if len(group[0]["areas"][0]) > 4 else group[0]["floors"], " × %d동" % len(group) if len(group) > 1 else ""), 30, "#444", "lm")
x0, y0 = X(W - OLD[0]), top + 50  # 같은 축척으로 겹쳐 비교
for (w, h), n in ((OLD, "지금 맵 %d × %d m" % tuple(OLD)), ((34, 19), "한 화면 34 × 19 m")):
    dr.rectangle((x0, y0, x0 + w * C, y0 + h * C), outline=INK, width=4)
    text(dr, (x0 + 14, y0 + h * C - 26), n, 28, anchor="lm")
text(dr, (x0, y0 - 26), "같은 축척으로 본 크기", 30, "#333", "lm")
im.resize((im.width // 2, im.height // 2), Image.LANCZOS).save(sys.argv[1])

land = sum(a[2] * a[3] for b in B for a in b["areas"])
print("%d × %d m = 지금 맵의 %.1f배, 건물 %d동 %d㎡ (%.0f%%), 나무 %d그루" % (W, H, W * H / (OLD[0] * OLD[1]), len(B), land, 100 * land / (W * H), trees))
sys.exit(bool(bad))
