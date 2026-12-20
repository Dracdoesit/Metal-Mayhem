# Bakes tileable noise textures used by the surface shaders (original, CC0 by construction).
import numpy as np, sys, os
from PIL import Image
out = sys.argv[1]; N = 1024
rng = np.random.default_rng(11)
fx = np.fft.fftfreq(N)[:, None]; fy = np.fft.fftfreq(N)[None, :]
fr = np.sqrt(fx**2 + fy**2) + 1e-6
def band(lo_px, beta):
    w = rng.standard_normal((N, N))
    F = np.fft.fft2(w) * (fr ** -beta) * (fr > 1.0 / lo_px)
    x = np.real(np.fft.ifft2(F))
    x = (x - x.mean()) / (x.std() + 1e-9)
    return x
def norm01(x, lo=-2.5, hi=2.5): return np.clip((x - lo) / (hi - lo), 0, 1)
R = norm01(band(400, 1.3))          # large blotches
G = norm01(band(90, 1.1))           # mid
B = norm01(band(12, 0.6))           # fine grain
# A: tileable voronoi cell edges (cracks / plates)
pts = rng.uniform(0, N, (90, 2))
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
d1 = np.full((N, N), 1e9, np.float32); d2 = np.full((N, N), 1e9, np.float32)
for p in pts:
    for ox in (-N, 0, N):
        for oy in (-N, 0, N):
            dx = xx - (p[0] + ox); dy = yy - (p[1] + oy)
            if abs(ox) == N and (p[0] > N * 0.3 and ox > 0 or p[0] < N * 0.7 and ox < 0): pass
            d = np.sqrt(dx * dx + dy * dy)
            m = d < d1
            d2 = np.where(m, d1, np.minimum(d2, d)); d1 = np.where(m, d, d1)
edge = d2 - d1
A = 1 - np.clip(edge / 6.0, 0, 1)
A = A * (0.4 + 0.6 * G)   # broken cracks
img = np.stack([R, G, B, A], -1)
Image.fromarray((img * 255).astype(np.uint8), "RGBA").save(os.path.join(out, "noise_rgba.png"))
# normal map from combined height
h = R * 0.5 + G * 0.6 + B * 0.35 - A * 0.5
gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 3.0
gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 3.0
n = np.stack([-gx, -gy, np.ones_like(h)], -1)
n /= np.linalg.norm(n, axis=-1, keepdims=True)
Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8), "RGB").save(os.path.join(out, "noise_normal.png"))
# soft particle sprite + spark + smoke puff
s = 128; yy, xx = np.mgrid[0:s, 0:s] / (s - 1) * 2 - 1; r = np.sqrt(xx**2 + yy**2)
soft = np.clip(1 - r, 0, 1) ** 2
Image.fromarray((np.stack([np.ones_like(soft)] * 3 + [soft], -1) * 255).astype(np.uint8), "RGBA").save(os.path.join(out, "soft.png"))
smk = band(40, 1.0)[:s, :s]; smk = norm01(smk, -2, 2)
puff = np.clip(1 - r, 0, 1) ** 1.2 * (0.55 + 0.45 * smk)
puff = np.clip(puff * 1.4, 0, 1)
Image.fromarray((np.stack([np.ones_like(puff)] * 3 + [puff], -1) * 255).astype(np.uint8), "RGBA").save(os.path.join(out, "puff.png"))
# scorch decal
s = 256; yy, xx = np.mgrid[0:s, 0:s] / (s - 1) * 2 - 1; r = np.sqrt(xx**2 + yy**2)
nz = norm01(band(30, 1.0)[:s, :s], -2, 2)
a = np.clip((1 - r * (0.8 + 0.5 * nz)) * 1.6, 0, 1)
Image.fromarray((np.stack([np.zeros_like(a)] * 3 + [a * 0.9], -1) * 255).astype(np.uint8), "RGBA").save(os.path.join(out, "scorch.png"))
print("tex ok")
