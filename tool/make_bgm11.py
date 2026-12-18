"""배경음악 bgm.mp3 만들기 (11차: 8차와 같은 곡, 잔향·활 소리·낮은 울림을 줄여 파도 같은 소리가 나지 않게 다듬음)

이 게임을 위해 새로 작곡한 곡입니다. 남의 녹음이나 악보를 쓰지 않았습니다.
피아노와 바이올린 소리도 샘플 없이 수식으로 직접 합성합니다.

- 조: F장조, 빠르기 66bpm, 4/4박자, 40마디 (약 2분 25초)
- 구성: A(피아노) → A'(바이올린이 선율) → B(피아노 선율, 바이올린 받침)
        → A''(피아노 선율, 바이올린 대선율) → C(마무리, 처음으로 이어짐)
- 끝에서 처음으로 이음매 없이 이어지도록, 곡 끝의 여운과 잔향을 곡 처음에 겹쳐 넣습니다.

실행: python3 tool/make_bgm8.py  →  assets/sounds/bgm.mp3 (ffmpeg 필요)
"""

import os
import subprocess
import sys
import wave

import numpy as np

SR = 44100
BPM = 66
BEAT = 60.0 / BPM
BAR = 4 * BEAT
BARS = 40
L = int(round(BARS * BAR * SR))
rng = np.random.default_rng(8)

left = np.zeros(L + 12 * SR)
right = np.zeros(L + 12 * SR)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def add(sig, start_s, pan):
    """pan: -1 왼쪽 ~ 1 오른쪽"""
    if start_s < 0:  # 곡 맨 앞보다 살짝 먼저 시작하는 음은 반복의 끝쪽에 놓음
        start_s += L / SR
    i = int(start_s * SR)
    n = len(sig)
    gl = np.cos((pan + 1) * np.pi / 4)
    gr = np.sin((pan + 1) * np.pi / 4)
    left[i:i + n] += sig * gl
    right[i:i + n] += sig * gr


