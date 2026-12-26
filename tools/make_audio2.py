# 이 게임에서 새로 쓰는 효과음을 합성한다 (방 분위기, 악마 목소리, 음악은 이전 게임의 소리를 그대로 쓴다).
# numpy 만 있으면 된다. 블렌더의 파이썬으로도 돌아간다:
#   blender -b --python tools/make_audio2.py -- sounds
import sys, wave, os
import numpy as np

OUT = sys.argv[sys.argv.index("--") + 1]
SR = 44100
rng = np.random.default_rng(5)


def T(d): return np.arange(int(d * SR)) / SR


def filt(x, lo=None, hi=None, o=4):
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / SR), 1e-3)
    g = np.ones_like(f)
    if lo: g = g / np.sqrt(1 + (lo / f) ** (2 * o))
    if hi: g = g / np.sqrt(1 + (f / hi) ** (2 * o))
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))


def modal(d, modes, seed=0):
    t = T(d); x = np.zeros_like(t); r = np.random.default_rng(seed)
    for f, tau, a in modes:
        x += a * np.sin(2 * np.pi * f * t + r.uniform(0, .6)) * np.exp(-t / tau)
    return x


def burst(d, lo, hi, tau, a=1.0, at=.001):
    t = T(d)
    n = filt(rng.standard_normal(len(t)), lo, hi, 2)
    n /= np.abs(n).max() + 1e-9
    return n * np.exp(-t / tau) * np.minimum(1, t / at) * a


def mix(d, *parts):
    out = np.zeros(int(d * SR))
    for x, at in parts:
        i = int(at * SR); x = x[:max(0, len(out) - i)]
        out[i:i + len(x)] += x
    return out


def room(x, wet=.25, tail=.7):
    n = int(tail * SR)
    ir = filt(rng.standard_normal(n), 150, 3500, 1) * np.exp(-np.arange(n) / (tail * .25 * SR))
    ir /= np.sqrt((ir ** 2).sum())
    m = len(x) + n
    w = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)
    y = np.zeros(m); y[:len(x)] = x
    return y + wet * w


def save(name, x, peak=.8, fade=.03):
    k = int(fade * SR); x = x.copy(); x[-k:] *= np.linspace(1, 0, k)
    x = np.tanh(x / (np.abs(x).max() + 1e-9) * 1.2); x = x / np.abs(x).max() * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def metal(base, d, tau, seed):
    r = np.random.default_rng(seed)
    return modal(d, [(base * k * r.uniform(.98, 1.02), tau / (1 + i * .45), 1 / (1 + i * .5)) for i, k in enumerate((1, 1.51, 2.27, 2.93, 3.77, 4.9, 6.3))], seed)


def sweep(d, a, b, w=.5):                       # 바람 가르는 소리
    t = T(d); n = rng.standard_normal(len(t)); y = np.zeros_like(t); lo = 0.0; bp = 0.0
    f = np.interp(t, [0, d * .5, d], [a, b, a])
    for i in range(len(t)):
        g = 2 * np.sin(np.pi * f[i] / SR)
        lo += g * bp; bp += g * (n[i] - lo - w * bp); y[i] = bp
    return y * np.sin(np.pi * t / d) ** 2


for i in range(3):
    save("swing" + ("" if i == 0 else "_%d" % (i + 1)), sweep(.22, 500 + i * 90, 1900 + i * 200), .5)
    save("slash" + ("" if i == 0 else "_%d" % (i + 1)), room(mix(.35, (burst(.2, 300, 3000, .025), 0), (burst(.3, 80, 500, .05, .9), .004), (metal(1700 + i * 230, .3, .05, i) * .35, 0)), .15, .3), .75)
    save("clang" + ("" if i == 0 else "_%d" % (i + 1)), room(mix(.7, (metal(620 + i * 70, .7, .16, 10 + i), 0), (burst(.1, 1000, 8000, .012, .8), 0), (burst(.2, 90, 400, .05, 1.0), 0)), .25), .8)
    save("tick_step" + ("" if i == 0 else "_%d" % (i + 1)), room(mix(.12, (burst(.05, 900, 5000, .008, .6), 0), (metal(2300 + i * 300, .1, .02, 20 + i) * .5, .004)), .2, .25), .4)
    save("flesh" + ("" if i == 0 else "_%d" % (i + 1)), mix(.4, (burst(.35, 60, 600, .07), 0), (burst(.2, 500, 2500, .03, .4), .01), (burst(.2, 200, 900, .05, .4), .06)), .8)
