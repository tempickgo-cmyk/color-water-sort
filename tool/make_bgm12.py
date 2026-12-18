"""배경음악 bgm.mp3 만들기 (12차: 클래식 피아노 독주)

곡: J. S. 바흐, 평균율 클라비어곡집 1권 1번 전주곡 다장조 BWV 846 (1722년 작곡).
300년 전 작품이라 저작권이 끝난 곡(퍼블릭 도메인)입니다.
누군가의 연주 녹음이나 샘플은 쓰지 않았고, 악보의 음을 이 스크립트가 피아노 소리로 직접 합성합니다.

- 빠르기: 4분음표 = 58 (원곡보다 느리고 차분하게), 16분음표 펼침화음
- 35마디 + 마지막 화음이 사라지는 1마디 = 36마디 (약 2분 29초)
- 마지막 세 마디(32~34)의 장식 음형은 반복 재생에 맞게 같은 펼침 음형으로 단순화했습니다.
- 끝의 다장조 화음 → 처음 다장조 화음으로 이음매 없이 이어집니다.

실행: python3 tool/make_bgm12.py  →  assets/sounds/bgm.mp3 (ffmpeg 필요)
"""

import os
import subprocess
import sys
import wave

import numpy as np

SR = 44100
BPM = 58
BEAT = 60.0 / BPM
BAR = 4 * BEAT
BARS = 36
L = int(round(BARS * BAR * SR))
rng = np.random.default_rng(12)

left = np.zeros(L + 12 * SR)
right = np.zeros(L + 12 * SR)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def add(sig, start_s, pan):
    """pan: -1 왼쪽 ~ 1 오른쪽"""
    if start_s < 0:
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


# ---------------- 악보 (마디마다: 낮은 음, 둘째 음, 위의 세 음) ----------------
_N = {'C': 0, 'C#': 1, 'D': 2, 'Eb': 3, 'E': 4, 'F': 5, 'F#': 6, 'G': 7, 'Ab': 8, 'A': 9, 'Bb': 10, 'B': 11}


def n(s):
    """음 이름(C4 = 가운데 도) → MIDI 번호"""
    return 12 * (int(s[-1]) + 1) + _N[s[:-1]]


PRELUDE = """
C4 E4 G4 C5 E5
C4 D4 A4 D5 F5
B3 D4 G4 D5 F5
C4 E4 G4 C5 E5
C4 E4 A4 E5 A5
C4 D4 F#4 A4 D5
B3 D4 G4 D5 G5
B3 C4 E4 G4 C5
A3 C4 E4 G4 C5
D3 A3 D4 F#4 C5
G3 B3 D4 G4 B4
G3 Bb3 E4 G4 C#5
F3 A3 D4 A4 D5
F3 Ab3 D4 F4 B4
E3 G3 C4 G4 C5
E3 F3 A3 C4 F4
D3 F3 A3 C4 F4
G2 D3 G3 B3 F4
C3 E3 G3 C4 E4
C3 G3 Bb3 C4 E4
F2 F3 A3 C4 E4
F#2 C3 A3 C4 Eb4
Ab2 F3 B3 C4 D4
G2 F3 G3 B3 D4
G2 E3 G3 C4 E4
G2 D3 G3 C4 F4
G2 D3 G3 B3 F4
G2 Eb3 A3 C4 F#4
G2 E3 G3 C4 G4
G2 D3 G3 C4 F4
G2 D3 G3 B3 F4
C2 C3 G3 Bb3 E4
C2 C3 F3 A3 F4
C2 B2 G3 D4 F4
"""
BARS_NOTES = [[n(x) for x in line.split()] for line in PRELUDE.strip().splitlines()]
assert len(BARS_NOTES) == 34


def soft_piano(m, v, hold):
    """여리게 치되 음색은 너무 먹먹하지 않게 (음색은 조금 센 터치로, 크기는 v로)"""
    vt = min(0.85, v + 0.22)
    return piano(m, vt, hold) * (v / vt)


def human(x=0.007):
    return rng.normal(0, x)


S16 = BEAT / 4
for b, (bass, tenor, u1, u2, u3) in enumerate(BARS_NOTES):
    t0 = b * BAR
    # 부드러운 셈여림: 처음은 여리게, 긴 딸림음 부분에서 조금 커졌다가 끝으로 갈수록 여리게
    shape = 0.80 + 0.20 * np.sin(np.pi * min(b, 30) / 30) ** 1.5
    if b >= 31:
        shape *= 0.92 - 0.05 * (b - 31)
    for half in range(2):
        h0 = t0 + half * BAR / 2
        fig = [bass, tenor, u1, u2, u3, u1, u2, u3]
        for j, m in enumerate(fig):
            st = h0 + j * S16 + human()
            # 낮은 두 음은 반 마디 내내, 위의 음들도 반 마디 끝까지 울림 (페달)
            hold = BAR / 2 - j * S16 + 0.06
            if j == 0:
                v = 0.40
            elif j == 1:
                v = 0.30
            else:
                v = 0.27 + (0.03 if j == 4 else 0.0)  # 맨 위 음을 살짝 노래하게
            v *= shape * (0.92 if half else 1.0) * rng.uniform(0.94, 1.04)
            pan = -0.35 if j < 2 else 0.05 + 0.08 * (j % 3)
            add(soft_piano(m, v, hold), st, pan)

# 35마디: 마지막 다장조 화음을 천천히 펼쳐 누르고, 36마디 동안 사라짐
t0 = 34 * BAR
for k, m in enumerate([n('C2'), n('C3'), n('G3'), n('C4'), n('E4'), n('G4')]):
    add(soft_piano(m, 0.30 - 0.015 * k, BAR * 1.7), t0 + k * 0.07 + human(), -0.3 + 0.12 * k)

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
spec *= 1 + 0.7 / (1 + (1300 / np.maximum(freqs, 1)) ** 2)  # 12차: 여린 피아노가 먹먹하지 않게 높은 소리를 살짝 살림
mix = np.fft.irfft(spec, L, axis=1)
mix = np.tanh(mix / np.max(np.abs(mix)) * 1.15) / np.tanh(1.15)
mix *= 0.72  # 12차: 피아노 독주는 조금 더 작게

out_dir = os.path.join(os.path.dirname(__file__), '..', 'assets', 'sounds')
wav_path = '/tmp/bgm12.wav'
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
