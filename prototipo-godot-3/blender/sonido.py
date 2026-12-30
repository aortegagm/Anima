# Música y efectos de sonido para la prueba. La música son las mismas canciones de Ánima
# (js/audio.js: notas, acordes y estilo), sintetizadas aquí con numpy a archivos WAV.
# Uso: python sonido.py  -> godot/sonido/*.wav
import json, os, re, wave
import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), '..', 'godot', 'sonido')
os.makedirs(OUT, exist_ok=True)
SONGS = json.load(open(os.path.join(os.path.dirname(__file__), 'canciones.json')))
rng = np.random.default_rng(1)

NOTE = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}
def midi(n):
    m = re.match(r'^([A-G])([#b]?)(-?\d)$', n)
    v = NOTE[m.group(1)] + (1 if m.group(2) == '#' else -1 if m.group(2) == 'b' else 0)
    return v + (int(m.group(3)) + 1) * 12
def freq(m): return 440 * 2 ** ((m - 69) / 12)

def chord(name):
    m = re.match(r'^([A-G][#b]?)(m7|m|7|dim|sus)?$', name)
    root = midi(m.group(1) + '3') % 12; q = m.group(2) or ''
    iv = {'m': [0, 3, 7], 'm7': [0, 3, 7, 10], '7': [0, 4, 7, 10], 'dim': [0, 3, 6], 'sus': [0, 5, 7]}.get(q, [0, 4, 7])
    return root, iv

def parse(s):
    ev, step = [], 0
    for tok in s.replace('|', ' ').split():
        n, *l = tok.split(':'); ln = int(l[0]) if l else 2
        if n != '.': ev.append((step, ln, midi(n)))
        step += ln
    return ev, step

def env(n, vol, dur_s):
    t = np.arange(n) / SR
    e = np.minimum(1, t / 0.006)
    e = np.where(t > min(dur_s * 0.5, 0.12), 0.7, 1 - 0.3 * np.clip((t - 0.006) / max(1e-3, min(dur_s * 0.5, 0.12) - 0.006), 0, 1)) * e
    e *= np.clip((dur_s - t) / 0.03, 0, 1)
    return e * vol

def osc(kind, f, dur, vol, duty=0.5):
    n = int(dur * SR); t = np.arange(n) / SR; ph = (t * f) % 1
    if kind == 'square':
        w = np.where(ph < duty, 1.0, -1.0) - (2 * duty - 1)
    else:
        w = 4 * np.abs(ph - 0.5) - 1
    return w * env(n, vol, dur)

def noise(dur, vol, kind, fc):
    n = int(dur * SR); x = rng.uniform(-1, 1, n)
    if kind == 'high':
        x = np.diff(np.concatenate([[0], x])) * 0.6
    elif kind == 'band':
        k = max(1, int(SR / fc / 2)); x = np.convolve(x, np.ones(k) / k, 'same'); x = np.diff(np.concatenate([[0], x])) * 3
    e = vol * np.exp(np.log(0.001) * np.arange(n) / n)
    return x * e

def kick():
    n = int(0.16 * SR); t = np.arange(n) / SR
    f = 140 * (40 / 140) ** np.minimum(1, t / 0.12); ph = np.cumsum(f) / SR
    return np.sin(2 * np.pi * ph) * 0.45 * np.exp(np.log(0.001) * t / 0.15)

def mix_into(buf, x, at):
    i = int(at * SR); j = min(len(buf), i + len(x))
    if j > i: buf[i:j] += x[:j - i]

