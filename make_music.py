"""Synthesises the Zombie Rush music and sound effects with numpy/scipy (no samples needed).
Run:  python3 tools/make_music.py   ->  writes audio/music_menu.wav, music_run.wav, music_chase.wav and all sfx
Edit the chord lists / BPM / patterns below to change the tunes."""
import numpy as np, wave, os
from scipy.signal import lfilter, butter

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'audio')
rng = np.random.default_rng(11)
_butter = {}

def n_of(sec): return int(round(sec * SR))
def mtof(m): return 440.0 * 2 ** ((m - 69) / 12.0)

def lowpass(x, fc, order=2):
    key = ('lp', fc, order)
    if key not in _butter: _butter[key] = butter(order, min(fc, SR * 0.45) / (SR / 2), 'low')
    b, a = _butter[key]; return lfilter(b, a, x)

def highpass(x, fc, order=2):
    key = ('hp', fc, order)
    if key not in _butter: _butter[key] = butter(order, fc / (SR / 2), 'high')
    b, a = _butter[key]; return lfilter(b, a, x)

def bandpass(x, lo, hi):
    key = ('bp', lo, hi)
    if key not in _butter: _butter[key] = butter(2, [lo / (SR / 2), hi / (SR / 2)], 'band')
    b, a = _butter[key]; return lfilter(b, a, x)

def osc(kind, f, n, detune=0.0, phase=0.0):
    t = np.arange(n) / SR
    ph = (f * (1.0 + detune) * t + phase) % 1.0
    if kind == 'saw': return 2 * ph - 1
    if kind == 'sq': return np.where(ph < 0.5, 1.0, -1.0)
    if kind == 'pulse': return np.where(ph < 0.25, 1.0, -1.0)
    if kind == 'tri': return 4 * np.abs(ph - 0.5) - 1
    return np.sin(2 * np.pi * ph)

def adsr(dur, a, d, s, r):
    n = n_of(dur + r); idx = np.arange(n)
    na, nd, nr, nt = max(1, n_of(a)), max(1, n_of(d)), max(1, n_of(r)), n_of(dur)
    e = np.where(idx < na, idx / na, 1.0 - (1.0 - s) * np.clip((idx - na) / nd, 0, 1))
    return e * np.where(idx >= nt, np.clip(1.0 - (idx - nt) / nr, 0, 1), 1.0)

def tone(kind, f, dur, vol, a=0.004, d=0.1, s=0.7, r=0.06, det=0.0, lp=None):
    e = adsr(dur, a, d, s, r); n = len(e)
    x = osc(kind, f, n)
    if det: x = (x + osc(kind, f, n, det) + osc(kind, f, n, -det)) / 3.0
    x = x * e * vol
    return lowpass(x, lp) if lp else x

def kick(vol=1.0):
    t = np.arange(n_of(0.28)) / SR
    f = 140 * np.exp(-t * 28) + 48
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 11) * vol

def snare(vol=0.7):
    t = np.arange(n_of(0.22)) / SR
    return (rng.normal(0, 1, len(t)) * np.exp(-t * 20) * 0.7 + np.sin(2 * np.pi * 195 * t) * np.exp(-t * 28)) * vol

def hat(vol=0.2, open_=False):
    t = np.arange(n_of(0.22 if open_ else 0.045)) / SR
    return highpass(rng.normal(0, 1, len(t)), 6000) * np.exp(-t * (14 if open_ else 90)) * vol

def tom(f0=95, vol=0.8):
    t = np.arange(n_of(0.3)) / SR
    f = f0 * (1 + 0.8 * np.exp(-t * 22))
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9) * vol

def riser(dur, vol=0.3):
    n = n_of(dur); t = np.arange(n) / SR
    x = highpass(rng.normal(0, 1, n), 1500)
    return x * (t / dur) ** 2 * vol

def mixn(*arrs):
    n = max(len(a) for a in arrs); out = np.zeros(n)
    for a in arrs: out[:len(a)] += a
    return out

def put(buf, x, at):
    i = n_of(at); n = len(buf)
    if i >= n: i %= n
    j = min(n, i + len(x)); buf[i:j] += x[:j - i]
    over = i + len(x) - n
    if over > 0: buf[:over] += x[len(x) - over:]     # wrap the tail so the loop is seamless

