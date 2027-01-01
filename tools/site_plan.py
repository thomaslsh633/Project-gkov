"""군 보급 기지 도면: data/sites.json을 위에서 본 배치도(depot-map.png)와 층마다의 방 도면(depot-rooms-1~4.png)으로 그리고,
건물과 길 사이의 간격을 검사한다. 게임도 같은 파일로 맵을 세운다.
쓰는 법: python3 tools/site_plan.py docs  (Pillow 필요)
"""
import json, math, os, random, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
M = json.load(open(os.path.join(ROOT, "data/sites.json"), encoding="utf-8"))[0]
ME = json.load(open(os.path.join(ROOT, "data/rules.json"), encoding="utf-8"))["player"]
MAPS = json.load(open(os.path.join(ROOT, "data/maps.json"), encoding="utf-8"))
OLD, NAME = MAPS[0]["size"], next(m["name"] for m in MAPS if m.get("site") == M["id"])
W, H = M["size"]
B = M["buildings"]
for b in B:
    b["areas"], b["floors"] = [p["area"] for p in b["parts"]], [p["floors"] for p in b["parts"]]
PLACE = lambda at, a: (at[0] + a[0], at[1] + a[1], a[2], a[3])
C = 24  # 1m의 화소. 그린 뒤 반으로 줄인다
MX, MT = 80, 190
GAP, ROAD_GAP = 6.0, 1.0  # 건물 사이, 건물과 도로 사이의 최소 간격(m)
X, Y, Q = (lambda x: MX + x * C), (lambda y: MT + y * C), (lambda k: MX + k * 12)  # Q: 그림 아래 설명글의 가로 자리
INK, GROUND, LAWN, ROAD, EDGE = "#111", "#f3f3ee", "#dbe7cf", "#c6c6c6", "#8c8c8c"
FLOOR = {1: "#ffffff", 2: "#ece5d6", 3: "#dfd2b8", 5: "#cdb98f", 6: "#b89d6a"}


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


SHAPE = [[corners(*PLACE(b["at"], a)) for a in b["areas"]] for b in B]
SIDES = [[(q[i], q[(i + 1) % 4]) for q in s for i in range(4)] for s in SHAPE]
ROADS = [smooth(r["points"]) for r in M["roads"]]
RAILS = [smooth(r) for r in M["rails"]]
WAYS = [(r["name"], r["width"], l) for r, l in zip(M["roads"], ROADS)] + [("철길", 3, l) for l in RAILS]

# ---------- 배치 검사 ----------
gaps = sorted((apart(SIDES[i], SIDES[j]), B[i]["name"], B[j]["name"]) for i in range(len(B)) for j in range(i))
near = sorted((apart(SIDES[i], list(zip(l, l[1:]))) - w / 2, b["name"], n) for i, b in enumerate(B) for n, w, l in WAYS)
bad = ["%s ↔ %s %.1fm" % (a, b, d) for d, a, b in gaps if d < GAP] + ["%s ↔ 길 %s %.1fm" % (a, b, d) for d, a, b in near if d < ROAD_GAP]
bad += ["%s: 크기는 4의 배수, 12m(3×3칸) 이상, 초소는 8m" % b["name"] for b in B if any(v % 4 or v < (8 if b["name"] == "관문 초소" else 12) for a in b["areas"] for v in a[2:4])]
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
for n in range(0, max(W, H) + 1, 5):  # 5m 눈금
    shade, wide = ("#b4b9ae", 2) if n % 10 == 0 else ("#dfe1d8", 1)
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
    fill = Image.new("RGB", im.size)
    for q, f in zip(s, b["floors"]):  # 부분마다 층수가 다르다
        ImageDraw.Draw(fill).polygon(pts(q), fill=FLOOR[f], outline="#a89c84" if len(s) > 1 else None, width=3)
    im.paste(fill.crop(box), box, union.filter(ImageFilter.MinFilter(5)))
