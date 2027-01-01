#!/usr/bin/env python3
"""바닥재 텍스처를 만든다 -> textures/floors.png (4×3장, 한 장 256×256), textures/stains.png (기름 얼룩 2×2개. 밝을수록 짙다). 쓰는 법: python3 tools/floor_textures.py [--uv]
장의 순서는 scenes/raid/raid_blocks.gd의 LOOK, 한 장이 덮는 크기(m)는 scenes/raid/cutaway.gdshader의 SPAN과 같아야 한다.
색은 raid_fx.gd의 색상표에서 온다. 왼쪽과 오른쪽, 위와 아래가 이어진다. 때와 얼룩, 안전선과 벽가의 띠는 셰이더가 얹는다.
그림 프로그램으로 직접 고쳐 그려도 된다: 이 도구를 다시 돌리면 덮인다. --uv는 검사용 눈금판을 textures/floors_uv.png로 만든다."""
import os, re, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
N = 256
NAMES = ["concrete", "asphalt", "epoxy", "lino", "vinyl", "raised", "metlakh", "white", "terrazzo", "mat", "grating", "checker"]
SPAN = [3.0, 4.0, 4.0, 4.0, 4.0, 4.8, 3.2, 4.0, 4.0, 2.0, 2.0, 2.0]
src = open(os.path.join(ROOT, "scenes/raid/raid_fx.gd")).read()
PAINT = {k: [np.array([float(v) for v in c.split(",")]) for c in re.findall(r"Color\(([^)]*)\)", row)]
         for k, row in re.findall(r'"(wood|army|rust|stone)": \[(.*)\]', src)}
rng = np.random.default_rng(71)  # 장마다 새로 뽑는다 (맨 아래)
Y, X = np.mgrid[0:N, 0:N]


def soft(nx, ny=None):
    """부드러운 얼룩 0~1. 한 장에 nx×ny개. 가장자리가 이어진다"""
    ny = ny or nx
    g = rng.random((ny, nx))
    x, y = X * nx / N, Y * ny / N
    i, j = x.astype(int), y.astype(int)
    f, h = x - i, y - j
    f, h = f * f * (3 - 2 * f), h * h * (3 - 2 * h)
    a = g[j % ny, i % nx] * (1 - f) + g[j % ny, (i + 1) % nx] * f
    b = g[(j + 1) % ny, i % nx] * (1 - f) + g[(j + 1) % ny, (i + 1) % nx] * f
    return a * (1 - h) + b * h


def cloud(n):
    return (soft(n) * 4 + soft(n * 2) * 2 + soft(n * 4)) / 7


