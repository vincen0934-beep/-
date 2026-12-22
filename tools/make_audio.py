# 게임의 소리를 처음부터 합성한다 (타이틀 음악 bgm_title 만 따로 받은 곡이라 여기서 만들지 않는다).
#   python tools/make_audio.py sounds all          전부
#   python tools/make_audio.py sounds shake laugh   이름으로 일부만
# numpy, scipy, soundfile 필요. 반복되는 소리는 원형 버퍼에 그려서 이음새가 없다.
import sys
import numpy as np
import soundfile as sf
from scipy.signal import fftconvolve

SR = 44100
TAU = 2 * np.pi
rng = np.random.default_rng(13)


# ================================================================ 도구
def T(d):
    return np.arange(int(d * SR)) / SR


def filt(x, fn):
    """주파수 응답 fn(f) 을 곱하는 필터 (원형이라 반복음에도 안전)"""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = fn(np.maximum(f, 1e-3))
    X = np.fft.rfft(x, axis=0)
    return np.fft.irfft(X * (g if x.ndim == 1 else g[:, None]), len(x), axis=0)


def lp(fc, o=4):
    return lambda f: 1 / np.sqrt(1 + (f / fc) ** (2 * o))


def hp(fc, o=4):
    return lambda f: 1 / np.sqrt(1 + (fc / f) ** (2 * o))


def bp(a, b, o=3):
    return lambda f: hp(a, o)(f) * lp(b, o)(f)


def formant(peaks, floor=0.02, tilt=1.0):
    """사람 입 모양의 공명: peaks = [(중심, 폭, 세기)...]"""
    def fn(f):
        g = np.full_like(f, floor)
        for c, w, a in peaks:
            g += a / (1 + ((f - c) / w) ** 2)
        return g * (300 / (300 + f)) ** tilt
    return fn


def noise(n):
    return rng.standard_normal(n)