def holes(area, doors, floor=1):  # 벽에 난 구멍들 (처음, 끝, 폭). core/site_map.gd의 _gaps와 같은 자리
    x, y, w, h = area
    for d in doors:
        for i in range(d["count"]) if floor in d.get("floors", [1]) else ():
            k = d["at"] if "at" in d else math.floor((w if d["side"] in "NS" else h) * (2 * i + 1) / (2 * d["count"]) - d["width"] / 2 + .5)
            a, c = {"N": ((x + k, y), (1, 0)), "S": ((x + k, y + h), (1, 0)), "W": ((x, y + k), (0, 1)), "E": ((x + w, y + k), (0, 1))}[d["side"]]
            yield a, (a[0] + c[0] * d["width"], a[1] + c[1] * d["width"]), d["width"]


for b in B:
    for p in b["parts"]:
        area = PLACE(b["at"], p["area"])
        for r in next(f for f in p["plan"] if 1 in f["floors"]).get("rooms", []):  # 1층의 방
            q = corners(*PLACE(area, r["area"]))
            dr.line(pts(q + q[:1]), fill="#b9b09c", width=3)
        for one, two, _ in holes(area, p["doors"]):  # 출입구
            dr.line(pts([one, two]), fill="#c8641e", width=9)
for l in M["fences"]:  # 콘크리트 담: 판마다 기둥
    dr.line(pts(l), fill=INK, width=9, joint="curve")
    for a, b in zip(l, l[1:]):
        for k in range(round(math.dist(a, b) / 4) + 1):
            x, y = (a[i] + (b[i] - a[i]) * k / max(1, round(math.dist(a, b) / 4)) for i in (0, 1))
            dr.rectangle((X(x) - 9, Y(y) - 9, X(x) + 9, Y(y) + 9), fill=INK)
U = M["under"]
WELLS = [tuple(s["at"]) for s in U["stairs"] if s["top"] == 0]  # 건물 1층에서 지하로 내려가는 계단
DUG = [l["halls"] + [r["area"] for r in l["rooms"] + l["bunkers"]] for l in U["levels"]]  # 지하층마다 판 자리
for x, y, w, h in DUG[0]:
    q = corners(x, y, w, h)
    dashed(dr, q + q[:1], "#3a6ea5", 5, 1.2, .8)
for x, y in U["hatches"]:
    dr.rectangle((X(x), Y(y), X(x + 4), Y(y + 8)), fill="#3a6ea5", outline=INK, width=4)
for x, y in WELLS:
    dr.rectangle((X(x), Y(y), X(x + 4), Y(y + 5)), fill="#7fa8d1", outline="#3a6ea5", width=4)
for x, y, w, h in M["stands"]:
    dr.rectangle((X(x), Y(y), X(x + w), Y(y + h)), fill="#ffffff", outline=INK, width=4)
for p in M.get("props", []):  # 나무 상자는 X, 모래주머니는 검은 칸
    x, y, w, h = p["area"]
    dr.rectangle((X(x), Y(y), X(x + w), Y(y + h)), fill=INK if p["kind"] == "sandbag" else "#ffffff", outline=INK, width=3)
    if p["kind"] == "wood":
        dr.line((X(x), Y(y), X(x + w), Y(y + h)), fill=INK, width=3)
        dr.line((X(x), Y(y + h), X(x + w), Y(y)), fill=INK, width=3)
for x, y in M["towers"]:
    disc(dr, x, y, 1.5, fill="#ffffff", outline=INK, width=5)
    disc(dr, x, y, .7, fill=INK)
for x, y in M["tanks"]:
    disc(dr, x, y, 3, fill="#ffffff", outline=INK, width=5)
for x, y in M["chimneys"]:
    disc(dr, x, y, 1.5, fill="#ffffff", outline=INK, width=5)
for x, y, r in M["helipads"]:
    disc(dr, x, y, r - .8, outline=INK, width=4)
    text(dr, (X(x), Y(y)), "H", int(r * 26), bold=2)

