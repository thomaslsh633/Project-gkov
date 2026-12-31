"""거점 평면도: data/base.json을 위에서 본 그림으로 그리고, 시작 위치에서 시설까지의 걷는 거리를 출력한다.
쓰는 법: python3 tools/base_plan.py docs/base-plan.png  (Pillow 필요). 배치가 맞는지는 게임이 시작할 때 검사한다 (core/data_validator.gd)
"""
import json, os, sys
from collections import deque
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
BASE = json.load(open(os.path.join(ROOT, "data/base.json"), encoding="utf-8"))
MARK = {"quests": "Q", "trader": "T", "facilities": "S", "gear": "G", "skills": "K", "ally": "A", "mod": "M", "workbench": "W"}
C, K = 36, 2  # 한 칸의 화소, 크게 그려 줄이는 배율
STEPS = ((1, 0), (-1, 0), (0, 1), (0, -1))

owner = {(x + i, y + j): n for n, r in enumerate(BASE["rooms"], 1) for x, y, w, h in r["areas"] for i in range(w) for j in range(h)}
W, H = max(c[0] for c in owner) + 1, max(c[1] for c in owner) + 1


def edge(a, v):  # 칸 a의 v 쪽 경계 [x0, y0, x1, y1]
    x, y = a[0] + max(v[0], 0), a[1] + max(v[1], 0)
    return [x, y, x, y + 1] if v[0] else [x, y, x + 1, y]


def on(lines, e):
    return any(s[0] <= e[0] and s[1] <= e[1] and s[2] >= e[2] and s[3] >= e[3] for s in lines)


def passes(a, v):
    b, e = (a[0] + v[0], a[1] + v[1]), edge(a, v)
    return b in owner and not on(BASE["partitions"], e) and (owner[a] == owner[b] or on(BASE["openings"], e))


def walk(start):
    seen, queue, solid = {start: 0}, deque([start]), {tuple(s["cell"]) for s in BASE["stations"]}
    while queue:
        a = queue.popleft()
        for v in STEPS:
            b = (a[0] + v[0], a[1] + v[1])
            if b not in seen and passes(a, v):
                seen[b] = seen[a] + 1
                if b not in solid:
                    queue.append(b)
    return seen


spawn = tuple(BASE["spawn"])
far = walk(spawn)
for s in BASE["stations"] + BASE["stairs"]:
    cells = [tuple(s["cell"])] if "cell" in s else [(s["area"][0], s["area"][1] + j) for j in range(s["area"][3])]
    d = min(far[c] for c in cells)
    print("%s: 시작에서 %dm, 달리기 %.1f초" % (s["name"], d, d / 4))

MX, MT = 64 * K, 110 * K
im = Image.new("RGB", (W * C * K + 2 * MX, H * C * K + MT + 90 * K), "#ffffff")
dr = ImageDraw.Draw(im)
X, Y = (lambda x: MX + x * C * K), (lambda y: MT + y * C * K)


def text(at, s, size, fill="#111", anchor="mm", bold=0.0, bg=None):
    font = ImageFont.truetype(os.path.join(ROOT, "fonts/NotoSansKR-Regular.ttf"), size * K)
    if bg:
        b = dr.textbbox(at, s, font=font, anchor=anchor)
        dr.rectangle((b[0] - 6 * K, b[1] - 3 * K, b[2] + 6 * K, b[3] + 3 * K), fill=bg)
    dr.text(at, s, font=font, fill=fill, anchor=anchor, stroke_width=int(bold * K), stroke_fill=fill)


for x, y in owner:
    dr.rectangle((X(x), Y(y), X(x + 1), Y(y + 1)), fill="#eeeeee")
for n in range(W + 1):
    dr.line((X(n), Y(0), X(n), Y(H)), fill="#b9b9b9" if n % 5 == 0 else "#dedede", width=(2 if n % 5 == 0 else 1) * K)
for n in range(H + 1):
    dr.line((X(0), Y(n), X(W), Y(n)), fill="#b9b9b9" if n % 5 == 0 else "#dedede", width=(2 if n % 5 == 0 else 1) * K)
for n in range(W):
    for y in (Y(0) - 14 * K, Y(H) + 14 * K):
        text((X(n + .5), y), str(n), 15, "#555")
for n in range(H):
    for x in (X(0) - 18 * K, X(W) + 18 * K):
        text((x, Y(n + .5)), str(n), 15, "#555")

