#!/usr/bin/env python3
"""Genera music/<nombre>_ritmo.lua a partir de una canción (.ogg/.wav/.mp3) para que el fondo, los botones y el logo vayan
con la música (ui/backdrop.lua). Uso:  python3 tools/ritmo.py game/music/menu.ogg
Saca, 30 veces por segundo, la energía (e) y los graves (b) de 0 a 99, los golpes de bombo (kicks, con su fuerza kf),
los golpes fuertes (hits: explosiones, caídas) y los cambios de sección (secs). Necesita ffmpeg y numpy."""
import sys, os, subprocess
import numpy as np

def main(path):
    sr = 22050
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-f', 'f32le', '-ac', '1', '-ar', str(sr), '-'], capture_output=True).stdout
    y = np.frombuffer(raw, dtype=np.float32)
    fps = 30; hop = sr // fps; n = len(y) // hop
    rms = np.sqrt((y[:n * hop].reshape(n, hop) ** 2).mean(1))
    win = 2048
    W = np.lib.stride_tricks.sliding_window_view(np.pad(y, (win // 2, win)), win)[::hop][:n] * np.hanning(win)
    Sp = np.abs(np.fft.rfft(W, axis=1)); freqs = np.fft.rfftfreq(win, 1 / sr)
    bass = Sp[:, freqs < 150].sum(1)
    flux = np.concatenate([[0], np.maximum(0, np.diff(np.log1p(Sp), axis=0)).sum(1)])
    def norm(v, lo=5, hi=98):
        a, b = np.percentile(v, lo), np.percentile(v, hi); return np.clip((v - a) / (b - a + 1e-9), 0, 1)
    def smooth(v, k):
        out = np.zeros_like(v); acc = v[0]
        for i, x in enumerate(v): acc = acc + (x - acc) * k; out[i] = acc
        return out
    e = smooth(norm(rms), .25); b = smooth(norm(bass), .35)
    hop2 = sr // 200; n2 = len(y) // hop2
    W2 = np.lib.stride_tricks.sliding_window_view(np.pad(y, (win // 2, win)), win)[::hop2][:n2] * np.hanning(win)
    B2 = np.log1p(np.abs(np.fft.rfft(W2, axis=1))[:, (freqs > 35) & (freqs < 140)].sum(1))
    on = np.convolve(np.maximum(0, np.diff(B2, prepend=B2[0])), np.ones(3) / 3, 'same')
    thr = np.percentile(on, 93); kicks = []
    for i in range(1, n2 - 1):
        if on[i] > thr and on[i] >= on[i - 1] and on[i] >= on[i + 1]:
            t = i / 200
            if not kicks or t - kicks[-1] >= .3: kicks.append(t)
    kf = [round(float(min(1, b[min(n - 1, int(k * fps))] * 1.1)), 2) for k in kicks]
    fl = norm(flux, 50, 99.7); thr2 = np.percentile(fl, 99.2); hits = []
    for i in range(1, n - 1):
        if fl[i] >= thr2 and fl[i] >= fl[i - 1] and fl[i] >= fl[i + 1] and e[i] > .45:
            t = i / fps
            if not hits or t - hits[-1] >= 3: hits.append(t)
    ew = np.convolve(e, np.ones(60) / 60, 'same'); secs = []
    for i in range(60, n - 60):
        if ew[i + 30] - ew[i - 30] > .15:
            t = i / fps
            if not secs or t - secs[-1] >= 8: secs.append(t)
    q = lambda v: ','.join(str(int(round(x * 99))) for x in v)
    name = os.path.splitext(os.path.basename(path))[0]
    out = os.path.join(os.path.dirname(path), name + '_ritmo.lua')
    open(out, 'w').write(f'''-- Ritmo de music/{os.path.basename(path)} (generado con tools/ritmo.py a partir del audio): energía (e) y graves (b)
-- 30 veces por segundo de 0 a 99, golpes de bombo (kicks, fuerza en kf), golpes fuertes (hits) y cambios de sección (secs).
return {{fps = {fps}, dur = {n / fps:.3f},
e = {{{q(e)}}},
b = {{{q(b)}}},
kicks = {{{",".join(f"{k:.3f}" for k in kicks)}}},
kf = {{{",".join(str(v) for v in kf)}}},
hits = {{{",".join(f"{h:.2f}" for h in hits)}}},
secs = {{{",".join(f"{s:.2f}" for s in secs)}}}}}
''')
    print(out, f'{n / fps:.1f} s', len(kicks), 'bombos', len(hits), 'golpes', len(secs), 'secciones')

if __name__ == '__main__':
    for p in sys.argv[1:]: main(p)