def comb(x, delay, g):
    D = n_of(delay); y = x.copy()
    for k in range(D, len(y), D):
        seg = y[k:k + D]; seg += g * y[k - D:k - D + len(seg)]
    return y

def reverb(x, mix=0.25):
    wet = (comb(x, 0.0297, 0.78) + comb(x, 0.0371, 0.76) + comb(x, 0.0411, 0.74) + comb(x, 0.0437, 0.72)) / 4.0
    return x + mix * lowpass(wet, 4500)

def echo(x, delay, g, taps=3):
    y = x.copy(); D = n_of(delay)
    for k in range(1, taps + 1):
        y[k * D:] += x[:len(x) - k * D] * (g ** k)
    return y

def master(x, peak=0.9):
    x = np.tanh(x * 1.1); x = x / max(1e-9, np.abs(x).max()) * peak
    return x

def save(name, x):
    pcm = (np.clip(x, -1, 1) * 32000).astype('<i2')
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
    print(name, round(len(x) / SR, 1), 's')


# ---------------------------------------------------------------- horror building blocks
VOWELS = {'a': (700, 1100, 2600), 'o': (450, 800, 2500), 'u': (320, 800, 2400), 'e': (500, 1800, 2500)}

def voice(fcurve, vowel='a', breath=0.25, drive=1.0):
    """Throat-like sound: sawtooth with a pitch curve pushed through vowel formants."""
    n = len(fcurve)
    src = 2 * ((np.cumsum(fcurve) / SR) % 1.0) - 1 + breath * rng.normal(0, 1, n)
    F = VOWELS[vowel]
    out = bandpass(src, F[0] * 0.85, F[0] * 1.15) + 0.7 * bandpass(src, F[1] * 0.85, F[1] * 1.15) + 0.3 * bandpass(src, F[2] * 0.85, F[2] * 1.15)
    out = out / max(1e-9, np.abs(out).max())
    return np.tanh(out * drive * 2.0) if drive > 1.0 else out

def choir(midi_notes, dur, vol, vowel='u', a=1.2, r=1.5):
    n = n_of(dur + r); t = np.arange(n) / SR; out = np.zeros(n)
    for k, m in enumerate(midi_notes):
        f = mtof(m) * (1 + 0.006 * np.sin(2 * np.pi * (5.2 + 0.3 * k) * t + k))
        out += voice(f, vowel, breath=0.15)
    return out / max(1, len(midi_notes)) * adsr(dur, a, 0.5, 0.9, r) * vol

def bell(f, vol=0.1, dur=0.9):
    """Cold, inharmonic bell."""
    out = np.zeros(n_of(dur + 0.4))
    for ratio, g, dec in ((1.0, 1.0, 1.0), (2.76, 0.6, 0.7), (5.40, 0.35, 0.5), (8.93, 0.2, 0.35)):
        tn = tone('sin', f * ratio, dur * dec, vol * g, a=0.002, d=dur * dec, s=0.0, r=0.3)
        out[:len(tn)] += tn
    return out

def whisper(dur, vol=0.1):
    n = n_of(dur); t = np.arange(n) / SR
    x = bandpass(rng.normal(0, 1, n), 2200, 6000) * (0.5 + 0.5 * np.sin(2 * np.pi * 6 * t))
    return x * np.sin(np.pi * t / dur) ** 2 * vol

def scrape(dur, vol=0.12):
    n = n_of(dur); t = np.arange(n) / SR
    x = bandpass(rng.normal(0, 1, n), 900, 2600) * (0.55 + 0.45 * np.sin(2 * np.pi * (30 + 70 * t / dur) * t))
    return x * np.sin(np.pi * t / dur) * vol

def heartbeat(vol=0.5):
    out = np.zeros(n_of(0.55))
    put(out, kick(vol), 0.0); put(out, kick(vol * 0.7), 0.2)
    return lowpass(out, 220)

def sweep_up(f0, f1, dur, vol=0.2):
    n = n_of(dur); t = np.arange(n) / SR
    f = f0 * (f1 / f0) ** (t / dur)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * (t / dur) ** 1.5 * vol