def grain(px=1):
    """px 크기의 알갱이 0~1"""
    return np.kron(rng.random((N // px, N // px)), np.ones((px, px)))


def flat(kind, step, k):
    return np.ones((N, N, 3)) * PAINT[kind][step] * k


def dye(c, mask, color, how=1.0):
    m = (np.clip(mask, 0, 1) * how)[..., None]
    return c * (1 - m) + np.asarray(color) * m


def lit(c, k):
    return c * (k[..., None] if np.ndim(k) else k)


def joint(size, wide, axes="xy"):
    """size px마다의 줄. 장의 가장자리에 걸친 줄은 반씩 나뉜다"""
    out = np.zeros((N, N), bool)
    for a, v in (("x", X), ("y", Y)):
        if a in axes:
            out |= (v + wide // 2) % size < wide
    return out


def walk(steps, turn, start=None, way=None):
    """구불구불한 금의 칸들"""
    p = np.array(start if start is not None else rng.random(2) * N, float)
    a = way if way is not None else rng.random() * 6.283
    out = np.zeros((N, N), bool)
    for _ in range(steps):
        a += rng.normal(0, turn)
        p += (np.cos(a), np.sin(a))
        out[int(p[1]) % N, int(p[0]) % N] = True
    return out


def shift(m, x, y):
    return np.roll(np.roll(m, x, 1), y, 0)


def chips(count, low, high):
    """모난 조각들: 조각의 번호 (0 = 바탕)"""
    out = np.zeros((N, N), int)
    for i in range(count):
        cx, cy = rng.random(2) * N
        r = rng.uniform(low, high)
        k = rng.integers(3, 6)
        a = rng.random() * 6.283 + np.arange(k) * 6.283 / k
        far = r * rng.uniform(0.6, 1.0, k)
        dx, dy = (X - cx + N / 2) % N - N / 2, (Y - cy + N / 2) % N - N / 2
        out[np.all([dx * np.cos(t) + dy * np.sin(t) < f for t, f in zip(a, far)], 0)] = i + 1
    return out


def concrete():
    c = lit(flat("stone", 2, 0.72), 0.9 + 0.2 * cloud(3) + 0.05 * (grain(2) - 0.5))
    for _ in range(4):  # 잔금: 어두운 금과 그 아래의 밝은 턱
        m = walk(rng.integers(50, 130), 0.28)
        c = lit(c, np.where(shift(m, 0, 1) & ~m, 1.1, 1.0))
        c = lit(c, np.where(m, 0.6, 1.0))
    c = lit(c, np.where(chips(26, 1.0, 2.6) > 0, 0.82, 1.0))  # 패인 자국
    j = joint(N, 4)
    c = lit(c, np.where(shift(j, 3, 3) & ~j, 1.08, 1.0))
    return lit(c, np.where(j, 0.55, 1.0))


def asphalt():
    c = lit(flat("stone", 1, 0.62), 0.82 + 0.28 * grain() + 0.12 * (cloud(3) - 0.5))
    stones = chips(620, 0.8, 2.0)
    c = lit(c, np.where(stones > 0, 1.1 + 0.9 * rng.random(621)[stones], 1.0))
    for _ in range(3):
        c = lit(c, np.where(walk(70, 0.3), 0.6, 1.0))
    return lit(c, np.where(joint(N, 4, "x"), 0.6, 1.0))


def stroke(steps, turn, wide):
    """부드러운 선 0~1: 네 배로 그려서 줄인다. wide = 굵기(px). 가장자리를 넘으면 반대쪽에서 이어진다"""
    k = 4
    a, p, line = rng.random() * 6.283, rng.random(2) * N * k, []
    for _ in range(steps):
        line.append(tuple(p))
        a += rng.normal(0, turn)
        p = p + np.array((np.cos(a), np.sin(a))) * k
    im = Image.new("L", (N * k, N * k))
    d = ImageDraw.Draw(im)
    for x in (-N * k, 0, N * k):
        for y in (-N * k, 0, N * k):
            d.line([(u + x, v + y) for u, v in line], fill=255, width=max(1, round(wide * k)), joint="curve")
    return np.asarray(im.resize((N, N), Image.BOX)) / 255.0


def epoxy():
    c = lit(flat("stone", 2, 0.86), 0.97 + 0.05 * cloud(3))
    for _ in range(26):  # 긁힌 자국
        c = lit(c, 1 + rng.choice([-0.16, 0.12]) * stroke(rng.integers(10, 40), 0.03, 0.8))
    for _ in range(2):  # 바퀴 자국
        c = lit(c, 1 - 0.1 * stroke(150, 0.015, 7) * (0.4 + 0.6 * cloud(12)))
    return c


def stains():
    """기름 얼룩 네 개: 크고 작은 방울이 번져 이어진 꼴. 짙은 속과 옅은 테, 둘레에 튄 방울. 저마다 제 칸 안에서 끝난다"""
    m = 256
    y, x = (np.mgrid[0:m, 0:m] + 0.5) / m
    out = []
    for k in range(4):
        pick = np.random.default_rng([72, k])
        warp = [sum(np.sin(x * u + y * v + w) * 0.4 / (20 + abs(u) + abs(v)) for u, v, w in pick.uniform([-70, -70, 0], [70, 70, 6.3], (14, 3))) for _ in range(2)]
        a, b = x + warp[0], y + warp[1]
        field = np.zeros((m, m))
        way, at = pick.random() * 6.283, np.array([0.5, 0.5])
        for r in np.linspace(0.15, 0.06, 6):  # 한쪽으로 흐르며 작아진다
            field += np.exp(-((a - at[0]) ** 2 + (b - at[1]) ** 2) / r ** 2)
            way += pick.normal(0, 0.7)
            at = np.clip(at + np.array((np.cos(way), np.sin(way))) * r, 0.24, 0.76)
        amount = 0.35 * np.clip((field - 0.45) / 0.07, 0, 1) + 0.25 * np.clip((field - 0.75) / 0.12, 0, 1) + 0.4 * np.clip((field - 0.9) / 1.6, 0, 1)
        for cx, cy, r in pick.uniform([0.12, 0.12, 0.006], [0.88, 0.88, 0.022], (9, 3)):  # 튄 방울
            amount = np.maximum(amount, 0.8 * np.clip((r - np.hypot(x - cx, y - cy)) / 0.01 + 0.5, 0, 1))
        rim = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y))
        out.append(amount * np.clip(rim / 0.05 - 0.5, 0, 1))
    return np.vstack([np.hstack(out[:2]), np.hstack(out[2:])])


def lino():
    c = lit(flat("army", 2, 0.86), 0.9 + 0.1 * soft(48, 24) + 0.08 * soft(96, 48) + 0.06 * grain())
    c = dye(c, soft(90, 45) > 0.86, PAINT["army"][3], 0.3)  # 잔 대리석 무늬
    c = dye(c, soft(90, 45) > 0.88, PAINT["army"][1], 0.3)
    j = joint(N // 2, 2, "x")
    lift = (np.abs(X - 128) < 7) & (soft(2, 9) > 0.66)  # 들뜬 이음매: 한쪽은 밝고 한쪽은 그늘
    side = (X + 64) % 128 - 64
    c = lit(c, np.where(lift & (side < 0), 1.22, 1.0))
    c = lit(c, np.where(lift & (side >= 0), 0.66, 1.0))
    return lit(c, np.where(j, 0.5, 1.0))


def vinyl():
    t = N // 8
    i, j = X // t, Y // t
    odd = (i + j) % 2 == 1
    c = np.where(odd[..., None], np.array([0.3, 0.235, 0.18]), PAINT["stone"][3] * 0.74)
    tone = rng.uniform(0.9, 1.08, (8, 8))[j, i]
    vein = np.abs(cloud(20) - 0.5) < 0.025  # 대리석 결
    c = lit(c, tone * (0.93 + 0.1 * cloud(20) + 0.04 * grain()) * np.where(vein, np.where(odd, 1.12, 0.93), 1.0))
    for a, b in ((1, 5), (6, 2)):  # 떨어져 나간 장: 접착제를 긁은 자국
        m = (i == a) & (j == b)
        c = np.where(m[..., None], lit(flat("stone", 1, 0.8), 0.8 + 0.35 * (((X + Y // 3) % 4) < 2) + 0.1 * grain(2)), c)
        c = lit(c, np.where(m & ((X % t < 3) | (Y % t < 3)), 0.6, 1.0))
    for a, b in ((4, 0), (2, 3), (7, 6)):  # 깨진 모서리
        c = lit(c, np.where((i == a) & (j == b) & (X % t + Y % t < 11), 0.55, 1.0))
    return lit(c, np.where(joint(t, 1), 0.62, 1.0))


def raised():
    t = N // 8
    i, j, x, y = X // t, Y // t, X % t, Y % t
    c = lit(flat("stone", 2, 0.95), rng.uniform(0.92, 1.06, (8, 8))[j, i] * (0.97 + 0.05 * grain()))
    near = np.minimum(np.minimum(x, t - 1 - x), np.minimum(y, t - 1 - y))
    for a, b in ((2, 1), (3, 1), (6, 4), (1, 6)):  # 찬 바람이 나오는 판
        m = (i == a) & (j == b) & (near >= 5)
        c = lit(c, np.where(m & ((x - 5) % 4 < 2) & ((y - 5) % 4 < 2), 0.22, 1.0))
    corner = (np.abs(np.minimum(x, t - 1 - x) - 3) < 1) & (np.abs(np.minimum(y, t - 1 - y) - 3) < 1)
    c = lit(c, np.where(corner, 0.45, 1.0))
    c = lit(c, np.where((x == 1) | (y == 1), 1.12, 1.0))
    return lit(c, np.where((x == 0) | (y == 0) | (x == t - 1) | (y == t - 1), 0.42, 1.0))


def metlakh():
    t = N // 8
    i, j = X // t, Y // t
    x, y = np.abs(X % t - (t - 1) / 2), np.abs(Y % t - (t - 1) / 2)
    c = lit(flat("stone", 3, 0.84), rng.uniform(0.9, 1.06, (8, 8))[j, i] * (0.97 + 0.05 * grain()))
    d = t - 1 - x - y  # 모서리에서 잰 마름모
    c = np.where((d < 8)[..., None], PAINT["rust"][1] * (0.9 + 0.2 * grain(2)[..., None]), c)
    c = lit(c, np.where(((X % t == 1) | (Y % t == 1)) & (d >= 9), 1.08, 1.0))
    gap = ((np.maximum(x, y) > t / 2 - 1) & (d >= 8)) | (np.abs(d - 8.5) < 0.8)
    for a, b in ((5, 2), (1, 7)):  # 금 간 장
        m = (i == a) & (j == b) & (np.abs(X % t - Y % t * 0.6 - 7 + 2 * soft(64)) < 0.9) & (d > 9)
        c = lit(c, np.where(m, 0.6, 1.0))
    return dye(c, gap, PAINT["stone"][1] * 0.95)


def white():
    c = lit(flat("stone", 3, 1.05), 0.97 + 0.04 * cloud(2) + 0.012 * grain())
    for _ in range(14):
        c = lit(c, np.where(walk(rng.integers(6, 22), 0.04), 0.92, 1.0))
    return c


def terrazzo():
    c = lit(flat("stone", 2, 0.8), 0.95 + 0.06 * cloud(3) + 0.05 * grain())
    for count, low, high in ((900, 0.7, 1.4), (330, 1.4, 2.6), (60, 2.6, 4.0)):
        m = chips(count, low, high)
        tint = np.array([PAINT["stone"][3], PAINT["stone"][3] * 1.1, PAINT["stone"][1], PAINT["stone"][1] * 0.8, PAINT["rust"][2], PAINT["wood"][2]])
        pick = tint[rng.choice(6, count + 1, p=[0.34, 0.2, 0.2, 0.1, 0.08, 0.08])]
        c = np.where((m > 0)[..., None], c * 0.35 + pick[m] * 0.65, c)
    j = joint(N // 2, 3)
    c = np.where(j[..., None], PAINT["wood"][2] * 0.85 * (0.9 + 0.2 * grain(2)[..., None]), c)
    return c


def mat():
    y = Y % 16
    k = np.select([y < 2, y < 4, y < 10, y < 12], [0.55, 0.9, 1.25, 1.6], 0.75)
    return lit(flat("stone", 0, 1.3), k * (0.9 + 0.2 * grain(2)))


def grating():
    bar = X % 16 < 6
    rod = (Y % 64 < 7)
    c = lit(flat("stone", 0, 0.5), 0.8 + 0.4 * grain(2))
    c = np.where((rod & ~bar)[..., None], PAINT["stone"][1] * 0.8, c)
    c = np.where(bar[..., None], PAINT["stone"][2] * np.where(X % 16 < 2, 1.15, 0.85)[..., None], c)
    return lit(c, 0.94 + 0.12 * cloud(4))


def checker():
    t = 16  # 1/8m
    i, j = X // t, Y // t
    x, y = X % t - 7.5, Y % t - 7.5
    odd = (i + j) % 2 == 1
    a, b = np.where(odd, y, x), np.where(odd, x, y)
    bump = np.abs(a) / 7.2 + np.abs(b) / 2.6 < 1
    shade = np.where(b < 0, 1.5, 1.22)
    c = lit(flat("stone", 2, 0.76), np.where(bump, shade, 0.95 + 0.06 * grain(2)))
    c = lit(c, np.where(shift(bump, 1, 2) & ~bump, 0.66, 1.0))
    c = dye(c, cloud(6) > 0.68, PAINT["rust"][1], 0.35)
    j = joint(N // 2, 5)
    c = lit(c, np.where(shift(j, 4, 4) & ~j, 1.15, 1.0))
    c = lit(c, np.where(j, 0.4, 1.0))
    rivet = ((X % 128 - 10) ** 2 + (Y % 128 - 10) ** 2 < 8)
    return lit(c, np.where(rivet, 1.5, 1.0))


def uv_sheet():
    """눈금판: 0.5m마다 색이 바뀌고 1m마다 줄, 가운데에 이름과 위쪽(▲)"""
    out = []
    font = ImageFont.load_default(26)
    for k, name in enumerate(NAMES):
        m = SPAN[k]
        half = ((X * m / N / 0.5).astype(int) + (Y * m / N / 0.5).astype(int)) % 2
        im = Image.fromarray(np.where(half[..., None] == 1, [205, 205, 200], [120, 120, 118]).astype(np.uint8))
        d = ImageDraw.Draw(im)
        for v in np.arange(0, m, 1.0):
            d.line([(v * N / m, 0), (v * N / m, N)], fill=(190, 60, 40), width=3)
            d.line([(0, v * N / m), (N, v * N / m)], fill=(40, 90, 180), width=3)
        d.rectangle([0, 0, N - 1, N - 1], outline=(20, 20, 20), width=3)
        d.text((N / 2, N / 2), "%s\n%.1fm ^" % (name, m), font=font, fill=(0, 0, 0), anchor="mm", align="center")
        out.append(np.asarray(im))
    return out


def srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


if __name__ == "__main__":
    uv = "--uv" in sys.argv
    if uv:
        sheets = uv_sheet()
    else:
        sheets = []
        for k, name in enumerate(NAMES):
            rng = np.random.default_rng([71, k])  # 한 장을 고쳐도 다른 장은 그대로다
            sheets.append((srgb(globals()[name]()) * 255 + 0.5).astype(np.uint8))
    rows = [np.hstack(sheets[k:k + 4]) for k in range(0, 12, 4)]
    path = os.path.join(ROOT, "textures", "floors_uv.png" if uv else "floors.png")
    Image.fromarray(np.vstack(rows)).save(path, optimize=True)
    print(path, os.path.getsize(path))
    if not uv:
        Image.fromarray((stains() * 255 + 0.5).astype(np.uint8)).save(os.path.join(ROOT, "textures", "stains.png"), optimize=True)
