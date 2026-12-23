# Sons de synthèse et petites textures procédurales. Lancer depuis candela3d/ : python outils/fabrique.py
import numpy as np, wave
from PIL import Image, ImageFilter
R = 44100; rng = np.random.default_rng(4)
def ecrire(n, x, vol=.9):
    x = x / np.abs(x).max() * vol; w = wave.open(f'sons/{n}.wav', 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype('<i2').tobytes()); w.close()
def bande(n, f0, f1):   # bruit filtré, bouclable (synthèse spectrale)
    f = np.fft.rfftfreq(n, 1 / R); s = np.zeros(len(f), complex); k = (f > f0) & (f < f1)
    s[k] = rng.normal(size=k.sum()) + 1j * rng.normal(size=k.sum()); s[k] /= np.maximum(f[k], 30) ** .9; x = np.fft.irfft(s, n); return x / np.abs(x).max()
N = R * 24; t = np.arange(N) / R
a = bande(N, 25, 160) * .8 + bande(N, 160, 900) * .22 * (1 + .5 * np.sin(2 * np.pi * t / 24 * 3)) + .05 * np.sin(2 * np.pi * 50 * t) + .025 * np.sin(2 * np.pi * 100 * t)
for _ in range(9):   # gouttes et craquements lointains
    i = rng.integers(0, N); L = int(R * 1.4); u = np.arange(L) / R; f = rng.uniform(500, 1300)
    g = sum(np.sin(2 * np.pi * f * (1 + .5 * np.exp(-u * 60)) * np.maximum(u - d, 0)) * np.exp(-np.maximum(u - d, 0) * 24) * k * (u > d) for d, k in ((0, 1), (.11, .35), (.23, .2), (.41, .1)))
    np.add.at(a, (i + np.arange(L)) % N, g * rng.uniform(.03, .1))
ecrire('ambiance', a, .5)
L = int(R * 1.6); u = np.arange(L) / R   # contacteur qui claque, puis ballast de lampe
c = sum(np.sin(2 * np.pi * f * u) * np.exp(-u * d) * k for f, d, k in ((83, 9, 1), (211, 14, .7), (467, 20, .5), (903, 28, .35), (1741, 45, .3))) + rng.normal(size=L) * np.exp(-u * 90) * .8
b = np.sign(np.sin(2 * np.pi * 100 * u)) * .05 * np.exp(-u * 1.8) * (rng.random(L) > .1); ecrire('lampe', c + b, .9)
u = np.arange(int(R * .9)) / R; ecrire('coeur', sum(np.sin(2 * np.pi * (52 - 14 * np.clip(u - d, 0, 1)) * (u - d)) * np.exp(-np.maximum(u - d, 0) * 17) * (u > d) * k for d, k in ((0, 1), (.27, .7))), .8)
u = np.arange(int(R * .28)) / R; ecrire('culasse', rng.normal(size=len(u)) * (np.exp(-u * 120) + .8 * np.exp(-np.abs(u - .13) * 130)) + np.sin(2 * np.pi * 2300 * u) * np.exp(-u * 70) * .4, .55)
# Projecteur de torche : cœur chaud, couronne, défauts de réflecteur, puis large nappe faible (le bord utile est à 1/1.9)
S = 768; y, x = np.mgrid[0:S, 0:S] / (S - 1) * 2 - 1; nappe = .30 * np.clip((.98 - np.hypot(x, y)) / .75, 0, 1) ** .8; x, y = x * 1.9, y * 1.9; r = np.hypot(x, y); an = np.arctan2(y, x)
irr = 1 + .05 * np.sin(an * 7 + 1) * np.sin(r * 30) + .04 * np.sin(an * 13)
i = (.72 * np.exp(-(r / .24) ** 2) + .26 * np.exp(-(r / .55) ** 4) + .05 * np.exp(-((r - .60) / .05) ** 2) + .16) * irr * np.clip((.97 - r) / .30, 0, 1) ** 1.2
i = np.maximum(np.clip(i / 1.2, 0, 1), nappe); im = np.stack([i, i * (.97 - .05 * np.clip(r - .3, 0, 1)), i * (.93 - .1 * np.clip(r - .3, 0, 1))], -1); Image.fromarray((im * 255).astype('uint8')).save('textures/faisceau.png')
# Trou de balle : albédo + normale
S = 128; y, x = np.mgrid[0:S, 0:S] / (S - 1) * 2 - 1; an = np.arctan2(y, x); r = np.hypot(x, y) * (1 + .13 * np.sin(an * 5 + .6) + .09 * np.sin(an * 11))
al = np.clip((.78 - r) / .3, 0, 1); co = np.where(r < .2, .015, np.clip(.30 + .25 * (r - .2), 0, .55)); Image.fromarray((np.dstack([co, co * .97, co * .92, al]) * 255).astype('uint8')).save('textures/trou.png')
h = -np.exp(-(r / .3) ** 2); gy, gx = np.gradient(h); n = np.dstack([-gx * 14, gy * 14, np.ones_like(h)]); n /= np.linalg.norm(n, axis=-1, keepdims=True); Image.fromarray(((n * .5 + .5) * 255).astype('uint8')).save('textures/trou_n.png')
i = np.clip(1 - np.hypot(x, y), 0, 1) ** 1.5; Image.fromarray((np.dstack([np.ones((S, S, 3)), i]) * 255).astype('uint8')).save('textures/fumee.png')
# Éclair de bouche
S = 256; y, x = np.mgrid[0:S, 0:S] / (S - 1) * 2 - 1; r = np.hypot(x, y); an = np.arctan2(y, x); f = .35 + .28 * np.abs(np.cos(an * 2.5 + .3)) ** 3 + .1 * np.sin(an * 9); i = np.clip(1 - r / f, 0, 1)
Image.fromarray((np.dstack([np.ones((S, S)), .55 + .45 * i, .2 + .8 * i ** 2, np.clip(i * 1.8, 0, 1)]) * 255).astype('uint8')).save('textures/eclair.png')