NUMBER = {}  # 이름마다 번호 하나
for b in B:
    NUMBER.setdefault(b["name"], len(NUMBER) + 1)
for y in M["yards"]:
    text(dr, (X(sum(p[0] for p in y["area"]) / len(y["area"])), Y(sum(p[1] for p in y["area"]) / len(y["area"]))), y["name"], 26, "#444", halo=LAWN if "grass" in y else "#dcdcdc")
for r in M["roads"]:
    if r["name"]:
        text(dr, (X(r["at"][0]), Y(r["at"][1])), r["name"], 28, "#333", halo=ROAD)
for n, x, y in (("급수탑", M["towers"][0][0], M["towers"][0][1] - 2.4), ("굴뚝", M["chimneys"][0][0] + 3.6, M["chimneys"][0][1]), ("연료 탱크", M["tanks"][1][0], M["tanks"][1][1] + 4)):
    text(dr, (X(x), Y(y)), n, 24, "#333", halo="#ffffff")
for b in B:
    a = max(b["areas"], key=lambda q: q[2] * q[3])
    x, y = b.get("label", (a[0] + a[2] / 2, a[1] + a[3] / 2))
    x, y = b["at"][0] + x, b["at"][1] + y
    for p, q in zip(b["parts"], b["areas"]):
        if "name" in p:  # 큰 건물의 부분 이름
            text(dr, (X(b["at"][0] + q[0] + q[2] / 2), Y(b["at"][1] + q[1] + q[3] / 2)), p["name"], 30, "#444")
    words = ["%d. %s" % (NUMBER[b["name"]], b["name"])]
    if a[2] <= 16 and "label" not in b:  # 좁은 건물은 두 줄로
        words = words[0].replace("·", "\n").replace(". ", ".\n" if a[2] <= 12 else ". ").split("\n")
    for k, w in enumerate(words):
        text(dr, (X(x), Y(y) + (k - (len(words) - 1) / 2) * 36), w, 21 if a[2] < 12 else 28 if len(words) > 1 else 34, bold=1)
for r, line in zip(M["roads"], ROADS):  # 밖으로 이어지는 길의 화살표
    for ends in (line, line[::-1]):
        walk = [(a[0] + (b[0] - a[0]) * k / 200, a[1] + (b[1] - a[1]) * k / 200) for a, b in zip(ends, ends[1:]) for k in range(200)]
        k = next(i for i, p in enumerate(walk) if 1 < p[0] < W - 1 and 1 < p[1] < H - 1)
        if k:
            p, back = walk[k], walk[k + 20]
            u = ((p[0] - back[0]) / math.dist(p, back), (p[1] - back[1]) / math.dist(p, back))
            dr.polygon(pts([p, (p[0] - u[0] * 4 - u[1] * 2.2, p[1] - u[1] * 4 + u[0] * 2.2), (p[0] - u[0] * 4 + u[1] * 2.2, p[1] - u[1] * 4 - u[0] * 2.2)]), fill=INK)
for s, x, y in [("빈 땅 · 다음 구역 자리", x, y) for x, y in ((152, 14), (152, 173.5))]:
    text(dr, (X(x), Y(y)), s, 30, "#8a8a80")

text(dr, (X(0), 50), "%s 도면" % NAME, 64, anchor="lm", bold=2)
text(dr, (X(0), 116), "%d × %d m · 눈금 한 칸 = 5m · 위가 북쪽 · 담 밖으로도 길과 철길이 이어짐" % (W, H), 34, "#333", "lm")
top, run = Y(H) + 74, ME["move_speed"]
for k in range(5):
    dr.rectangle((X(k * 10), top, X(k * 10 + 10), top + 16), fill=INK if k % 2 == 0 else "#ffffff", outline=INK, width=3)
for k in (0, 10, 20, 50):
    text(dr, (X(k), top + 40), "%d m" % k, 28, "#333")
