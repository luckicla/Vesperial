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
    # --- pulso: tempo por autocorrelación de los golpes de graves y rejilla regular de pulsos ---
    hop2 = sr // 200; n2 = len(y) // hop2
    W2 = np.lib.stride_tricks.sliding_window_view(np.pad(y, (win // 2, win)), win)[::hop2][:n2] * np.hanning(win)
    S2 = np.abs(np.fft.rfft(W2, axis=1))
    B2 = np.log1p(S2[:, (freqs > 35) & (freqs < 140)].sum(1))
    on = np.convolve(np.maximum(0, np.diff(B2, prepend=B2[0])), np.ones(3) / 3, 'same')
    oc = on - on.mean()
    ac = np.correlate(oc[:min(len(oc), 200 * 60)], oc[:min(len(oc), 200 * 60)], 'full')[min(len(oc), 200 * 60) - 1:]
    lags = np.arange(len(ac)) / 200
    m = (lags > 60 / 180) & (lags < 60 / 70)            # entre 70 y 180 pulsos por minuto
    period = lags[m][np.argmax(ac[m])]
    # tempo fino y fase a la vez: la rejilla que más golpes de graves recoge en toda la canción (si el tempo se desvía un poco,
    # al final de la canción los pulsos irían a destiempo)
    onS = np.convolve(on, np.ones(3), 'same')
    best, phase = -1, 0
    p0 = period
    for per in np.arange(p0 * .985, p0 * 1.015, .0002):
        for ph in np.arange(0, per, 0.004):
            idx = ((np.arange(ph, len(y) / sr, per)) * 200).astype(int)
            idx = idx[idx < len(onS)]
            sc = onS[idx].sum()
            if sc > best: best, phase, period = sc, ph, per
    grid = np.arange(phase, len(y) / sr, period)
    # cada pulso se queda si de verdad hay graves golpeando cerca (en los parones no late), con su fuerza
    thr = np.percentile(on, 70)
    kicks, kf = [], []
    for t in grid:
        i = int(t * 200)
        win_on = on[max(0, i - 6):i + 7]
        if len(win_on) and win_on.max() > thr:
            kicks.append(round(float(t), 3)); kf.append(round(float(min(1, .35 + b[min(n - 1, int(t * fps))] * .8)), 2))
    # --- notas y golpes agudos (melodía, cajas, platillos): mueven la tinta ---
    Mf = np.log1p(S2[:, (freqs > 400) & (freqs < 6000)])
    mflux = np.maximum(0, np.diff(Mf, axis=0, prepend=Mf[:1])).sum(1)
    mflux = np.convolve(mflux, np.ones(4) / 4, 'same')
    o = np.array([mflux[int(i / fps * 200):int((i + 1) / fps * 200)].max() if int(i / fps * 200) < len(mflux) else 0 for i in range(n)])
    o = norm(o, 30, 99)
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
-- 30 veces por segundo de 0 a 99, notas y golpes agudos (o: mueven la tinta), pulso de la canción (bpm, beat, phase) con los
-- golpes de bombo encima de la rejilla de pulsos (kicks, fuerza en kf), golpes fuertes (hits) y cambios de sección (secs).
return {{fps = {fps}, dur = {n / fps:.3f},
e = {{{q(e)}}},
b = {{{q(b)}}},
o = {{{q(o)}}},
bpm = {60 / period:.2f}, beat = {period:.4f}, phase = {phase:.3f},
kicks = {{{",".join(f"{k:.3f}" for k in kicks)}}},
kf = {{{",".join(str(v) for v in kf)}}},
hits = {{{",".join(f"{h:.2f}" for h in hits)}}},
secs = {{{",".join(f"{s:.2f}" for s in secs)}}}}}
''')
    print(out, f'{n / fps:.1f} s', f'{60 / period:.1f} bpm', len(kicks), 'bombos', len(hits), 'golpes', len(secs), 'secciones')

if __name__ == '__main__':
    for p in sys.argv[1:]: main(p)