def env(n, a, r, p=1.0):
    e = np.ones(n)
    a, r = max(1, int(a * SR)), max(1, int(r * SR))
    a, r = min(a, n), min(r, n)
    e[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    e[-r:] *= np.cos(np.linspace(0, np.pi / 2, r)) ** (2 * p)
    return e


def wander(n, rate, seed=0):
    """천천히 흔들리는 매끄러운 난수 (-1..1), 처음과 끝이 이어진다"""
    k = max(3, int(n / SR * rate))
    v = np.random.default_rng(seed + 1000).uniform(-1, 1, k)
    x = np.arange(n) / n * k
    i = x.astype(int)
    u = x - i
    u = u * u * (3 - 2 * u)
    return v[i % k] * (1 - u) + v[(i + 1) % k] * u


def modal(d, modes):
    """부딪힌 물체의 울림: modes = [(주파수, 감쇠초, 세기)...]"""
    t = T(d)
    x = np.zeros_like(t)
    for f, tau, a in modes:
        x += a * np.sin(TAU * f * t + rng.uniform(0, 0.6)) * np.exp(-t / tau)
    return x


def put(buf, x, at, g=1.0, pan=0.0, wrap=False):
    i = int(at * SR)
    l, r = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
    s = np.stack([x * l, x * r], 1) * g * 1.414 if x.ndim == 1 else x * g
    if wrap:
        idx = (i + np.arange(len(s))) % len(buf)
        np.add.at(buf, idx, s)
    else:
        e = min(len(buf), i + len(s))
        if e > i:
            buf[i:e] += s[:e - i]


def room(d, damp=1.0, pre=0.018, seed=5):
    """돌벽 지하실의 울림"""
    r = np.random.default_rng(seed)
    n = int((d * 1.6 + pre) * SR)
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    for lo, hi, k, g in ((40, 350, 1.25, 1.0), (350, 1800, 1.0, 0.8), (1800, 5500, 0.5 / damp, 0.45), (5500, 12000, 0.22 / damp, 0.2)):
        w = filt(r.standard_normal((n, 2)), bp(lo, hi))
        out += w * (g * np.exp(-6.9 * t / (d * k)))[:, None]
    p = int(pre * SR)
    out = np.concatenate([np.zeros((p, 2)), out[:-p]])
    out[p:p + 200] *= np.linspace(0, 1, 200)[:, None]
    return out / np.sqrt((out ** 2).sum(0)).mean()


def verb(x, d, wet, damp=1.0, wrap=False, pre=0.018):
    if x.ndim == 1:
        x = np.stack([x, x], 1)
    h = room(d, damp, pre)
    if wrap:
        n = len(x)
        H = np.zeros((n, 2))
        np.add.at(H, np.arange(len(h)) % n, h)
        w = np.fft.irfft(np.fft.rfft(x, axis=0) * np.fft.rfft(H, axis=0), n, axis=0)
    else:
        w = np.stack([fftconvolve(x[:, c], h[:, c])[:len(x)] for c in (0, 1)], 1)
    return x + w * wet


def saw(f, n, vib=0.0, rate=5.0, jit=0.0, seed=0):
    """f 는 숫자 또는 배열. 목소리와 현의 바탕이 되는 톱니파"""
    t = np.arange(n) / SR
    ff = np.broadcast_to(np.asarray(f, float), (n,)) * (1 + vib * np.sin(TAU * rate * t + seed) + jit * wander(n, 30, seed))
    ph = np.cumsum(ff) / SR + (seed * 0.37) % 1
    return 2 * (ph % 1) - 1


def cents(c):
    return 2 ** (c / 1200)


def midi(m):
    return 440 * 2 ** ((m - 69) / 12)


OO = [(310, 70, 1.0), (680, 90, 0.35), (2300, 200, 0.05)]
AH = [(650, 100, 1.0), (1080, 120, 0.6), (2550, 220, 0.12), (3300, 300, 0.06)]
OH = [(430, 80, 1.0), (780, 100, 0.55), (2400, 200, 0.08)]
UH = [(480, 90, 1.0), (1150, 140, 0.45), (2300, 220, 0.12), (3200, 300, 0.06)]


# ================================================================ 악기
def choir(f, d, vowel=OO, voices=5, a=1.5, r=2.5, breath=0.03):
    n = int(d * SR)
    out = np.zeros((n, 2))
    for v in range(voices):
        s = saw(f * cents(rng.uniform(-14, 14)), n, 0.004, rng.uniform(4.2, 5.6), 0.004, v + 1) + breath * 8 * noise(n) * 0.2
        s = filt(s, lambda q: formant(vowel)(q) * lp(4500)(q))
        put(out, s, 0, 1 / voices, rng.uniform(-0.8, 0.8))
    return out * env(n, a, r)[:, None]


def strings(f, d, voices=4, a=1.0, r=1.5, bright=2200, trem=0.0):
    n = int(d * SR)
    out = np.zeros((n, 2))
    for v in range(voices):
        s = saw(f * cents(rng.uniform(-10, 10)), n, 0.0035, rng.uniform(4.5, 6), 0.003, v + 11) + 0.05 * noise(n)
        if trem:
            s *= 0.55 + 0.45 * np.sin(TAU * trem * T(d)[:n] + v * 1.3)
        s = filt(s, lambda q: lp(bright, 1.5)(q) * hp(f * 0.7, 2)(q) * (1 + 1.2 / (1 + ((q - 480) / 120) ** 2) + 0.8 / (1 + ((q - 1250) / 260) ** 2)))
        put(out, s, 0, 1 / voices, rng.uniform(-0.7, 0.7))
    return out * env(n, a, r)[:, None]


def piano(f, d=7.0, vel=0.6):
    t = T(d)
    x = np.zeros_like(t)
    B = 0.0004
    for k in range(1, 18):
        fk = f * k * np.sqrt(1 + B * k * k)
        if fk > 7000:
            break
        a = np.exp(-k * (0.42 - 0.2 * vel)) * (1 + 0.5 * np.sin(k * 1.7))
        for det in (-1.6, 1.9):                 # 조율이 틀어진 낡은 피아노
            x += a * np.sin(TAU * fk * cents(det * 2.2) * t) * np.exp(-t * (0.35 + 0.16 * k))
    th = filt(noise(len(t)) * np.exp(-t * 60), bp(80, 900)) * 0.5
    return (x + th) * env(len(t), 0.003, 1.0)


def musicbox(f, d=3.5):
    f *= cents(rng.uniform(-12, 12))
    return modal(d, [(f, 0.9, 1.0), (f * 2.003, 0.5, 0.18), (f * 5.42, 0.16, 0.22), (f * 8.9, 0.06, 0.12)]) * env(int(d * SR), 0.001, 0.5)


def bell(f, d=8.0, bright=1.0):
    x = 0
    for m, tau, a in ((0.5, 5.5, 0.7), (1.0, 4.0, 1.0), (1.193, 3.2, 0.75), (1.506, 2.2, 0.45), (2.0, 2.4, 0.6), (2.514, 1.2, 0.3 * bright), (2.662, 1.1, 0.3 * bright), (3.011, 0.8, 0.25 * bright), (4.166, 0.45, 0.25 * bright), (5.43, 0.25, 0.2 * bright), (6.79, 0.15, 0.15 * bright)):
        x = x + modal(d, [(f * m, tau, a), (f * m * 1.0021, tau * 0.9, a * 0.6)])
    return x * env(int(d * SR), 0.002, 1.5)


def drum(f0=48, d=1.6, hard=0.5):
    t = T(d)
    ph = np.cumsum(f0 * (1 + 1.6 * np.exp(-t * 28))) / SR
    x = np.sin(TAU * ph) * np.exp(-t * 3.6) + 0.35 * np.sin(TAU * ph * 1.59) * np.exp(-t * 7)
    x += hard * filt(noise(len(t)) * np.exp(-t * 30), bp(90, 1400)) * 1.2
    return np.tanh(1.6 * x)


def boom(f=36, d=4.0):
    t = T(d)
    ph = np.cumsum(f * (1 + 0.9 * np.exp(-t * 5))) / SR
    return np.tanh(1.5 * np.sin(TAU * ph)) * np.exp(-t * 1.3) * env(len(t), 0.006, 0.8)


def bowed_metal(f, d):
    """금속을 활로 긁는 듯한 소름 끼치는 소리"""
    n = int(d * SR)
    t = T(d)
    x = np.zeros(n)
    for i, m in enumerate((1, 1.483, 2.216, 2.741, 3.93, 5.12)):
        w = wander(n, 1.2, i + int(f))
        x += np.sin(TAU * np.cumsum(f * m * (1 + 0.004 * w)) / SR) * (0.55 + 0.45 * wander(n, 2.3, i + 40)) / (1 + i * 0.6)
    x += 0.25 * filt(noise(n), bp(f * 2, f * 6))
    return x * env(n, d * 0.55, d * 0.4)


def drone(n, freqs, rate=0.12, seed=0):
    """이음새 없는 저음 울림: 주파수를 버퍼 길이에 딱 맞춘다"""
    t = np.arange(n) / SR
    L = n / SR
    out = np.zeros((n, 2))
    for i, (f, a) in enumerate(freqs):
        for c in (0, 1):
            q = round(f * L * (1 + (0.0025 if c else -0.0025))) / L
            out[:, c] += a * np.sin(TAU * q * t + i + c) * (0.7 + 0.3 * wander(n, rate, seed + i * 3 + c))
    return out


def air(n, a, b, rate=0.2, seed=0):
    x = filt(np.random.default_rng(seed + 7).standard_normal((n, 2)), bp(a, b, 2))
    x /= np.sqrt((x ** 2).mean())
    return x * (0.55 + 0.45 * np.stack([wander(n, rate, seed), wander(n, rate, seed + 1)], 1))


def creak(d=1.4, lo=16, hi=46):
    """낡은 나무가 삐걱"""
    n = int(d * SR)
    f = lo + (hi - lo) * (0.5 + 0.5 * wander(n, 2.0, int(rng.integers(999)))) * np.sin(np.linspace(0, np.pi, n)) ** 0.5
    ph = np.cumsum(f * (1 + 0.15 * wander(n, 25, 3))) / SR
    imp = np.zeros(n)
    hit = np.where(np.diff(np.floor(ph)) > 0)[0]
    imp[hit] = rng.uniform(0.4, 1.0, len(hit))
    m = modal(0.05, [(370, 0.012, 1), (735, 0.009, 0.8), (1240, 0.006, 0.7), (1960, 0.004, 0.5), (2900, 0.002, 0.3)])
    return fftconvolve(imp, m)[:n] * env(n, d * 0.2, d * 0.35)


def drip():
    t = T(0.35)
    f = rng.uniform(700, 1300)
    ph = np.cumsum(f * (1 + 0.9 * np.minimum(t / 0.05, 1.5))) / SR
    return np.sin(TAU * ph) * np.exp(-t * 38) * env(len(t), 0.002, 0.05)


# ================================================================ 주사위와 책상
def die_hit(v=1.0, table=True):
    """주사위 하나가 펠트 위에 한 번 부딪힘: 뼈 같은 딱 + 책상의 둔한 울림"""
    k = rng.uniform(0.88, 1.14)
    x = modal(0.16, [(2150 * k, 0.007, 0.55), (3480 * k, 0.005, 0.7), (5100 * k, 0.0035, 0.5), (7600 * k, 0.002, 0.3)]) * v ** 1.3
    n = len(x)
    t = np.arange(n) / SR
    x += filt(noise(n) * np.exp(-t * 420), bp(900, 6500)) * 0.7 * v
    if table:
        x += modal(0.16, [(148 * k, 0.028, 0.9), (262 * k, 0.02, 0.6), (415 * k, 0.012, 0.35)]) * v * 0.9
        x += filt(noise(n) * np.exp(-t * 90), lp(700)) * 0.35 * v
    return x * env(n, 0.0004, 0.04)


def die_clack(v=1.0):
    k = rng.uniform(0.85, 1.2)
    x = modal(0.06, [(2600 * k, 0.005, 0.6), (4200 * k, 0.004, 0.8), (6300 * k, 0.0025, 0.5)])
    return x * v * env(len(x), 0.0003, 0.02)


# ================================================================ 다리와 컵
def s_shake():
    """가죽 컵 안에서 주사위 하나가 구르다 책상에 엎어짐"""
    buf = np.zeros((int(1.5 * SR), 2))
    at = 0.02
    while at < 0.8:
        k = rng.uniform(0.8, 1.2)
        x = modal(0.12, [(310 * k, 0.018, 1.0), (560 * k, 0.012, 0.7), (1150 * k, 0.006, 0.5)])     # 컵 벽의 둔한 울림
        put(buf, x * env(len(x), 0.001, 0.05), at, rng.uniform(0.45, 0.9), rng.uniform(-0.3, 0.3))
        put(buf, filt(die_clack(rng.uniform(0.4, 0.9)), lp(3800, 2)), at, 0.8, rng.uniform(-0.3, 0.3))
        at += rng.uniform(0.045, 0.085)
    t = T(0.3)
    hit = modal(0.3, [(92, 0.06, 1.2), (170, 0.04, 0.9), (330, 0.02, 0.6)]) + filt(noise(len(t)) * np.exp(-t * 70), lp(1600)) * 0.8
    put(buf, hit * env(len(t), 0.001, 0.12), 0.86, 1.1)
    return verb(buf, 0.6, 0.16, 1.5)


def s_step():
    """썩은 널빤지를 밟음"""
    buf = np.zeros((int(0.6 * SR), 2))
    k = rng.uniform(0.88, 1.15)
    x = modal(0.22, [(210 * k, 0.03, 1.0), (395 * k, 0.022, 0.7), (870 * k, 0.01, 0.4)])
    x += filt(noise(len(x)) * np.exp(-T(0.22) * 80), bp(200, 2600)) * 0.5
    put(buf, x * env(len(x), 0.001, 0.08), 0)
    put(buf, creak(0.3, 20, 60) * 0.5, 0.05, 0.35)
    return verb(buf, 0.6, 0.18, 1.4)


def s_fall():
    """영혼이 떨어지며 멀어지는 비명"""
    n = int(1.3 * SR)
    t = T(1.3)[:n]
    buf = np.zeros((int(2.2 * SR), 2))
    for i, (f0, g) in enumerate(((620, 1.0), (655, 0.6), (930, 0.3))):
        f = f0 * np.exp(-t * 0.75) * (1 + 0.02 * np.sin(TAU * 7 * t))
        s = filt(saw(f, n, 0.01, 6.5, 0.012, i + 3) + 0.25 * noise(n), formant(AH, 0.01, 0.8))
        put(buf, s / np.abs(s).max() * np.exp(-t * 1.6) * env(n, 0.03, 0.6), 0, g * 0.6, (i - 1) * 0.4)
    w = filt(noise(n), bp(500, 3000, 2)) * env(n, 0.3, 0.6)
    put(buf, w / np.abs(w).max(), 0, 0.2)
    return verb(buf, 2.4, 0.6)


def s_splash():
    """핏물에 풍덩"""
    buf = np.zeros((int(1.8 * SR), 2))
    t = T(0.5)
    put(buf, np.sin(TAU * np.cumsum(70 * (1 + 1.2 * np.exp(-t * 18))) / SR) * np.exp(-t * 9), 0, 1.0)
    n = int(0.7 * SR)
    w = filt(noise(n), bp(300, 3200, 2)) * np.exp(-T(0.7)[:n] * 7) * env(n, 0.012, 0.3)
    put(buf, w / np.abs(w).max(), 0.01, 0.7)
    for _ in range(14):
        put(buf, drip(), 0.08 + rng.beta(1.2, 2.5) * 0.9, rng.uniform(0.1, 0.35), rng.uniform(-0.7, 0.7))
    return verb(buf, 1.2, 0.3)


def s_lock():
    buf = np.zeros((int(0.5 * SR), 2))
    put(buf, die_hit(0.9), 0.0)
    put(buf, filt(modal(0.4, [(96, 0.05, 1.0), (171, 0.035, 0.5)]) * env(int(0.4 * SR), 0.001, 0.2), lp(400)), 0.0, 0.9)
    put(buf, die_hit(0.25), rng.uniform(0.05, 0.08), 0.6)
    return verb(buf, 0.6, 0.18, 1.5)


def s_slam():
    n = int(2.2 * SR)
    buf = np.zeros((n, 2))
    t = T(0.9)
    hit = modal(0.9, [(52, 0.16, 1.4), (83, 0.12, 1.0), (127, 0.08, 0.8), (214, 0.05, 0.6), (346, 0.03, 0.5), (590, 0.018, 0.35)])
    hit += filt(noise(len(t)) * np.exp(-t * 45), lp(2200, 2)) * 1.1
    hit *= env(len(hit), 0.0005, 0.4)
    put(buf, np.tanh(2.0 * hit), 0.0, 1.0)
    put(buf, np.tanh(1.6 * hit), 0.016, 0.45, 0.4)
    for _ in range(9):                            # 책상 위 물건들이 튀었다 떨어짐
        put(buf, die_hit(rng.uniform(0.1, 0.4)), rng.uniform(0.07, 0.42), 0.45, rng.uniform(-0.7, 0.7))
    return verb(buf, 1.6, 0.3)


# ================================================================ 화면 소리
def s_ui():
    x = modal(0.12, [(180, 0.018, 1.0), (420, 0.01, 0.6), (980, 0.005, 0.4)])
    x += filt(noise(len(x)) * np.exp(-T(0.12)[:len(x)] * 160), bp(300, 3000)) * 0.4
    buf = np.zeros((int(0.4 * SR), 2))
    put(buf, x * env(len(x), 0.001, 0.05), 0)
    return verb(buf, 0.5, 0.2, 2)


def s_bell():
    """12: 멀리서 울리는 금 간 조종"""
    buf = np.zeros((int(6 * SR), 2))
    put(buf, bell(196), 0.0, 0.8, -0.1)
    put(buf, bell(207.6, bright=0.4), 0.02, 0.3, 0.3)
    return verb(buf, 3.0, 0.6)


def s_blood():
    """살을 가르고 핏방울이 떨어짐"""
    buf = np.zeros((int(2.0 * SR), 2))
    n = int(0.28 * SR)
    cut = filt(noise(n), bp(1800, 8000, 2)) * env(n, 0.05, 0.2)
    put(buf, cut / np.abs(cut).max(), 0.0, 0.5, -0.2)
    for _ in range(16):                           # 질척임
        m = int(rng.uniform(0.02, 0.06) * SR)
        c = rng.uniform(300, 1300)
        w = filt(noise(m), bp(c * 0.8, c * 1.25)) * env(m, 0.004, 0.02)
        put(buf, w / np.abs(w).max(), 0.12 + rng.beta(1.3, 3) * 0.55, rng.uniform(0.2, 0.6), rng.uniform(-0.4, 0.4))
    t = T(0.5)
    put(buf, np.sin(TAU * 58 * t) * np.exp(-t * 9), 0.1, 0.8)
    for at in (0.72, 0.98, 1.35):
        put(buf, drip(), at, 0.35, rng.uniform(-0.4, 0.4))
    return verb(buf, 1.3, 0.3)


def s_candle():
    """훅 - 치익"""
    buf = np.zeros((int(1.5 * SR), 2))
    n = int(0.32 * SR)
    puff = filt(noise(n), bp(110, 900, 2)) * env(n, 0.04, 0.24)
    put(buf, puff / np.abs(puff).max(), 0, 0.9)
    m = int(0.9 * SR)
    siz = filt(noise(m), bp(3500, 9500, 2)) * np.exp(-T(0.9)[:m] * 5) * (0.6 + 0.4 * wander(m, 40, 2)) * env(m, 0.02, 0.2)
    put(buf, siz / np.abs(siz).max(), 0.12, 0.22)
    return verb(buf, 1.0, 0.25)


def rev_swell(d, freqs):
    x = np.zeros((int(d * SR), 2))
    for f in freqs:
        x += choir(f, d, OO, 3, 0.05, d * 0.9)
    return verb(x, 1.8, 0.6)[::-1] * env(len(x), 0.1, 0.03)[:, None]


def s_magic():
    """권능: 거꾸로 빨려드는 속삭임 뒤 낮은 울림"""
    buf = np.zeros((int(2.6 * SR), 2))
    r = rev_swell(0.7, (midi(50), midi(56), midi(61)))
    put(buf, r / np.abs(r).max(), 0, 0.7)
    n = int(0.7 * SR)
    w = filt(noise(n), formant([(1500, 300, 1), (3200, 500, 0.8), (5200, 700, 0.5)], 0, 0.2)) * (0.5 + 0.5 * wander(n, 12, 4)) * np.linspace(0, 1, n) ** 2
    put(buf, w / np.abs(w).max(), 0, 0.3)
    put(buf, boom(44, 1.6), 0.7, 0.8)
    put(buf, bell(123.5, 1.8, 0.3), 0.7, 0.25)
    return verb(buf, 1.8, 0.4)


def s_heart():
    buf = np.zeros((int(0.8 * SR), 2))
    for at, f, g in ((0.0, 46, 1.0), (0.2, 56, 0.65)):
        t = T(0.28)
        x = np.sin(TAU * np.cumsum(f * (1 + 0.8 * np.exp(-t * 40))) / SR) * np.exp(-t * 17)
        x += filt(noise(len(t)) * np.exp(-t * 50), lp(160)) * 1.2
        put(buf, np.tanh(1.8 * x) * env(len(t), 0.004, 0.08), at, g)
    return buf


def s_win():
    """이겼지만 불길하다: 낮은 종 + 풀리지 않는 현"""
    buf = np.zeros((int(4.5 * SR), 2))
    put(buf, bell(146.8, 4.4, 0.6), 0, 0.5)
    for m, g in ((38, 0.6), (50, 0.5), (57, 0.45), (61, 0.35)):     # D A C# : 끝까지 안 풀리는 긴장
        put(buf, strings(midi(m), 3.8, 4, 0.5, 2.6, 1600), 0.05, g)
    return verb(buf, 2.6, 0.5)


def s_lose():
    """추락하는 저음, 비명 같은 현, 금속"""
    buf = np.zeros((int(5.0 * SR), 2))
    put(buf, boom(34, 4.2), 0, 1.3)
    put(buf, drum(44, 1.5, 1.0), 0, 1.0)
    n = int(2.6 * SR)
    for m in (74, 75, 80, 81, 86):
        f = midi(m) * np.linspace(1.0, 0.72, n) ** 1.0
        s = filt(saw(f, n, 0.012, 7.5, 0.01, m), bp(500, 5200, 2)) * np.exp(-T(2.6)[:n] * 1.5) * env(n, 0.008, 1.0)
        put(buf, s, 0.0, 0.17, rng.uniform(-0.8, 0.8))
    put(buf, bowed_metal(311, 3.4), 0.6, 0.12, 0.3)
    put(buf, choir(midi(33), 4.2, OH, 5, 0.3, 2.5), 0.2, 0.7)
    return verb(buf, 3.0, 0.5)


def s_gong():
    """보스 등장: 천천히 부풀어 오르는 거대한 징"""
    d = 7.0
    t = T(d)
    x = np.zeros_like(t)
    for i in range(46):
        f = 52 * (1 + i * 0.47 + rng.uniform(-0.12, 0.12))
        bloom = 1 - np.exp(-t * (14 / (1 + i * 0.22)))
        x += np.sin(TAU * f * t + rng.uniform(0, 6)) * bloom * np.exp(-t * (0.42 + i * 0.045)) / (1 + i * 0.12)
    sh = filt(noise(len(t)), bp(1500, 7000, 2)) * (1 - np.exp(-t * 2.5)) * np.exp(-t * 1.1)      # 뒤늦게 번지는 쇳소리
    x += 0.35 * np.abs(x).max() * sh / np.abs(sh).max()
    buf = np.zeros((len(t), 2))
    put(buf, x / np.abs(x).max() * env(len(t), 0.002, 1.5), 0, 0.9)
    put(buf, boom(31, 5), 0, 0.9)
    put(buf, choir(midi(29), 6, OH, 6, 1.2, 3), 0.3, 0.8)
    put(buf, choir(midi(35), 6, OH, 5, 1.6, 3), 0.3, 0.5)
    return verb(buf, 3.5, 0.45)


# ================================================================ 괴물의 목소리
def throat(f0, n, vowel, rough=0.5, breath=0.25, seed=1, size=0.8):
    """성대: 거친 톱니파 + 한 옥타브 아래 떨림 + 숨. size<1 이면 몸집이 큰 목소리"""
    s = saw(f0, n, 0.0, 5, 0.05, seed) + 0.6 * saw(np.asarray(f0) * 1.007, n, 0, 5, 0.06, seed + 5)
    sub = 0.5 + 0.5 * np.sin(TAU * np.cumsum(np.broadcast_to(np.asarray(f0) / 2, (n,))) / SR)
    s = s * (1 - rough + rough * 1.6 * sub ** 2)
    s = s + breath * noise(n) * (0.5 + 0.5 * sub)
    v = [(c * size, w * size, a) for c, w, a in vowel]
    return filt(s, lambda q: formant(v, 0.01, 0.5)(q) * hp(45, 2)(q) * lp(5200, 2)(q))


def syllable(f, d, vowel, seed, h=0.05):
    n = int(d * SR)
    f0 = f * (1.12 - 0.3 * np.linspace(0, 1, n))
    x = throat(f0, n, vowel, 0.65, 0.3, seed)
    x = x / np.abs(x).max() * env(n, 0.018, d * 0.6)
    m = int((h + 0.05) * SR)
    a = filt(noise(m), formant([(900, 300, 1), (1900, 500, 0.5)], 0, 0.3))
    out = np.zeros(int(h * SR) + n)
    out[:m] += a / np.abs(a).max() * env(m, h * 0.6, 0.04) * 0.28
    out[int(h * SR):] += x
    return out


def laughter(beats, f, slow):
    buf = np.zeros((int((beats * 0.36 * slow + 1.6) * SR), 2))
    at = 0.0
    for i in range(beats):
        k = i / max(1, beats - 1)
        amp = (0.75 + 0.35 * np.sin(np.pi * min(1, k * 1.4))) * (1 - 0.45 * k)
        s = syllable(f * (1.08 - 0.28 * k) * rng.uniform(0.96, 1.04), rng.uniform(0.17, 0.23) * slow, UH if i % 3 else AH, i + 3)
        put(buf, s, at, amp)
        put(buf, s, at + 0.012, amp * 0.35, 0.6)
        at += (0.25 + 0.11 * k) * slow * rng.uniform(0.94, 1.06)
    return verb(np.tanh(1.5 * buf), 1.7, 0.3)


def s_laugh():
    return laughter(9, 82, 1.15)


def s_chuckle():
    return laughter(int(rng.integers(2, 5)), rng.uniform(66, 78), 1.1)


def s_growl():
    d = 2.6
    n = int(d * SR)
    k = np.linspace(0, 1, n)
    f0 = 40 + 26 * np.sin(np.pi * k ** 0.7) + 3 * wander(n, 9, 8)
    a = throat(f0, n, [(420, 110, 1), (900, 160, 0.7), (1900, 300, 0.3)], 0.8, 0.5, 4, 0.75)
    b = throat(f0 * 1.49, n, AH, 0.7, 0.4, 9, 0.7)
    x = a / np.abs(a).max() + 0.5 * b / np.abs(b).max()
    x *= (0.6 + 0.4 * np.sin(TAU * np.cumsum(23 + 6 * wander(n, 6, 3)) / SR)) * env(n, 0.35, 1.2)
    return verb(np.tanh(2.4 * x), 1.8, 0.35)


def breath_noise(d, inhale, seed):
    n = int(d * SR)
    r = np.random.default_rng(seed)
    pk = [(620, 180, 1), (1450, 260, 0.6), (2700, 500, 0.35)] if inhale else [(330, 120, 1), (820, 200, 0.7), (1900, 400, 0.25)]
    x = filt(r.standard_normal(n), formant(pk, 0.0, 0.4))
    x = x / np.abs(x).max()
    if not inhale:                                # 내쉴 때 목이 그르렁
        g = throat(31 + 4 * wander(n, 5, seed), n, OH, 0.85, 0.1, seed, 0.75)
        x = x + 0.55 * g / np.abs(g).max()
    return x * env(n, d * 0.45, d * 0.5)


def s_breath():
    buf = np.zeros((int(3.2 * SR), 2))
    put(buf, breath_noise(2.5, False, 21), 0)
    return verb(buf, 1.3, 0.2)


def s_claw():
    """손톱으로 나무를 긁음"""
    d = 2.3
    n = int(d * SR)
    buf = np.zeros((int(3.0 * SR), 2))
    for k in range(4):
        f = 75 + 50 * np.linspace(0, 1, n) + 30 * wander(n, 6, k + 60)
        st = (np.cumsum(f) / SR + k * 0.3) % 1
        s = noise(n) * np.exp(-st * 5) + 0.6 * (st < 0.04)
        s = filt(s, formant([(980 + k * 90, 60, 1), (2250 + k * 160, 90, 0.9), (3900 + k * 210, 140, 0.7), (5600, 260, 0.35)], 0.01, 0.1))
        put(buf, s / np.abs(s).max() * env(n, 0.25, 0.6) * (0.65 + 0.35 * wander(n, 5, k)), k * 0.03, 0.3, -0.45 + k * 0.3)
    return verb(buf, 1.2, 0.25)


def s_creak():
    buf = np.zeros((int(2.2 * SR), 2))
    put(buf, creak(1.5), 0, 1.0, rng.uniform(-0.3, 0.3))
    return verb(buf, 1.4, 0.35)


# ================================================================ 계속 깔리는 소리 (반복)
def loop_buf(d):
    return np.zeros((int(d * SR), 2))


def s_amb_candle():
    buf = loop_buf(14)
    n = len(buf)
    buf += air(n, 60, 260, 1.5, 3) * 0.05
    for _ in range(70):                           # 심지가 타닥
        d = rng.uniform(0.002, 0.012)
        m = int(d * SR) + 60
        c = filt(noise(m), bp(rng.uniform(900, 2500), rng.uniform(4000, 9000), 2)) * np.exp(-np.arange(m) / SR / (d * 0.3))
        put(buf, c / np.abs(c).max(), rng.uniform(0, 14), rng.pareto(2.2) * 0.09 + 0.02, rng.uniform(-0.6, 0.6), True)
    return np.tanh(buf * 1.5)


def s_amb_breath():
    buf = loop_buf(15.6)
    for k in range(2):
        o = k * 7.8
        put(buf, breath_noise(2.3 + k * 0.2, True, 31 + k), o, 0.5, 0, True)
        put(buf, breath_noise(3.3 - k * 0.2, False, 41 + k), o + 2.9, 0.8, 0, True)
    return verb(buf, 1.4, 0.3, 1, True)


def s_amb_drone():
    """위험: 심장을 누르는 저음과 이명"""
    buf = loop_buf(16)
    n = len(buf)
    buf += drone(n, ((41.2, 1.0), (43.7, 0.8), (82.6, 0.35), (87.5, 0.25)), 0.5, 1)
    buf += drone(n, ((3951, 0.012), (3967, 0.010)), 0.4, 5)
    buf += air(n, 90, 400, 0.6, 9) * 0.08
    return buf


def s_amb_tick():
    """지하실 벽시계: 똑 - 딱"""
    buf = loop_buf(8)
    for i in range(8):
        k = 1.0 if i % 2 == 0 else 0.8
        x = modal(0.25, [(1850 * k, 0.012, 0.6), (3100 * k, 0.007, 0.5), (640 * k, 0.03, 0.7), (190 * k, 0.05, 0.5)])
        put(buf, x * env(len(x), 0.0005, 0.08), i, 0.8, 0.35, True)
        put(buf, x * env(len(x), 0.0005, 0.08), i + 0.055, 0.2, 0.35, True)
    return verb(buf, 1.5, 0.3, 1, True)


def s_amb_room():
    """지하실: 바람, 물방울, 삐걱임, 멀리서 끌리는 것"""
    buf = loop_buf(47)
    n = len(buf)
    dry = air(n, 50, 230, 0.15, 11) * 0.16 + air(n, 380, 900, 0.12, 15) * 0.02
    for at in (3.1, 7.9, 12.2, 19.6, 24.3, 33.0, 38.8, 44.1):
        put(buf, drip(), at + rng.uniform(-0.6, 0.6), rng.uniform(0.12, 0.3), rng.uniform(-0.9, 0.9), True)
    for at, p in ((10.2, -0.7), (28.5, 0.8), (41.0, 0.3)):
        put(buf, creak(rng.uniform(0.9, 1.7), 9, 30), at, 0.28, p, True)
    m = int(2.6 * SR)
    drag = filt(noise(m), bp(70, 420)) * (0.5 + 0.5 * wander(m, 5, 77)) * env(m, 0.9, 1.2)
    put(buf, drag / np.abs(drag).max(), 21.0, 0.3, -0.8, True)
    for at in (35.4, 36.3, 37.3):                 # 위층의 발소리
        put(buf, filt(modal(0.4, [(58, 0.07, 1), (97, 0.05, 0.6)]), lp(200)), at, 0.55, 0.6, True)
    return verb(buf, 2.8, 1.1, 1, True) + dry


# ================================================================ 음악 (반복)
def s_bgm_normal():
    """승부: 거의 비어 있는 어둠. 생각을 방해하지 않게 낮고 드문드문"""
    L = 120
    buf = loop_buf(L)
    n = len(buf)
    dry = drone(n, ((32.7, 0.6), (65.4, 0.35), (69.3, 0.16), (98.1, 0.10), (103.8, 0.05)), 0.09, 4) + air(n, 90, 500, 0.08, 31) * 0.035
    notes = [(4, 36, .7), (11.5, 48, .4), (12.2, 49, .3), (22, 39, .6), (31, 36, .6), (37.5, 54, .35), (38.6, 53, .3), (49, 34, .7),
             (57, 48, .35), (57.9, 51, .3), (58.8, 50, .3), (70, 36, .7), (79, 42, .5), (86.5, 60, .25), (87.6, 61, .25), (97, 35, .65), (106, 48, .35), (107, 47, .35), (114, 37, .5)]
    for at, m, v in notes:
        put(buf, piano(midi(m), 8, v), at, 0.24 * (0.5 + v), rng.uniform(-0.3, 0.3), True)
    for at, m, d in ((8, 43, 13), (27, 44, 12), (45, 41, 14), (66, 44, 12), (83, 39, 14), (102, 43, 14)):
        put(buf, strings(midi(m), d, 4, d * 0.5, d * 0.4, 650), at, 0.35, 0, True)
        put(buf, choir(midi(m + 13), d, OO, 4, d * 0.5, d * 0.4), at + 2, 0.18, 0, True)      # 단9도: 불편한 간격
    for at, f, d in ((17, 277, 9), (41, 330, 8), (62, 233, 10), (92, 311, 9), (112, 262, 8)):
        put(buf, bowed_metal(f, d), at, 0.05, rng.uniform(-0.8, 0.8), True)
    for at in (0, 40, 77):
        put(buf, boom(30, 6), at, 0.6, 0, True)
    for at in (20.5, 68.5, 104.5):                 # 거꾸로 빨려드는 숨
        r = rev_swell(2.6, (midi(49), midi(50)))
        put(buf, r / np.abs(r).max(), at, 0.13, 0, True)
    return verb(buf, 4.5, 0.9, 1, True) + dry


def s_bgm_boss():
    """보스: 느린 의식의 북, 남자들의 저음 합창, 신경질적인 현"""
    beat = 60 / 66
    bars = 24
    L = beat * 4 * bars
    buf = loop_buf(L)
    n = len(buf)
    dry = drone(n, ((36.7, 0.5), (38.9, 0.35), (73.4, 0.3), (77.8, 0.2)), 0.2, 6) + air(n, 100, 800, 0.2, 41) * 0.03
    B = beat * 4
    roots = [38, 38, 39, 38, 38, 38, 41, 39, 34, 34, 39, 38, 38, 44, 43, 39, 38, 38, 39, 41, 34, 33, 39, 37]
    for b in range(bars):
        o = b * B
        full = b >= 4
        put(buf, drum(46, 1.8, 0.7), o, 1.0, 0, True)
        put(buf, drum(46, 1.4, 0.4), o + beat * 1.5, 0.55, 0.2, True)
        put(buf, drum(54, 1.4, 0.6), o + beat * 2, 0.75, -0.2, True)
        if b % 4 == 3:
            for k in range(6):
                put(buf, drum(62 - k * 2, 0.9, 0.6), o + beat * (3 + k / 6), 0.3 + k * 0.08, -0.5 + k * 0.2, True)
        if b % 2 == 0:                             # 쇠사슬
            for _ in range(7):
                put(buf, modal(0.4, [(rng.uniform(1500, 2400), .05, 1), (rng.uniform(3000, 4600), .03, .7), (rng.uniform(5000, 7000), .02, .4)]), o + beat * 3 + rng.uniform(0, 0.3), 0.045, 0.6, True)
        r = roots[b]
        put(buf, strings(midi(r), B + 1.2, 4, 0.3, 1.2, 700), o, 0.6, 0, True)
        if full:
            v = OH if b % 2 else AH
            put(buf, choir(midi(r), B * 0.95, v, 6, 0.25, 1.0), o, 0.8, 0, True)
            put(buf, choir(midi(r + 7 if b % 4 != 3 else r + 6), B * 0.95, v, 5, 0.3, 1.0), o, 0.5, 0, True)
            put(buf, choir(midi(r + 12), B * 0.95, v, 4, 0.4, 1.0), o, 0.35, 0, True)
        if b >= 8:                                 # 8분음표로 긁는 낮은 현
            for k in range(8):
                m = r + 12 + (0, 0, 1, 0, 0, 3, 1, -1)[k]
                put(buf, strings(midi(m), 0.34, 2, 0.012, 0.22, 1900), o + k * beat / 2, 0.34 if k % 4 else 0.5, 0.35, True)
        if b >= 12 and b % 4 >= 2:                 # 비명 같은 고음 떨림
            for m in (r + 36, r + 37, r + 42):
                put(buf, strings(midi(m), B, 2, B * 0.6, 0.3, 4200, 13), o, 0.10, -0.4, True)
    for b in (0, 8, 16):
        put(buf, boom(31, 5), b * B, 1.0, 0, True)
    return np.tanh((verb(buf, 2.8, 0.5, 1, True) + dry) * 0.6)


def s_bgm_gameover():
    """장송곡: 홀로 우는 첼로와 멀어지는 종"""
    L = 64
    buf = loop_buf(L)
    n = len(buf)
    dry = drone(n, ((30.9, 0.5), (61.7, 0.3), (92.5, 0.08)), 0.1, 8) + air(n, 150, 900, 0.1, 51) * 0.025
    line = [(2, 59, 5), (7, 62, 3), (10, 61, 5.5), (17, 59, 2.6), (19.5, 57, 2.6), (22, 54, 7), (32, 55, 4.5), (36.5, 59, 3), (39.5, 58, 6), (47, 54, 3), (50, 52, 3), (53, 47, 9)]
    for at, m, d in line:
        put(buf, strings(midi(m), d + 1.2, 2, 0.7, 1.6, 1300), at, 0.55, -0.15, True)
    for i, c in enumerate(((35, 50, 54), (31, 50, 55), (28, 47, 55), (30, 46, 52), (35, 50, 54), (31, 47, 55), (28, 49, 52), (30, 46, 54))):
        for m in c:
            put(buf, choir(midi(m), 11, OO, 4, 3.5, 4), i * 8 - 1, 0.3, 0, True)
    for at in (0, 16, 32, 48):
        put(buf, bell(123.5, 8, 0.4), at, 0.2, 0.3, True)
    return verb(buf, 4.5, 0.9, 1, True) + dry


# ================================================================ 내보내기
# 이름: (함수, RMS 목표 dB 또는 None, 최대 크기, 씨앗)
OUT = {}
for k, count in (("shake", 3), ("step", 3), ("fall", 3), ("splash", 2), ("lock", 3), ("chuckle", 4), ("creak", 3), ("claw", 1), ("slam", 2), ("growl", 2)):
    for i in range(count):
        OUT[k + ("_%d" % (i + 1) if i else "")] = (globals()["s_" + k], None, 0.88, i + 1)
for k in ("ui", "bell", "blood", "candle", "magic", "heart", "win", "lose", "gong", "laugh", "breath"):
    OUT[k] = (globals()["s_" + k], None, 0.88, 1)
OUT.update({"bgm_normal": (s_bgm_normal, -22, 0.8, 2), "bgm_boss": (s_bgm_boss, -17, 0.88, 3), "bgm_gameover": (s_bgm_gameover, -20, 0.8, 4),
            "amb_candle": (s_amb_candle, -36, 0.7, 1), "amb_breath": (s_amb_breath, -26, 0.7, 1), "amb_drone": (s_amb_drone, -20, 0.6, 1), "amb_tick": (s_amb_tick, None, 0.5, 1), "amb_room": (s_amb_room, -28, 0.7, 1)})


def main():
    global rng
    out, names = sys.argv[1], sys.argv[2:]
    names = list(OUT) if names == ["all"] else names
    for name in names:
        fn, rms, peak, seed = OUT[name]
        rng = np.random.default_rng(seed * 101 + sum(map(ord, fn.__name__)))
        x = fn()
        if x.ndim == 1:
            x = np.stack([x, x], 1)
        looped = name.startswith(("bgm_", "amb_"))
        x = filt(x, hp(24, 3)) if looped else x - x.mean(0)
        if not looped:
            m = np.abs(x).max(1)                   # 끝의 들리지 않는 부분을 자른다
            e = min(len(x), np.where(m > m.max() * 0.003)[0][-1] + 1)
            x = x[:e] * env(e, 0.0005, min(0.15, e / SR * 0.3))[:, None]
        g = peak / np.abs(x).max()
        if rms is not None:
            g = min(g, 10 ** (rms / 20) / np.sqrt((x ** 2).mean()))
        x = (x * g).astype(np.float32)
        with sf.SoundFile("%s/%s.ogg" % (out, name), "w", SR, 2, format="OGG", subtype="VORBIS") as f:
            for i in range(0, len(x), SR):
                f.write(x[i:i + SR])
        seam = np.abs(x[0] - x[-1]).max() if looped else 0
        print("%-14s %6.2fs  rms %5.1f  peak %.2f  seam %.4f  nan %s" % (name, len(x) / SR, 20 * np.log10(np.sqrt((x ** 2).mean())), np.abs(x).max(), seam, bool(np.isnan(x).any())), flush=True)


main()
