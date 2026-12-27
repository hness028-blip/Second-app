# makes the small sounds of AFFI Ludo (own sounds, no samples)
import math, random, struct, wave, sys, os
R = 22050
random.seed(5)
def save(name, f, d):
    n = int(R * d); v = [f(i / R) for i in range(n)]
    m = max(1e-6, max(abs(x) for x in v))
    w = wave.open(os.path.join(sys.argv[1], f's_{name}.wav'), 'w'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
    w.writeframes(b''.join(struct.pack('<h', int(x / m * 26000 * min(1, (n - i) / 200))) for i, x in enumerate(v))); w.close()
s = lambda f, t: math.sin(2 * math.pi * f * t)
e = lambda t, k: math.exp(-t * k) if t >= 0 else 0
nz = [random.uniform(-1, 1) for _ in range(R * 2)]
noise = lambda t: nz[int(t * R) % len(nz)]
knocks = [0, .09, .17, .24, .33, .45, .6]
save('roll', lambda t: sum((noise(t) * .6 + s(900 + 90 * i, t)) * e(t - k, 90) * (1 - i * .09) for i, k in enumerate(knocks) if t >= k), .75)
save('step', lambda t: (s(640, t) + .4 * s(1280, t)) * e(t, 45), .12)
save('tap', lambda t: s(520 + 500 * t, t) * e(t, 40), .1)
save('kill', lambda t: s(700 - 900 * t, t) * e(t, 7) + noise(t) * e(t, 22) * .7, .5)
save('coin', lambda t: s(1318, t) * e(t, 14) + (s(1976, t) * e(t - .08, 9) if t > .08 else 0), .55)
def tune(notes, step, k):
    return lambda t: sum((s(f, t) + .35 * s(2 * f, t) + .15 * s(3 * f, t)) * e(t - i * step, k) for i, f in enumerate(notes) if t >= i * step)
save('win', tune([523, 659, 784, 1047, 784, 1047, 1319], .13, 5), 1.6)
save('lose', tune([523, 466, 392, 311], .2, 5), 1.2)
save('up', tune([659, 880, 1175], .09, 7), .7)
save('open', tune([392, 523, 659, 988], .07, 6), .9)
save('card', lambda t: noise(t) * e(t, 38) * min(1, t * 120), .14)
save('hit', lambda t: (s(1900, t) + .6 * s(3100, t) + noise(t) * .3) * e(t, 75), .09)
save('pot', lambda t: (s(180 - 120 * t, t) + noise(t) * .25) * e(t, 13), .3)