text(dr, (X(52), top + 8), "달리기 %.0f초, 걷기 %.0f초" % (50 / run, 50 / run / ME["walk_mult"]), 30, "#333", "lm")
dr.line((Q(62), top + 101, Q(66), top + 101), fill="#c8641e", width=9)
text(dr, (Q(68), top + 101), "1층 출입구", 30, anchor="lm")
dr.rectangle((Q(90), top + 84, Q(94), top + 118), fill="#3a6ea5", outline=INK, width=4)
dashed(dr, [(47.5, (top + 101 - MT) / C), (53.5, (top + 101 - MT) / C)], "#3a6ea5", 5, 1.2, .8)
text(dr, (Q(109), top + 101), "지하도 입구와 지하 1층", 30, anchor="lm")
dr.rectangle((Q(150), top + 84, Q(154), top + 118), fill="#7fa8d1", outline="#3a6ea5", width=4)
text(dr, (Q(156), top + 101), "건물 안에서 지하로 내려가는 계단", 30, anchor="lm")
dr.line((Q(214), top + 101, Q(222), top + 101), fill=INK, width=9)
text(dr, (Q(224), top + 101), "콘크리트 담", 30, anchor="lm")
for k, f in enumerate(FLOOR):
    dr.rectangle((Q(k * 12), top + 84, Q(k * 12 + 5), top + 118), fill=FLOOR[f], outline=INK, width=4)
    text(dr, (Q(k * 12 + 6), top + 101), "%d층" % f, 30, anchor="lm")
rows = {}
for b in B:
    rows.setdefault(b["name"], []).append(b)