save("parry", room(mix(1.3, (metal(1180, 1.2, .5, 31), 0), (metal(1770, 1.0, .35, 32) * .6, .01), (burst(.08, 2000, 10000, .01), 0), (burst(.2, 70, 300, .06), 0)), .35, 1.0), .9)
save("roll", mix(.45, (burst(.4, 150, 1400, .16, 1, .05), 0), (burst(.1, 700, 3000, .02, .5), .2), (metal(1900, .1, .02, 4) * .2, .24)), .5)
save("holy", room(modal(2.6, [(523, 1.1, 1), (1046 * 1.01, .8, .6), (1317, .6, .45), (2093 * 1.02, .4, .3), (2790, .25, .2), (262, 1.2, .5), (531, .9, .3)], 3), .4, 1.4), .85)
save("toll", room(mix(2.0, (modal(2.0, [(98, .9, 1), (147 * 1.01, .7, .8), (233, .5, .7), (311, .35, .5), (466, .25, .35), (623, .15, .3)], 5), 0), (burst(.08, 100, 1500, .02, .8), 0)), .35, 1.2), .9)
save("boom", room(mix(1.0, (modal(.9, [(46, .25, 1.4), (71, .16, .9), (118, .1, .6)], 6), 0), (burst(.5, 60, 900, .11), 0), (burst(.3, 800, 4000, .04, .4), .01)), .3, .8), .95)
save("spike", room(mix(.5, (burst(.06, 600, 5000, .01), 0), (metal(840, .4, .09, 7), .003), (burst(.3, 100, 500, .05), 0)), .25, .5), .8)
save("shoot", mix(.35, (burst(.05, 300, 2500, .012), 0), (modal(.3, [(190, .06, 1), (287, .04, .7)], 8), 0), (sweep(.3, 1500, 3200) * .5, .02)), .7)
t = T(1.1)
save("thread", room(np.sin(2 * np.pi * np.cumsum(180 + 260 * (t / 1.1) ** 2) / SR) * np.exp(-((t - .6) / .4) ** 2) * (.6 + .4 * np.sin(2 * np.pi * 31 * t)) + burst(1.1, 1500, 6000, .5, .25, .3), .3, .7), .55)
save("snip", room(mix(.5, (burst(.04, 1500, 9000, .008), 0), (modal(.45, [(330, .12, 1), (661, .09, .6), (988, .06, .4)], 9), .008)), .25, .5), .8)
save("shard", room(modal(.7, [(2637, .18, 1), (3951, .12, .7), (5274, .08, .4), (3136, .2, .6)], 11), .3, .6), .45)
save("equip", mix(.4, (burst(.1, 120, 900, .03), 0), (metal(980, .3, .06, 12) * .6, .03), (burst(.1, 100, 600, .03, .7), .1)), .6)
save("mend", room(modal(1.2, [(392, .5, 1), (494, .5, .8), (587, .5, .8), (784, .4, .5)], 13) * np.minimum(1, T(1.2) / .15), .4, 1.0), .5)
save("visor", room(mix(1.6, (metal(410, 1.3, .3, 14), .32), (burst(.15, 200, 2500, .04), .32), (filt(rng.standard_normal(int(.35 * SR)), 900, 4200) * np.linspace(.05, .35, int(.35 * SR)), 0)), .4, 1.2), .85)
t = T(1.9)
cr = np.zeros_like(t); at = 0.0
while at < 1.6:                                  # 문: 삐걱임은 잔 딸깍임의 연속
    i = int(at * SR); x = modal(.05, [(260 + 160 * at, .012, 1), (610 + 300 * at, .008, .7), (1330, .005, .4)], int(at * 1000)); cr[i:i + len(x)] += x[:len(cr) - i] * (0.4 + .6 * np.sin(np.pi * at / 1.6))
    at += rng.uniform(.012, .035) * (1.6 - .5 * at)