# ---------------- 피아노 ----------------
def piano(m, vel, hold):
    """m: 음높이, vel: 0~1, hold: 건반(페달)을 누르고 있는 시간(초)"""
    f = hz(m)
    base_t = float(np.clip(3.2 * (261.6 / f) ** 0.65, 0.7, 9.0))
    ring = min(hold, base_t * 2.2)
    dur = ring + 0.45
    t = np.arange(int(dur * SR)) / SR
    out = np.zeros_like(t)
    b = 0.00035 if m > 60 else 0.0002
    nmax = int(min(12, 7500 // f))
    for n in range(1, nmax + 1):
        fn = f * n * np.sqrt(1 + b * n * n)
        amp = (1.0 / n ** 1.25) * np.exp(-(n - 1) * (1.05 - vel) * 0.55)
        tn = base_t / (1 + 0.45 * (n - 1))
        env = 0.55 * np.exp(-t / (tn * 0.22)) + 0.45 * np.exp(-t / tn)
        for det in (-0.7, 0.7):  # 두 줄이 아주 살짝 다르게 울림
            ph = rng.uniform(0, 2 * np.pi)
            out += 0.5 * amp * env * np.sin(2 * np.pi * fn * (1 + det / 1731.0) * t + ph)
    # 망치가 닿는 부드러운 소리
    k = int(0.012 * SR)
    click = rng.normal(0, 1, k) * np.exp(-np.arange(k) / (0.002 * SR))
    click = np.convolve(click, np.ones(9) / 9, mode='same')
    out[:k] += click * 0.02 * vel
    # 처음 4ms 부드럽게, 페달을 떼면 0.45초 동안 사라짐
    a = int(0.004 * SR)
    out[:a] *= np.linspace(0, 1, a)
    r0 = int(ring * SR)
    rel = len(out) - r0
    if rel > 0:
        out[r0:] *= np.exp(-np.arange(rel) / (0.11 * SR))
    return out * vel * 0.32


# ---------------- 바이올린 ----------------
def violin(m, length, vel=0.6):
    f0 = hz(m)
    dur = length + 0.6
    t = np.arange(int(dur * SR)) / SR
    vib_amt = np.clip((t - 0.35) / 0.6, 0, 1) * 0.0085  # 약 15센트
    drift = np.cumsum(rng.normal(0, 1, len(t))) / SR
    drift = (drift - np.linspace(drift[0], drift[-1], len(t))) * 0.002
    freq = f0 * (1 + vib_amt * np.sin(2 * np.pi * 5.3 * t) + drift)
    phase = 2 * np.pi * np.cumsum(freq) / SR
    out = np.zeros_like(t)
    for n in range(1, 22):
        fn = f0 * n
        if fn > 9000:
            break
        # 몸통 울림: 280Hz, 450Hz, 2.8kHz 근처가 살아나고 아주 높은 소리는 줄임
        body = (1.0 + 0.8 * np.exp(-((fn - 280) / 120) ** 2) + 0.5 * np.exp(-((fn - 450) / 150) ** 2)
                + 0.7 * np.exp(-((fn - 2800) / 900) ** 2)) * np.exp(-fn / 5200)
        out += (body / n) * np.sin(n * phase)
    # 활 소리 (아주 작게)
    noise = rng.normal(0, 1, len(t))
    noise = np.convolve(noise, np.ones(5) / 5, mode='same') - np.convolve(noise, np.ones(40) / 40, mode='same')
    out += noise * 0.003  # 11차: 활 소리를 거의 없앰 (쉬익 소리가 파도처럼 들리지 않게)
    env = np.ones_like(t)
    a = int(0.38 * SR)
    env[:a] = np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    r0 = int(length * SR)
    env[r0:] = np.exp(-np.arange(len(t) - r0) / (0.16 * SR))
    swell = 1 + 0.12 * np.sin(np.pi * np.clip(t / max(length, 0.1), 0, 1))
    return out * env * swell * vel * 0.085


# ---------------- 악보 ----------------
CH = {
    'F': (41, [48, 53, 57, 60]),
    'Am/E': (40, [45, 52, 57, 60]),
    'Dm': (38, [45, 50, 53, 57]),
    'Bb': (46, [50, 53, 58, 62]),
    'F/A': (45, [48, 53, 57, 60]),
    'Gm7': (43, [50, 53, 58, 62]),
    'Gm': (43, [50, 55, 58, 62]),
    'C': (36, [43, 48, 52, 55]),
    'C7': (36, [43, 46, 52, 55]),
    'Am': (45, [52, 57, 60, 64]),
    'Csus': (36, [43, 48, 53, 55]),
}

A_CH = ['F', 'Am/E', 'Dm', 'Bb', 'F/A', 'Gm7', 'C7', 'F']
B_CH = ['Dm', 'Bb', 'F', 'C', 'Dm', 'Gm', 'Bb', 'C']
C_CH = ['Bb', 'C', 'Am', 'Dm', 'Gm7', 'C', 'F', 'Csus']

A_MEL = [[(69, 1.5), (72, .5), (77, 2)], [(76, 1.5), (74, .5), (72, 2)], [(74, 1), (77, 1), (81, 1.5), (79, .5)],
         [(77, 3), (74, 1)], [(72, 1.5), (77, .5), (76, 1), (77, 1)], [(79, 1.5), (77, .5), (74, 1), (70, 1)],
         [(72, 1.5), (74, .5), (76, 1), (79, 1)], [(77, 4)]]
B_MEL = [[(69, 1), (74, 1), (77, 1), (76, 1)], [(74, 2), (72, 1), (70, 1)], [(69, 1.5), (70, .5), (72, 2)],
         [(67, 2), (72, 2)], [(77, 1), (76, 1), (74, 1), (69, 1)], [(70, 1.5), (74, .5), (79, 2)],
         [(77, 1), (74, 1), (70, 1), (74, 1)], [(79, 2), (76, 1), (72, 1)]]
C_MEL = [[(74, 2), (77, 2)], [(76, 2), (79, 2)], [(72, 1), (76, 1), (81, 2)], [(77, 3), (76, 1)],
         [(74, 2), (70, 2)], [(72, 1), (74, 1), (76, 2)], [(77, 2), (69, 2)], [(67, 2), (72, 2)]]
A_COUNTER = [[(72, 4)], [(69, 4)], [(69, 2), (72, 2)], [(74, 4)], [(72, 4)], [(70, 2), (74, 2)], [(72, 2), (70, 2)],
             [(69, 4)]]
B_PAD = [[(65, 4)], [(65, 4)], [(65, 4)], [(64, 4)], [(65, 4)], [(62, 4)], [(62, 4)], [(64, 4)]]
C_VLN = [None, None, None, None, [(70, 4)], [(72, 2), (70, 2)], [(69, 4)], [(67, 4)]]

SECTIONS = [
    # (화음, 피아노 선율, 바이올린, 왼손 세기, 선율을 바이올린이)
    (A_CH, A_MEL, None, 0.36, False),
    (A_CH, None, A_MEL, 0.33, True),
    (B_CH, B_MEL, B_PAD, 0.34, False),
    (A_CH, [[(m + 12, d) for m, d in bar] for bar in A_MEL[:7]] + [[(77, 4)]], A_COUNTER, 0.38, False),
    (C_CH, C_MEL, C_VLN, 0.32, False),
]


def human(x=0.008):
    return rng.normal(0, x)


bar_i = 0
for chords, mel, vln, lh, vln_lead in SECTIONS:
    for k in range(8):
        t0 = bar_i * BAR
        bass, up = CH[chords[k]]
        last_bar = bar_i == BARS - 1
        # 왼손: 8분음표 펼침화음, 페달은 마디 끝까지
        pattern = [bass, up[0], up[1], up[2], up[3], up[2], up[1], up[0]]
        for j, m in enumerate(pattern):
            st = t0 + j * BEAT / 2 + human()
            hold = BAR - j * BEAT / 2 + 0.05
            v = lh * (1.25 if j == 0 else (0.85 if j % 2 else 1.0)) * rng.uniform(0.92, 1.05)
            if last_bar:
                v *= 0.9
            add(piano(m, v, hold), st, -0.35 + 0.05 * j)
        # 바이올린이 선율을 맡는 부분은 피아노가 높은 화음을 살짝 얹음
        if vln_lead:
            for m in up[2:]:
                add(piano(m + 12, 0.22, BAR), t0 + 2 * BEAT + human(), 0.2)
        if mel:
            pos = 0.0
            for m, d in mel[k]:
                add(piano(m, rng.uniform(0.55, 0.64), d * BEAT + 0.15), t0 + pos * BEAT + human(0.01), 0.25)
                pos += d
        if vln and vln[k]:
            pos = 0.0
            for m, d in vln[k]:
                legato = 0.08 if vln_lead else 0.0
                add(violin(m, d * BEAT + legato, 0.75 if vln_lead else 0.5), t0 + pos * BEAT - 0.04, 0.4)
                pos += d
        bar_i += 1

# ---------------- 이음매 없이 반복 ----------------
# 곡 끝에서 넘친 여운을 처음에 겹침 (반복 재생할 때 끝 → 처음이 그대로 이어짐)
dry = np.stack([left, right])
looped = dry[:, :L].copy()
extra = dry.shape[1] - L
looped[:, :extra] += dry[:, L:L + extra]

# ---------------- 잔향 (원형 합성곱이라 반복 이음매에도 잔향이 이어짐) ----------------
ir_len = int(2.6 * SR)
tt = np.arange(ir_len) / SR
irs = []
for ch in range(2):
    noise = rng.normal(0, 1, ir_len)
    # 높은 소리가 먼저 사라지도록 두 단계로 부드럽게
    soft = np.convolve(noise, np.ones(24) / 24, mode='same')  # 11차: 잔향을 더 부드럽게
    ir = (0.12 * noise * np.exp(-tt / 0.2) + 0.88 * soft * np.exp(-tt / 0.5))
    pre = int(0.022 * SR)
    ir = np.concatenate([np.zeros(pre), ir])[:ir_len]
    irs.append(ir / np.sqrt(np.sum(ir ** 2)))
N = L
wet = np.stack([np.fft.irfft(np.fft.rfft(looped[c], N) * np.fft.rfft(irs[c], N), N) for c in range(2)])
mix = looped * 0.86 + wet * 0.24  # 11차: 웅웅 울리는 잔향을 줄임

# 낮은 웅웅거림 정리 (40Hz 아래)와 음량 맞추기
spec = np.fft.rfft(mix, axis=1)
freqs = np.fft.rfftfreq(L, 1 / SR)
spec *= (1 / (1 + (90 / np.maximum(freqs, 1)) ** 4))  # 11차: 낮은 울렁임(파도 같은 소리) 더 줄임
spec *= (1 / (1 + (freqs / 9000) ** 4))
mix = np.fft.irfft(spec, L, axis=1)
mix = np.tanh(mix / np.max(np.abs(mix)) * 1.15) / np.tanh(1.15)
mix *= 0.80

out_dir = os.path.join(os.path.dirname(__file__), '..', 'assets', 'sounds')
wav_path = '/tmp/bgm11.wav'
pcm = (mix.T * 32767).astype(np.int16)
with wave.open(wav_path, 'wb') as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes(pcm.tobytes())
mp3 = os.path.join(out_dir, 'bgm.mp3')
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav_path, '-codec:a', 'libmp3lame', '-b:a', '128k', mp3],
               check=True)
print(f'bgm.mp3: {L / SR:.1f}초, {os.path.getsize(mp3) // 1024}KB', file=sys.stderr)