per = math.ceil(len(rows) / 2)
for i, (n, group) in enumerate(rows.items()):
    px, py = Q((i // per) * 175), top + 170 + (i % per) * 60
    text(dr, (px, py), "%d. %s" % (NUMBER[n], n), 34, anchor="lm", bold=1)
    size = ["%d × %d" % (max(a[0] + a[2] for a in b["areas"]) - min(a[0] for a in b["areas"]), max(a[1] + a[3] for a in b["areas"]) - min(a[1] for a in b["areas"])) for b in group]
    roof = {"deck": ", 옥상", "gable": ", ∧자 지붕", "pyramid": ", 피라미드 지붕"}.get(max((p.get("roof", "") for p in group[0]["parts"]), key=len), "") + (", 벽은 %d층 높이" % group[0]["parts"][0]["high"] if "high" in group[0]["parts"][0] else "")
    text(dr, (px + 42 * 12, py), "%s m, %s층%s%s" % (size[0], "%d~%d" % (min(group[0]["floors"]), max(group[0]["floors"])) if len(set(group[0]["floors"])) > 1 else group[0]["floors"][0], roof, " × %d동" % len(group) if len(group) > 1 else ""), 30, "#444", "lm")
x0, y0 = X(W - 34), top + 50  # 같은 축척의 게임 화면
dr.rectangle((x0, y0, x0 + 34 * C, y0 + 19 * C), outline=INK, width=4)
text(dr, (x0 + 17 * C, y0 + 9.5 * C), "게임 화면 하나 34 × 19 m", 32)
save = lambda i, name: i.resize((i.width // 2, i.height // 2), Image.LANCZOS).save(os.path.join(sys.argv[1], name))
save(im, "depot-map.png")

# ---------- 방 도면: 층마다 하나씩. 색은 그 방의 상자 종류 ----------
K = 28  # 1m의 화소
KIND = {None: ("#ffffff", "상자 없음"), "crate_common": ("#efece2", "일반 상자"), "crate_med": ("#d3ead6", "의료 상자"), "crate_tool": ("#f6e3bd", "공구 상자"),
        "crate_gear": ("#d5e1f4", "장비 상자"), "crate_tech": ("#e4d6f1", "전자 상자"), "crate_arms": ("#f5cfca", "무기 상자")}


def label(dr, x, y, w, h, s, bold=0):  # 방 안에 들어가는 가장 큰 글자로. 길면 두 줄
    if min(34, int((w * K - 16) / len(s))) >= 24:  # 한 줄로 넉넉하면 나누지 않는다
        return text(dr, ((x + w / 2) * K, (y + h / 2) * K), s, min(34, int((w * K - 16) / len(s))), bold=bold, halo="#ffffff")
    ways = [[s]] + [[s[:k].strip(), s[k:].strip()] for k in ([i for i, c in enumerate(s) if c == " "] or [len(s) // 2])]
    size, lines = max(((min(34, int((w * K - 16) / max(len(l) for l in way)), int((h * K - 12) / len(way) / 1.25)), way) for way in ways), key=lambda t: (t[0], -len(t[1])))
    for k, l in enumerate(lines):
        text(dr, ((x + w / 2) * K, (y + h / 2) * K + (k - (len(lines) - 1) / 2) * size * 1.2), l, size, bold=bold, halo="#ffffff")


def story(p, f, title):  # 부분 p의 f층 그림과 이름
    pic = paint(p, f)
    long = ImageFont.truetype(os.path.join(ROOT, "fonts/NotoSansKR-Regular.ttf"), 34).getlength(title)
    out = Image.new("RGB", (max(pic.width + 59, int(long) + 50), pic.height + 99), "#ffffff")
    text(ImageDraw.Draw(out), (20, 34), title, 34, anchor="lm", bold=1)
    out.paste(pic, (20, 70))
    return out


def paint(p, f):
    _, _, w, h = p["area"]
    pic = Image.new("RGB", (w * K + 1, h * K + 1), "#ffffff")
    d = ImageDraw.Draw(pic)
    box = lambda a, **how: d.rectangle((a[0] * K, a[1] * K, (a[0] + a[2]) * K, (a[1] + a[3]) * K), **how)
    plan = next((q for q in p["plan"] if f in q["floors"]), {})
    box((0, 0, w, h), fill=KIND[plan.get("loot")][0])
    for r in plan.get("rooms", []):
        box(r["area"], fill=KIND[r.get("loot")][0])
    for a in plan.get("tables", []):
        box(a, fill="#cfcfcf", outline="#999", width=2)
    for a in plan.get("racks", []):
        box(a, fill="#8f8f8f", outline="#666", width=2)
    down = [(x - p["at"][0], y - p["at"][1]) for x, y in WELLS] if f == 1 else []  # 1층에서 지하로
    for x, y in p.get("stairs", []) + [s for s in down if 0 <= s[0] < w and 0 <= s[1] < h]:
        box((x, y, 4, 5), fill="#7fa8d1" if (x, y) in down else "#ffffff", outline=INK, width=8)
        d.line(((x + 2) * K, y * K, (x + 2) * K, (y + 5) * K), fill=INK, width=4)
        for k in range(1, 9):
            d.line((x * K, (y + 1 + k / 2.2) * K, (x + 4) * K, (y + 1 + k / 2.2) * K), fill="#999", width=2)
        d.line((x * K, (y + 5) * K, (x + 4) * K, (y + 5) * K), fill="#ffffff", width=9)
    box((0, 0, w, h), outline=INK if f <= p["floors"] else "#8c8c8c", width=12 if f <= p["floors"] else 6)
    for r in plan.get("rooms", []):
        box(r["area"], outline=INK, width=6)
    for area, doors, n in [((0, 0, w, h), p["doors"], f)] + [(r["area"], r["doors"], 1) for r in plan.get("rooms", [])]:
        for a, b, wide in holes(area, doors, n):
            d.line((a[0] * K, a[1] * K, b[0] * K, b[1] * K), fill="#c8641e" if wide == 1 else "#ffd9a8", width=12)
    for r in plan.get("rooms", []):
        label(d, *r["area"], r["name"])
    if "name" in plan:  # 방으로 나누지 않은 자리의 이름: 방, 계단, 선반을 피해 가장 넓은 자리에
        full = [r["area"] for r in plan.get("rooms", [])] + [(*s, 4, 5) for s in p.get("stairs", []) + down] + plan.get("racks", []) + plan.get("tables", [])
        free = lambda q: not any(q[0] < a[0] + a[2] and a[0] < q[0] + q[2] and q[1] < a[1] + a[3] and a[1] < q[1] + q[3] for a in full)
        spots = [(x, y, a, b) for a, b in ((12, 3), (10, 2), (8, 2), (6, 2), (4, 3), (4, 2), (3, 2)) for x in range(w - a + 1) for y in range(h - b + 1) if free((x, y, a, b))]
        if spots:
            label(d, *min(spots, key=lambda q: (-q[2] * q[3], abs(q[0] + q[2] / 2 - w / 2) + abs(q[1] + q[3] / 2 - h / 2))), plan["name"], 1)
    return pic


def sheet(blocks, wide, name, title):  # 그림들을 왼쪽부터 줄지어 놓는다
    at, x, y, tall = [], 20, 190, 0
    for q in blocks:
        if x + q.width > wide:
            x, y, tall = 20, y + tall, 0
        at.append((x, y))
        x, tall = x + q.width, max(tall, q.height)
    out = Image.new("RGB", (wide, y + tall + 10), "#ffffff")
    d = ImageDraw.Draw(out)
    text(d, (40, 56), title, 56, anchor="lm", bold=2)
    x = 40
    for color, n in list(KIND.values()) + [("#8f8f8f", "키 큰 선반·기계 (시야 막음)"), ("#cfcfcf", "낮은 책상·적재물"), ("#c8641e", "여닫는 문"), ("#ffd9a8", "트인 자리"), ("#7fa8d1", "지하로 내려가는 계단")]:
        d.rectangle((x, 116, x + 40, 150), fill=color, outline=INK, width=3)
        text(d, (x + 52, 133), n, 30, anchor="lm")
        x += 90 + int(d.textlength(n, font=ImageFont.truetype(os.path.join(ROOT, "fonts/NotoSansKR-Regular.ttf"), 30)))
    for q, p in zip(blocks, at):
        out.paste(q, p)
    save(out, name)


def stories(b, p):
    title = "%d. %s" % (NUMBER[b["name"]], b["name"] if len(b["parts"]) == 1 else p["name"])
    floors = sorted((q["floors"] for q in p["plan"] if min(q["floors"]) <= p["floors"]), key=min)
    p["at"] = PLACE(b["at"], p["area"])
    return [story(p, f[0], "%s %s" % (title, "옥상" if f[0] > p["floors"] else "·".join(map(str, f)) + "층")) for f in floors]


once = {b["name"]: b for b in B}
high = [b for b in once.values() if max(b["floors"]) >= 3]  # 높은 건물은 따로 한 장에, 옥상은 비어 있어 뺀다
sheet([q for g in sorted((stories(b, p) for b in once.values() if b not in high for p in b["parts"]), key=lambda g: -g[0].height) for q in g], 3700, "depot-rooms-1.png", "%s 방 도면 ① 창고와 낮은 건물" % NAME)
sheet([q for g in sorted((stories(b, p) for b in high for p in b["parts"]), key=lambda g: -g[0].height) for q in g], 4400, "depot-rooms-2.png", "%s 방 도면 ② 3~6층 건물" % NAME)


def cellar(n):  # 지하 n층을 놓인 자리 그대로. 회색은 바로 위층
    level, dug = U["levels"][n - 1], DUG[n - 1]
    x0, y0 = min(h[0] for h in dug) - 3, min(h[1] for h in dug) - 3
    x1, y1 = max(h[0] + h[2] for h in dug) + 3, max(h[1] + h[3] for h in dug) + 3
    out = Image.new("RGB", ((x1 - x0) * K + 40, (y1 - y0) * K + 100), "#ffffff")
    text(ImageDraw.Draw(out), (20, 34), "지하 %d층 (회색은 %s)" % (n, "땅 위의 건물" if n == 1 else "바로 위 지하 %d층" % (n - 1)), 40, anchor="lm", bold=1)
    pic = Image.new("RGB", ((x1 - x0) * K, (y1 - y0) * K), "#ececec")
    d = ImageDraw.Draw(pic)
    spot = lambda x, y: ((x - x0) * K, (y - y0) * K)
    box = lambda a, **how: d.rectangle((*spot(a[0], a[1]), *spot(a[0] + a[2], a[1] + a[3])), **how)
    for a in DUG[n - 2] if n > 1 else [PLACE(b["at"], q) for b in B for q in b["areas"]]:
        box(a, fill="#d9d9d9")
    for a in level["halls"]:
        box((a[0] - .15, a[1] - .15, a[2] + .3, a[3] + .3), fill=INK)
    for a in level["halls"]:
        box(a, fill="#ffffff")
    for r in level["rooms"]:
        box(r["area"], fill=KIND[r["loot"]][0], outline=INK, width=6)
    for a in level["tables"]:
        box(a, fill="#cfcfcf", outline="#999", width=2)
    for r in level["bunkers"]:
        pic.paste(paint({"at": r["area"], "area": r["area"], "floors": 0, "doors": [{**q, "floors": [-n]} for q in r["doors"]], "plan": [{**r["plan"], "floors": [-n]}]}, -n), spot(*r["area"][:2]))
    for r in level["rooms"]:
        for a, b, wide in holes(r["area"], r["doors"]):
            d.line((*spot(*a), *spot(*b)), fill="#c8641e" if wide == 1 else "#ffd9a8", width=12)
        label(d, r["area"][0] - x0, r["area"][1] - y0, *r["area"][2:], r["name"])
    for s in U["stairs"] + [{"at": h, "top": 0, "deep": 1} for h in U["hatches"]]:
        if s["top"] <= n <= s["deep"]:
            (x, y), down = s["at"], s["deep"] > n
            box((x, y, 4, 5), fill="#7fa8d1" if down else "#ffffff", outline=INK, width=8)
            for k, l in enumerate(["▼" if down else "▲", "지하 %d층" % (n + 1) if down else "지하 %d층" % (n - 1) if n > 1 else "땅 위"]):
                text(d, spot(x + 2, y + 1.7 + 1.5 * k), l, 25, bold=1)
            d.line((*spot(x, y + 5), *spot(x + 4, y + 5)), fill="#ffffff", width=9)
    (x, y) = level["breaker"]
    box((x + .1, y, .8, .8), fill="#ffd23f", outline=INK, width=5)
    text(d, spot(x + .5, y + 1.4), "차단기", 25, bold=1, halo="#ffffff")
    for r in level["bunkers"]:  # 시설의 이름표는 위쪽 벽에
        text(d, spot(r["area"][0] + r["area"][2] / 2, r["area"][1] - .9), r["name"], 36, bold=2, halo="#ececec")
    out.paste(pic, (20, 80))
    return out


sheet([cellar(1)], 4700, "depot-rooms-3.png", "%s 방 도면 ③ 지하 1층" % NAME)
sheet([cellar(2), cellar(3)], 5400, "depot-rooms-4.png", "%s 방 도면 ④ 지하 2층과 3층: 층마다 다른 자리, 다른 길" % NAME)

land = sum(a[2] * a[3] for b in B for a in b["areas"])
print("%d × %d m = 지금 맵의 %.1f배, 건물 %d동 %d㎡ (%.0f%%), 나무 %d그루" % (W, H, W * H / (OLD[0] * OLD[1]), len(B), land, 100 * land / (W * H), trees))
sys.exit(bool(bad))