def song(name, loops=1):
    d = SONGS['SONGS'][name]; st = d['style']
    chords = d['chords'].split(); total = len(chords) * 16
    sd = 60 / d['bpm'] / 4
    L = total * sd * loops
    buf = np.zeros(int(L * SR) + SR)
    mel, _ = parse(d['mel'])
    for lp in range(loops):
        o = lp * total * sd
        for step, ln, m in mel:
            dur = ln * sd
            if st.get('lead') == 'triangle': x = osc('tri', freq(m), dur * 0.95, 0.22)
            else: x = osc('square', freq(m), dur * 0.9, 0.11, st['duty'])
            mix_into(buf, x, o + step * sd)
        for bar, c in enumerate(chords):
            root, iv = chord(c); b0 = bar * 16
            br = 36 + root + (-12 if root > 6 else 0) + 12
            if st['bass'] == 'drive':
                for i in range(8): mix_into(buf, osc('tri', freq(br + (12 if i % 2 else 0) - 12), 2 * sd * 0.85, 0.26), o + (b0 + i * 2) * sd)
            elif st['bass'] == 'walk':
                for i, ofs in enumerate([0, 7, 12, 7]): mix_into(buf, osc('tri', freq(br - 12 + ofs), 4 * sd * 0.85, 0.26), o + (b0 + i * 4) * sd)
            else:
                mix_into(buf, osc('tri', freq(br - 12), 8 * sd * 0.85, 0.26), o + b0 * sd)
                mix_into(buf, osc('tri', freq(br - 5), 8 * sd * 0.85, 0.26), o + (b0 + 8) * sd)
            if st['arp'] in ('fast', 'slow'):
                notes = [60 + root + x for x in iv + [12]]; sl = 1 if st['arp'] == 'fast' else 2
                for i in range(16 // sl): mix_into(buf, osc('square', freq(notes[i % len(notes)]), sl * sd * 0.7, 0.035, 0.125), o + (b0 + i * sl) * sd)
            for s in range(16):
                dr = None
                if st['drums'] == 'battle': dr = 'k' if s % 8 == 0 else 's' if s % 8 == 4 else 'h' if s % 2 == 0 else None
                elif st['drums'] == 'pop': dr = 'k' if s in (0, 6, 10) else 's' if s in (4, 12) else 'h' if s % 2 == 1 else None
                elif st['drums'] == 'soft': dr = 'k' if s == 0 else 'h' if s % 4 == 2 else None
                if dr == 'k': mix_into(buf, kick(), o + (b0 + s) * sd)
                elif dr == 's': mix_into(buf, noise(0.12, 0.22, 'band', 1800), o + (b0 + s) * sd)
                elif dr == 'h': mix_into(buf, noise(0.035, 0.08, 'high', 7000), o + (b0 + s) * sd)
    return buf[:int(L * SR)] * 0.55

def jingle(name):
    d = SONGS['JINGLES'][name]; sd = 60 / d['bpm'] / 4
    mel, ml = parse(d['mel']); bass, bl = parse(d.get('bass', ''))
    buf = np.zeros(int((max(ml, bl) * sd + 0.5) * SR))
    for step, ln, m in mel: mix_into(buf, osc('square', freq(m), ln * sd * 0.9, 0.11, 0.5), step * sd)
    for step, ln, m in bass: mix_into(buf, osc('tri', freq(m), ln * sd * 0.85, 0.26), step * sd)
    return buf * 0.6

def save(name, x):
    x = np.clip(x, -1, 1)
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32000).astype(np.int16).tobytes())

def sweep(f0, f1, dur, vol, kind='square', duty=0.5, curve=1.0):
    n = int(dur * SR); t = np.arange(n) / SR; k = (t / dur) ** curve
    f = f0 * (f1 / f0) ** k; ph = np.cumsum(f) / SR % 1
    w = (np.where(ph < duty, 1.0, -1.0)) if kind == 'square' else (np.sin(2 * np.pi * ph) if kind == 'sine' else 4 * np.abs(ph - 0.5) - 1)
    return w * vol * np.exp(-3 * t / dur)

def add(*xs):
    n = max(len(x) for x in xs); o = np.zeros(n)
    for x in xs: o[:len(x)] += x
    return o

def lowpass(x, k):
    return np.convolve(x, np.ones(k) / k, 'same')

if __name__ == '__main__':
    save('pueblo', song('city'))
    save('combate', song('trainer'))
    save('victoria', song('victory'))
    save('blip', sweep(1100, 1100, 0.03, 0.18, 'square', 0.25))
    save('alerta', np.concatenate([sweep(880, 880, 0.08, 0.25), sweep(1320, 1320, 0.16, 0.25)]))
    save('puerta', add(lowpass(noise(0.12, 0.5, 'band', 400), 8), sweep(180, 90, 0.12, 0.3, 'sine')))
    save('reto', np.concatenate([sweep(220, 440, 0.12, 0.3), sweep(440, 880, 0.12, 0.3), sweep(660, 660, 0.35, 0.3, 'square', 0.25)]))
    save('lanzar', add(lowpass(noise(0.3, 0.4, 'white', 0), 3) * np.linspace(0.2, 1, int(0.3 * SR)), sweep(300, 900, 0.3, 0.12, 'sine')))
    ap = np.zeros(int(0.5 * SR))
    for i, f in enumerate([880, 1100, 1320, 1760]): mix_into(ap, sweep(f, f, 0.18, 0.18, 'square', 0.25), i * 0.06)
    save('aparece', ap)
    save('zarpazo', add(noise(0.16, 0.6, 'high', 0) * 1.4, sweep(900, 300, 0.12, 0.12)))
    save('golpe', add(kick() * 1.6, lowpass(noise(0.12, 0.5, 'band', 600), 4)))
    save('burbuja', sweep(300, 1200, 0.09, 0.3, 'sine', curve=0.6))
    fz = lowpass(noise(0.6, 0.55, 'white', 0), 6) * (0.5 + 0.5 * np.sin(np.arange(int(0.6 * SR)) / SR * 60))
    save('fuego', add(fz, sweep(160, 60, 0.6, 0.2, 'tri')))
    save('esquivar', lowpass(noise(0.22, 0.35, 'white', 0), 2) * np.linspace(1, 0, int(0.22 * SR)))
    save('chorro', lowpass(noise(0.95, 0.45, 'white', 0), 5) * (0.7 + 0.3 * np.sin(np.arange(int(0.95 * SR)) / SR * 90)))
    save('caer', sweep(600, 120, 0.7, 0.28, 'square', 0.5, 0.8))
    print('listo sonido')