for s in BASE["stairs"]:
    x, y, w, h = s["area"]
    down = s["dir"][1] > 0
    for k in range(h * 2):
        dark = 0xe6 - (k if down else h * 2 - 1 - k) * 0x0b
        dr.rectangle((X(x), Y(y + k / 2), X(x + w), Y(y + (k + 1) / 2)), fill=(dark,) * 3, outline="#777", width=K)
    a, b, t = (Y(y + .6), Y(y + h - .6), 1) if down else (Y(y + h - .6), Y(y + .6), -1)
    mid = X(x + w / 2)
    dr.line((mid, a, mid, b), fill="#111", width=4 * K)
    dr.polygon([(mid - 11 * K, b - 16 * K * t), (mid + 11 * K, b - 16 * K * t), (mid, b + 4 * K * t)], fill="#111")
    text((X(x + w) + 14 * K, Y(y + h / 2) - 15 * K), s["name"], 26, anchor="lm", bold=.5)
    text((X(x + w) + 14 * K, Y(y + h / 2) + 17 * K), "올라가는 계단" if s["rise"] > 0 else "내려가는 계단", 19, "#444", "lm")

for a in owner:
    for v in STEPS:
        if not passes(a, v):
            x0, y0, x1, y1 = edge(a, v)
            dr.line((X(x0), Y(y0), X(x1), Y(y1)), fill="#111", width=8 * K)
for x0, y0, x1, y1 in BASE["openings"]:
    n = max(x1 - x0, y1 - y0) * 3
    at = lambda q: (X(x0 + (x1 - x0) * q), Y(y0 + (y1 - y0) * q))
    for k in range(n):
        dr.line((*at((k + .2) / n), *at((k + .75) / n)), fill="#888", width=3 * K)

for n, r in enumerate(BASE["rooms"], 1):
    x, y, w, h = max(r["areas"], key=lambda a: a[2] * a[3])
    size = " + ".join("%d × %d" % (a[2], a[3]) for a in r["areas"]) + " m"
    if w < 3:  # 좁은 복도는 이름을 옆에
        text((X(x + w) + 14 * K, Y(y + h / 2) - 13 * K), "%d. %s" % (n, r["name"]), 22, anchor="lm", bold=.5)
        text((X(x + w) + 14 * K, Y(y + h / 2) + 13 * K), size, 18, "#444", "lm")
        continue
    small = w < 7
    text((X(x + w / 2), Y(y + h / 2) - 13 * K), "%d. %s" % (n, r["name"]), 22 if small else 32, bold=.5, bg="#eeeeee")
    text((X(x + w / 2), Y(y + h / 2) + (13 if small else 20) * K), size, 18 if small else 22, "#444", bg="#eeeeee")

for x, y, perch in BASE["range"]["targets"]:
    dr.ellipse((X(x + .2), Y(y + .2), X(x + .8), Y(y + .8)), outline="#111", width=3 * K)
    if perch:
        text((X(x + .5), Y(y + .5)), str(perch + 1), 15)
    else:
        dr.ellipse((X(x + .42), Y(y + .42), X(x + .58), Y(y + .58)), fill="#111")
for s in BASE["stations"]:
    x, y = s["cell"]
    dr.rectangle((X(x + .06), Y(y + .06), X(x + .94), Y(y + .94)), fill="#111")
    text((X(x + .5), Y(y + .5)), MARK.get(s["page"], "?"), 22, "#fff", bold=.4)
    if not passes((x, y), (0, -1)):
        text((X(x + .5), Y(y + 1) + 14 * K), s["name"], 18, bg="#eeeeee")
    elif not passes((x, y), (0, 1)):
        text((X(x + .5), Y(y) - 13 * K), s["name"], 18, bg="#eeeeee")
    elif not passes((x, y), (-1, 0)):
        text((X(x + 1) + 9 * K, Y(y + .5)), s["name"], 18, anchor="lm", bg="#eeeeee")
    else:
        text((X(x) - 9 * K, Y(y + .5)), s["name"], 18, anchor="rm", bg="#eeeeee")
x, y = spawn
dr.ellipse((X(x + .12), Y(y + .12), X(x + .88), Y(y + .88)), outline="#111", width=4 * K)
text((X(x + .5), Y(y + .5)), "P", 18)
text((X(x + 1) + 9 * K, Y(y + .5)), "시작 위치", 18, anchor="lm", bg="#eeeeee")
text((MX, 30 * K), "거점 평면도", 36, anchor="lm", bold=.6)
text((MX, 68 * K), "한 칸 = 1 m. 굵은 선 = 벽, 점선 = 트인 곳, 검은 칸 = 시설, 과녁 = 표적 (숫자는 그 층 높이의 받침에 선 표적)", 20, "#333", "lm")
text((X(W), 30 * K), "%d × %d m" % (W, H), 26, "#333", "rm")
text((MX, Y(H) + 58 * K), "고칠 곳을 그림 위에 그리거나, 번호와 칸 숫자로 적어 주세요.  예) 5번 방을 8 × 6으로,  T를 (10, 14)로", 20, "#333", "lm")
im.resize((im.width // K, im.height // K), Image.LANCZOS).save(sys.argv[1], optimize=True)