save("door", room(cr + mix(1.9, (burst(.2, 60, 500, .05, 1.2), 0), (burst(.3, 50, 300, .09, .8), 1.65)), .4, 1.2), .8)
save("chair", room(mix(1.2, (filt(rng.standard_normal(int(.8 * SR)), 180, 900) * np.sin(np.pi * T(.8) / .8) * (.6 + .4 * np.sin(2 * np.pi * 47 * T(.8))), 0), (burst(.3, 50, 350, .08, 1.6), .82)), .3, .8), .75)
save("tumble", room(mix(1.4, *[(mix(.25, (burst(.12, 200, 2500, .02), 0), (metal(1300 + 260 * k, .2, .03, 40 + k) * .8, 0)), a) for k, a in enumerate((0, .28, .5, .66, .78, .9))]), .25, .5), .7)
save("crawl", room(mix(1.3, *[(burst(.09, 700, 4000, .02, rng.uniform(.4, 1)), a) for a in np.sort(rng.uniform(0, 1.1, 14))]), .25, .5), .5)
save("dust", mix(.8, (burst(.7, 200, 2600, .2, 1, .02), 0)), .45)
# 나를 부르는 소리: 입 모양 공명을 지나는 숨소리
t = T(2.6)
src = rng.standard_normal(len(t)) * .8 + .5 * np.sign(np.sin(2 * np.pi * np.cumsum(82 + 6 * np.sin(2 * np.pi * 1.3 * t)) / SR))
def vow(p): return sum(a * filt(src, c - w, c + w, 2) for c, w, a in p)
A = vow([(700, 90, 1), (1150, 120, .7), (2500, 200, .3)]); E = vow([(420, 80, 1), (1900, 150, .6), (2600, 200, .3)])
k = np.clip((t - .9) / .5, 0, 1)
g = np.clip(t / .35, 0, 1) * (1 - .75 * np.exp(-((t - 1.0) / .09) ** 2)) * np.clip((2.4 - t) / .9, 0, 1)
save("call", room((A * (1 - k) + E * k) * g, .9, 1.8), .7)
# 보스가 때리기 직전의 신호: 막을 수 있으면 맑은 쇳소리, 막을 수 없으면 낮고 거슬리는 쇳소리
save("glint", room(mix(.6, (metal(2350, .5, .13, 51), 0), (metal(3520, .4, .09, 52) * .6, .012), (burst(.05, 3000, 12000, .008, .5), 0)), .3, .5), .7)
save("glint_red", room(mix(.7, (metal(740, .6, .16, 53), 0), (metal(785, .6, .16, 54) * .8, 0), (metal(1480, .4, .08, 55) * .5, .01), (burst(.1, 1500, 7000, .02, .6), 0)), .3, .5), .8)
# 악마에게 잡아먹힐 때: 비명 같은 포효, 뼈 으스러지는 소리, 삼키는 소리
t = T(1.7)
f0 = np.interp(t, [0, .10, .55, 1.7], [210, 640, 560, 170]) * (1 + .035 * np.sin(2 * np.pi * 27 * t) + .02 * filt(rng.standard_normal(len(t)), None, 60) / .05)
def saw(f): return 2 * ((np.cumsum(f) / SR) % 1.0) - 1
src = saw(f0) + .8 * saw(f0 * 1.47) + .7 * saw(f0 * .251) + 1.1 * rng.standard_normal(len(t))
src *= .65 + .35 * np.sign(np.sin(2 * np.pi * np.cumsum(np.interp(t, [0, 1.7], [74, 38])) / SR))      # 갈라지는 목
sc = filt(src, 780, 1500, 2) + .8 * filt(src, 2300, 3900, 2) + .7 * filt(src, 90, 320, 2)
save("shriek", room(np.tanh(sc * 1.6) * np.minimum(1, t / .018) * np.clip((1.68 - t) / .75, 0, 1) ** 1.3, .35, 1.1), .97)
save("crunch", room(mix(.75, (burst(.3, 45, 260, .06, 1.6), 0), *[(mix(.12, (burst(.1, 500, 5200, rng.uniform(.004, .014), rng.uniform(.5, 1)), 0), (modal(.1, [(rng.uniform(280, 900), .012, 1), (rng.uniform(1200, 2300), .006, .6)], k), 0)), a) for k, a in enumerate(np.sort(rng.uniform(0, .34, 15)))]), .18, .4), .95)
t = T(1.3)
g1 = np.sin(2 * np.pi * np.cumsum(np.interp(t, [0, .16, .3, .5, 1.3], [95, 210, 70, 120, 45])) / SR) * (np.exp(-((t - .15) / .07) ** 2) + .8 * np.exp(-((t - .48) / .09) ** 2))
sl = filt(rng.standard_normal(len(t)), 180, 1300, 2) * (.5 + .5 * np.sin(2 * np.pi * np.interp(t, [0, 1.3], [17, 7]) * t)) ** 3 * np.exp(-((t - .5) / .38) ** 2)
save("gulp", room(g1 + 1.6 * sl + mix(1.3, (burst(.5, 40, 170, .16, 1.0, .03), .55)), .3, .6), .9)
print("AUDIO2 OK")