def screech(f0, f1, dur, vol=0.07, rate=7.0):
    n = n_of(dur); t = np.arange(n) / SR
    f = f0 + (f1 - f0) * (0.5 + 0.5 * np.sin(2 * np.pi * rate * t / 3)) + 18 * np.sin(2 * np.pi * 6 * t)
    x = 2 * ((np.cumsum(f) / SR) % 1.0) - 1
    x = bandpass(x, 1400, 4200) * (0.6 + 0.4 * np.sin(2 * np.pi * 9 * t))
    return x * np.sin(np.pi * t / dur) ** 0.7 * vol

def dist(x, drive=3.0): return np.tanh(x * drive) / np.tanh(drive)

# ---------------------------------------------------------------- MENU: dread ambient (70 BPM, D minor / tritone)
def menu_track():
    beat = 60 / 70; bar = beat * 4; bars = 8
    buf = np.zeros(n_of(bar * bars))
    put(buf, tone('saw', mtof(26), bar * bars, 0.17, a=1.0, d=1.0, s=1.0, r=0.5, lp=170), 0)      # D1 drone
    put(buf, tone('saw', mtof(27), bar * bars, 0.11, a=2.0, d=1.0, s=1.0, r=0.5, lp=150), 0)      # Eb1 - grinds against it
    put(buf, tone('sin', mtof(14), bar * bars, 0.30, a=1.0, d=1.0, s=1.0, r=0.5), 0)              # sub rumble
    chords = [(50, [0, 3, 6, 10]), (46, [0, 1, 7]), (43, [0, 3, 6]), (45, [0, 1, 4, 10])]          # Dm7b5, clustered Bb, Gdim, A7b9
    for ci, (root, iv) in enumerate(chords):
        t0 = ci * 2 * bar
        for k in iv:
            put(buf, tone('saw', mtof(root + k + 12), 2 * bar, 0.055, a=1.6, d=0.6, s=0.9, r=1.8, det=0.006, lp=800), t0)
        put(buf, choir([root + 12, root + iv[1] + 12, root + iv[-1] + 24], 2 * bar, 0.20, vowel='u' if ci % 2 == 0 else 'o'), t0)
    for b in range(1, bars):
        root, iv = chords[(b // 2) % 4]
        for s in range(4):
            if rng.random() < 0.35: continue
            note = root + iv[int(rng.integers(len(iv)))] + 24
            put(buf, bell(mtof(note), 0.075), b * bar + s * beat + 0.02)
    for b in range(bars):                                   # slow, uneven heartbeat
        put(buf, heartbeat(0.55), b * bar); put(buf, heartbeat(0.35), b * bar + 2 * beat + 0.12)
    put(buf, whisper(2.2, 0.11), bar * 1.2); put(buf, whisper(1.8, 0.09), bar * 4.6)
    put(buf, scrape(3.0, 0.14), bar * 2.6); put(buf, scrape(2.4, 0.11), bar * 6.2)
    put(buf, sweep_up(55, 440, bar * 2, 0.16), bar * 6)      # dread swell into the loop
    put(buf, voice(np.full(n_of(2.4), 110.0) * (1 + 0.02 * np.sin(np.arange(n_of(2.4)) / SR * 9)), 'o', 0.4) * np.hanning(n_of(2.4)) * 0.15, bar * 3.4)   # distant moan
    return master(reverb(buf, 0.55), 0.85)

# ---------------------------------------------------------------- RUN: dark and driving (144 BPM, A phrygian)
def run_track():
    bpm = 144; beat = 60 / bpm; bar = beat * 4; bars = 16; s16 = beat / 4
    buf = np.zeros(n_of(bar * bars)); lead = np.zeros_like(buf)
    prog = [(33, [57, 60, 64]), (34, [58, 62, 65]), (33, [57, 60, 64]), (31, [55, 58, 62])]    # Am  Bb  Am  Gm  (the Bb is the horror chord)
    mel = {0: [(81, 0, 1), (80, 1, .5), (81, 1.5, .5), (76, 2, 1), (77, 3, 1)],
           1: [(82, 0, 1), (81, 1, .5), (82, 1.5, .5), (77, 2, 1), (78, 3, 1)],
           2: [(81, 0, 1), (84, 1, .5), (83, 1.5, .5), (81, 2, 1), (76, 3, 1)],
           3: [(79, 0, 1.5), (78, 1.5, .5), (79, 2, 1), (74, 3, 1)]}
    for b in range(bars):
        root, chord = prog[b % 4]; t0 = b * bar
        for e in range(8):                               # grinding, distorted bass
            r = root + (12 if e in (2, 5) else (1 if e == 7 else 0))
            x = tone('saw', mtof(r), beat / 2 * 0.9, 0.5, a=0.003, d=0.08, s=0.7, r=0.03, lp=900)
            put(buf, dist(x, 2.5) * 0.45, t0 + e * beat / 2)
        put(buf, tone('saw', mtof(root + 12 + 12), beat * 0.3, 0.16, a=0.002, d=0.08, s=0.2, r=0.1, det=0.01, lp=2400), t0)     # brass-like stab on the downbeat
        put(buf, tone('saw', mtof(root + 12 + 13), beat * 0.3, 0.11, a=0.002, d=0.08, s=0.2, r=0.1, det=0.01, lp=2400), t0)    # + minor second = dissonance
        if b >= 2:
            for s in range(16):
                note = chord[[0, 1, 2, 1][s % 4]] + (12 if (s // 4) % 2 else 0)
                put(lead, tone('pulse', mtof(note), s16 * 0.8, 0.085, a=0.002, d=0.05, s=0.4, r=0.02), t0 + s * s16)
        if b % 4 == 0: put(buf, choir([root + 24, root + 25 + 12], bar * 4, 0.16, vowel='o', a=1.0, r=1.0), t0)
        if b >= 8:
            for (m, st, du) in mel[b % 4]:
                x = tone('sq', mtof(m - 12), du * beat * 0.92, 0.13, a=0.012, d=0.1, s=0.7, r=0.05, lp=2600)
                put(lead, x, t0 + st * beat); put(lead, x * 0.35, t0 + st * beat + 0.012)
        for q in range(4):                               # heavy drums
            put(buf, kick(1.0), t0 + q * beat)
            if q in (1, 3): put(buf, snare(0.7), t0 + q * beat)
        for e in range(8): put(buf, hat(0.14), t0 + e * beat / 2)
        put(buf, hat(0.16, True), t0 + 3.5 * beat)
        put(buf, tom(70, 0.5), t0 + 1.5 * beat); put(buf, tom(55, 0.45), t0 + 3.25 * beat)
        if b % 4 == 3:
            for s in range(8, 16): put(buf, snare(0.25 + 0.05 * (s - 8)), t0 + s * s16)
            put(buf, riser(beat * 2, 0.25), t0 + beat * 2); put(buf, sweep_up(80, 700, beat * 2, 0.14), t0 + beat * 2)
        if b % 8 == 6: put(buf, whisper(bar * 1.5, 0.12), t0)
    lead = echo(lead, s16 * 3, 0.38); lead = reverb(lead, 0.2)
    return master(buf + lead, 0.9)

# ---------------------------------------------------------------- CHASE: terror (180 BPM, E phrygian + tritone)
def chase_track():
    bpm = 180; beat = 60 / bpm; bar = beat * 4; bars = 16; s16 = beat / 4
    buf = np.zeros(n_of(bar * bars)); lead = np.zeros_like(buf)
    offs = [0, 0, 1, 1, 0, 0, 6, 1] * 2
    pat = [76, 77, 76, 72, 76, 77, 79, 77, 76, 72, 71, 72, 76, 77, 76, 72]
    put(buf, tone('saw', mtof(28), bar * bars, 0.16, a=0.5, d=1.0, s=1.0, r=0.2, lp=140), 0)
    put(buf, tone('saw', mtof(29), bar * bars, 0.09, a=0.5, d=1.0, s=1.0, r=0.2, lp=140), 0)
    for b in range(bars):
        o = offs[b]; t0 = b * bar; root = 40 + o
        cutoff = 450 + 160 * (b % 4)
        for s in range(16):                                 # relentless distorted bass
            r = root + (12 if s in (6, 14) else (6 if s == 11 else 0))
            x = tone('saw', mtof(r), s16 * 0.85, 0.5, a=0.002, d=0.04, s=0.6, r=0.02, lp=cutoff + 400)
            put(buf, dist(x, 3.5) * 0.4, t0 + s * s16)
        for s in range(16):
            put(lead, tone('pulse', mtof(pat[s] + o), s16 * 0.7, 0.085, a=0.002, d=0.03, s=0.6, r=0.015), t0 + s * s16)
        for beat_idx in (1, 3):
            at = t0 + (beat_idx + 0.5) * beat
            for k in (12, 13, 18):
                put(lead, tone('saw', mtof(root + 12 + k), beat * 0.22, 0.055, a=0.003, d=0.05, s=0.5, r=0.04, lp=3200), at)
        if b % 4 in (1, 3): put(lead, screech(1320 + 20 * o, 1396 + 20 * o, bar * 0.95, 0.07), t0)        # shrieking strings
        if b % 8 == 0: put(lead, voice(np.linspace(190, 120, n_of(bar * 1.4)), 'a', 0.45, 2.0) * np.hanning(n_of(bar * 1.4)) * 0.13, t0)   # snarl
        for s in range(16):
            if s in (0, 3, 6, 8, 11, 14): put(buf, kick(1.0), t0 + s * s16)
            if s in (4, 12): put(buf, snare(0.75), t0 + s * s16)
            put(buf, hat(0.12 if s % 2 else 0.17), t0 + s * s16)
        put(buf, tom(90, 0.7), t0 + 2 * s16); put(buf, tom(70, 0.7), t0 + 9 * s16 + s16 / 2); put(buf, tom(55, 0.6), t0 + 13 * s16)
        for hb in range(4): put(buf, heartbeat(0.4), t0 + hb * beat)             # racing heart
        if b % 4 == 3:
            for s in range(8, 16): put(buf, snare(0.22 + 0.06 * (s - 8)), t0 + s * s16)
            put(buf, riser(beat * 2, 0.26), t0 + beat * 2); put(buf, sweep_up(100, 1800, beat * 2, 0.15), t0 + beat * 2)
    lead = reverb(echo(lead, s16 * 2, 0.32), 0.14)
    return master(buf + lead, 0.92)

# ---------------------------------------------------------------- sound effects
def sfx_hit():
    n = n_of(0.6); t = np.arange(n) / SR
    boom = np.sin(2 * np.pi * np.cumsum(120 * np.exp(-t * 9) + 32) / SR) * np.exp(-t * 7)
    crunch = bandpass(rng.normal(0, 1, n), 500, 3500) * np.exp(-t * 28) * (rng.random(n) > 0.35)
    thud = lowpass(rng.normal(0, 1, n), 400) * np.exp(-t * 14)
    return master(reverb(dist(boom * 1.2 + crunch * 0.5 + thud * 0.6, 1.8), 0.25), 0.95)

def sfx_growl():
    n = n_of(1.15); t = np.arange(n) / SR
    f = 82 - 28 * (t / 1.15) + 7 * np.sin(2 * np.pi * 31 * t)
    low = 2 * ((np.cumsum(f) / SR) % 1.0) - 1
    low = lowpass(low * (0.6 + 0.4 * np.sin(2 * np.pi * 43 * t)), 600)
    vox = voice(np.linspace(150, 90, n) * (1 + 0.04 * np.sin(2 * np.pi * 28 * t)), 'a', 0.6, 2.5)
    env = np.clip(t / 0.05, 0, 1) * np.exp(-(t / 1.15) ** 2 * 2.0)
    return master(reverb(dist((low * 0.9 + vox * 0.8) * env, 2.2), 0.2), 0.9)

def sfx_moan():
    n = n_of(1.8); t = np.arange(n) / SR
    f = 150 - 55 * (t / 1.8) ** 0.8 + 5 * np.sin(2 * np.pi * 5.5 * t)
    x = voice(f, 'o', 0.4) * np.sin(np.pi * t / 1.8) ** 1.5
    return master(reverb(x, 0.35), 0.55)

def sfx_scream():
    n = n_of(0.9); t = np.arange(n) / SR
    f = 620 + 900 * (t / 0.9) ** 0.7 + 25 * np.sin(2 * np.pi * 8 * t)
    x = voice(f, 'a', 0.5, 3.0) * np.clip(t / 0.03, 0, 1) * np.exp(-t * 2.2)
    return x

def sfx_gameover():
    n = n_of(2.4)
    out = np.zeros(n)
    put(out, kick(1.2), 0.0); put(out, tom(45, 0.9), 0.05)
    for m, v in ((52, 0.2), (53, 0.16), (58, 0.14)):          # E, F, Bb cluster
        put(out, tone('saw', mtof(m), 1.5, v, a=0.01, d=0.6, s=0.4, r=0.8, det=0.01, lp=1600), 0.04)
    sc = sfx_scream(); put(out, sc * 0.55, 0.12)
    put(out, sweep_up(900, 60, 1.4, 0.0), 0)                   # (placeholder keeps length stable)
    return master(reverb(out, 0.4), 0.95)

def sfx_box():
    n = n_of(1.0); t = np.arange(n) / SR
    f = 380 + 140 * np.sin(2 * np.pi * 3.0 * t) + 200 * t
    creak = bandpass(2 * ((np.cumsum(f) / SR) % 1.0) - 1, 700, 2600) * (0.6 + 0.4 * np.sin(2 * np.pi * 23 * t)) * np.sin(np.pi * np.clip(t / 0.7, 0, 1))
    thunk = np.zeros(n); put(thunk, kick(0.7), 0.62)
    sting = np.zeros(n); put(sting, bell(mtof(88), 0.12, 0.5), 0.66); put(sting, bell(mtof(89), 0.10, 0.5), 0.66)
    return master(reverb(creak * 0.5 + thunk + sting, 0.3), 0.9)

def sfx_coin():
    out = np.zeros(n_of(0.6)); put(out, tone('sin', 1319, 0.1, 0.4, a=0.001, d=0.09, s=0.0, r=0.05), 0.0)
    put(out, bell(1976, 0.28, 0.3), 0.07)
    return master(reverb(out, 0.2), 0.8)

def sfx_jump():
    n = n_of(0.28); t = np.arange(n) / SR
    x = bandpass(rng.normal(0, 1, n), 300 + 1500 * t / 0.28, 900 + 3000 * t / 0.28) if False else lowpass(rng.normal(0, 1, n), 1800) * np.sin(np.pi * t / 0.28)
    thump = np.sin(2 * np.pi * 70 * t) * np.exp(-t * 25)
    return master(x * 0.5 + thump * 0.8, 0.7)

def sfx_power():
    n = n_of(0.8); t = np.arange(n) / SR; out = np.zeros(n)
    for k, f in enumerate((440, 466.2, 659.3, 880)):
        out += np.sin(2 * np.pi * f * (1 + 0.15 * t) * t) * (0.6 + 0.4 * np.sin(2 * np.pi * (6 + k) * t))
    out *= np.sin(np.pi * t / 0.8) ** 0.8
    return master(reverb(out + whisper(0.7, 0.15)[:n] if len(whisper(0.7, 0.15)) >= n else out, 0.35), 0.7)

def sfx_click():
    n = n_of(0.09); t = np.arange(n) / SR
    return master(np.sin(2 * np.pi * 170 * t) * np.exp(-t * 55) + rng.normal(0, 0.15, n) * np.exp(-t * 90), 0.7)

def sfx_buy():
    out = np.zeros(n_of(0.7)); put(out, bell(mtof(76), 0.25, 0.4), 0.0); put(out, bell(mtof(83), 0.22, 0.4), 0.09)
    return master(reverb(out, 0.3), 0.75)

def sfx_heartbeat():
    return master(heartbeat(0.9), 0.9)

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    save('music_menu', menu_track())
    save('music_run', run_track())
    save('music_chase', chase_track())
    for name, fn in (('hit', sfx_hit), ('growl', sfx_growl), ('moan', sfx_moan), ('gameover', sfx_gameover), ('box', sfx_box), ('coin', sfx_coin),
                     ('jump', sfx_jump), ('power', sfx_power), ('click', sfx_click), ('buy', sfx_buy), ('heartbeat', sfx_heartbeat)):
        save(name, fn())
