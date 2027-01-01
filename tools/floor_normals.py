#!/usr/bin/env python3
"""바닥재의 요철과 광택을 만든다 -> textures/floors_n.png (장의 순서와 크기는 floors.png와 같다). 쓰는 법: python3 tools/floor_normals.py
재질마다 높이 그림 h(px)를 그리고, 이웃한 높이의 차이에서 면이 기운 방향을 뽑는다. 빨강·초록 = 기운 방향(128이 평평함), 파랑 = 거칠기(낮을수록 번들거린다).
얕고 굵은 무늬만 둔다: 잔 긁힘과 알갱이는 반짝이는 점으로 튄다. 기운 정도는 그대로 담고, 세기(0.3)는 셰이더(cutaway.gdshader의 depth)가 곱한다."""
import os
import numpy as np
from PIL import Image
import floor_textures as T
from floor_textures import N, X, Y, NAMES, ROOT, cloud, joint, soft


def edge(size):
    """타일의 가장자리에서 잰 거리 (px)"""
    half = (size - 1) / 2
    return size / 2 - np.maximum(abs(X % size - half), abs(Y % size - half))


def tiles(size, gap, deep, tilt=0.0):
    """줄눈이 파인 타일. 장마다 조금씩 기운다"""
    n = N // size
    a, b = T.rng.normal(0, tilt, (2, n, n))[:, Y // size, X // size]
    return np.clip(edge(size) / gap, 0, 1) * deep + a * (X % size - (size - 1) / 2) + b * (Y % size - (size - 1) / 2)


def surface(name):
    """[높이(px), 거칠기]"""
    if name == "concrete":
        return soft(8) * 2.5 + soft(16) - joint(N, 5) * 3, 0.7 + 0.15 * cloud(5)
    if name == "asphalt":
        return soft(24) * 2 + soft(9) * 2, 0.95
    if name == "epoxy":
        return soft(7) * 2.2, 0.2 + 0.12 * cloud(5)
    if name == "lino":
        return soft(6) * 3.5 - joint(N // 2, 4, "x") * 2, 0.45 + 0.12 * cloud(5)
    if name == "vinyl":
        return tiles(32, 2, 1.2, 0.07), 0.4 + 0.12 * cloud(6)
    if name == "raised":
        return tiles(32, 2.5, 2, 0.05), 0.5
    if name == "metlakh":  # 여덟모 타일과 모서리의 마름모
        gem = abs(31 - abs(X % 32 - 15.5) - abs(Y % 32 - 15.5) - 8.5)
        return tiles(32, 3, 2, 0.09) - np.clip(1.8 - gem, 0, 1.8), np.where((edge(32) < 1.2) | (gem < 1), 0.9, 0.24)
    if name == "white":
        return soft(6) * 1.2, 0.2 + 0.08 * cloud(5)
    if name == "terrazzo":
        return tiles(N // 2, 3, 1.6) + soft(7), np.where(edge(N // 2) < 1.5, 0.4, 0.24 + 0.1 * cloud(5))
    if name == "mat":
        return np.select([Y % 16 < 2, Y % 16 < 12], [0, 2.5], 0.8), 0.75
    if name == "grating":
        return (X % 16 < 6) * 3.0, 0.5
    if name == "checker":
        x, y = X % 16 - 7.5, Y % 16 - 7.5
        odd = (X // 16 + Y // 16) % 2 == 1
        a, b = np.where(odd, y, x), np.where(odd, x, y)
        return np.clip(1.3 * (1 - abs(a) / 7.2 - abs(b) / 2.6), 0, 1) * 3 - joint(N // 2, 5) * 2.5, 0.4 + 0.25 * cloud(5)


def sheet(name):
    T.rng = np.random.default_rng([9, NAMES.index(name)])  # 한 장을 고쳐도 다른 장은 그대로다
    h, rough = surface(name)
    near = [np.roll(h, s, a) for a in (0, 1) for s in (1, -1)]  # 가장자리가 이어지게 감아서 잰다
    h = (h * 4 + sum(near)) / 8  # 모서리를 둥글게
    gx, gy = ((np.roll(h, -1, a) - np.roll(h, 1, a)) / 2 for a in (1, 0))
    long = np.sqrt(gx ** 2 + gy ** 2 + 1)
    return (np.dstack([0.5 - gx / long / 2, 0.5 - gy / long / 2, np.broadcast_to(rough, h.shape)]) * 255 + 0.5).astype(np.uint8)


if __name__ == "__main__":
    sheets = [sheet(name) for name in NAMES]
    path = os.path.join(ROOT, "textures", "floors_n.png")
    Image.fromarray(np.vstack([np.hstack(sheets[k:k + 4]) for k in range(0, 12, 4)])).save(path, optimize=True)
    print(path, os.path.getsize(path))
