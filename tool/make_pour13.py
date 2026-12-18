# 13차: 11차와 같은 "조르륵" 물 따르는 소리. 붓기 속도를 한 단계씩 빠르게 바꿔서(12차의 '빠르게'가 기본)
# 느리게 1.6~3초, 보통 0.9~1.8초, 빠르게 0.57~1.14초 물줄기 길이에 맞춤
# 화이트노이즈 없이, 물속 기포들의 울림을 모아서 만듦.
#  1) 물줄기가 수면에 닿으며 생기는 잔 기포 (졸졸)
#  2) 일정하게 반복되는 굵은 기포 (조르륵의 '륵륵' 리듬, 초당 7~9번)
#  3) 병 안 공기 기둥의 울림: 물이 찰수록 공기 기둥이 짧아져 음이 점점 올라감
#  4) 처음 바닥에 닿는 '촤' 와 끝에 떨어지는 물방울 '똑, 똑'
# 실행: python3 tool/make_pour13.py 출력폴더   (wav를 만들고, mp3 변환은 ffmpeg로)
import os
import sys
import wave

import numpy as np

SR = 44100
out = sys.argv[1]


def save(name, x, peak=0.82):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    pcm = (x * 32767).astype(np.int16)
    with wave.open(os.path.join(out, name + '.wav'), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def one_pole_hp(x, fc):
    a = np.exp(-2 * np.pi * fc / SR)
    y = np.zeros_like(x)
    prev_x = prev_y = 0.0
    for i in range(len(x)):
        prev_y = a * (prev_y + x[i] - prev_x)
        prev_x = x[i]
        y[i] = prev_y
    return y


def smooth_lp(x, fc):
    a = np.exp(-2 * np.pi * fc / SR)
    y = np.zeros_like(x)
    s = 0.0
    for i in range(len(x)):
        s = a * s + (1 - a) * x[i]
        y[i] = s
    return y


def bubble(x, start, r_mm, amp, rise=0.15):
    """기포 하나 (Minnaert 공명): 반지름 r에서 울리고 떠오르며 음이 살짝 올라감"""
    f0 = 3260.0 / r_mm
    d = 0.13 * f0 + 0.0072 * f0 ** 1.5
    n = int(min(6.0 / d, 0.3) * SR)
    s = int(start * SR)
    if s >= len(x) or s < 0:
        return
    n = min(n, len(x) - s)
    t = np.arange(n) / SR
    f = f0 * (1 + rise * d * t)
    ph = 2 * np.pi * np.cumsum(f) / SR
    att = np.minimum(1, t / 0.0012)
    x[s:s + n] += amp * np.sin(ph) * np.exp(-d * t) * att


def cavity(x, fc_curve, q):
    """시간에 따라 중심음이 바뀌는 공명 (병 안 공기 기둥). 상태변수 필터"""
    y = np.zeros_like(x)
    low = band = 0.0
    for i in range(len(x)):
        f = 2 * np.sin(np.pi * fc_curve[i] / SR)
        high = x[i] - low - band / q
        band += f * high
        low += f * band
        y[i] = band
    return y


def pour(dur, seed):
    r = np.random.default_rng(seed)
    n = int(dur * SR)
    t = np.arange(n) / SR
    # 흐름 세기: 빠르게 열리고, 고르게 흐르다, 마지막 15% 동안 가늘어짐
    attack = np.clip(t / 0.12, 0, 1) ** 0.7
    tail_start = dur * 0.85
    release = np.clip((dur - 0.05 - t) / max(dur - 0.05 - tail_start, 0.05), 0, 1) ** 1.3
    flow = attack * release
    fill = np.clip(t / dur, 0, 1)  # 병이 차오르는 정도

    dry = np.zeros(n)
    # 1) 잔 기포 (졸졸): 흐름이 셀수록 촘촘
    tt = 0.02
    while tt < dur:
        fl = flow[min(int(tt * SR), n - 1)]
        rate = 30 + 520 * fl
        tt += r.exponential(1 / rate)
        if tt >= dur:
            break
        fl = flow[min(int(tt * SR), n - 1)]
        if fl < 0.04:
            continue
        rad = np.clip(r.lognormal(np.log(1.7), 0.35), 0.8, 4.0)
        dry_amp = fl * (0.18 + 0.10 * rad) * r.uniform(0.4, 1.0)
        bubble(dry, tt, rad, dry_amp)

    # 2) '륵륵' 리듬: 초당 7~9번 굵은 기포 무리. 박자가 살짝 흔들림
    glug = np.zeros(n)
    tt = 0.1
    rate_hz = r.uniform(7.2, 8.6)
    while tt < dur - 0.08:
        fl = flow[int(tt * SR)]
        if fl > 0.15:
            base_r = r.uniform(4.2, 6.5) * (1 - 0.25 * fill[int(tt * SR)])
            bubble(glug, tt, base_r, 0.9 * fl, rise=0.25)
            # 뒤따르는 작은 기포 두세 개 (조르륵의 잔떨림)
            for k in range(r.integers(1, 4)):
                bubble(glug, tt + 0.012 + 0.014 * k + r.uniform(0, 0.006), r.uniform(2.4, 3.6), 0.35 * fl)
        tt += (1 / rate_hz) * r.uniform(0.8, 1.2)

    # 3) 병 안 공기 기둥 울림: 물이 찰수록 높아짐 (약 420Hz → 1150Hz)
    fc = 420 * (1150 / 420) ** (fill ** 1.15)
    resonant = cavity(dry + glug, fc, q=7.0)

    x = 0.9 * dry + 0.6 * glug + 0.45 * resonant

    # 4) 처음 '촤' (바닥에 닿는 큰 기포 몇 개)
    for k in range(6):
        bubble(x, 0.03 + r.uniform(0, 0.06), r.uniform(3.0, 8.0), r.uniform(0.4, 0.9))
    # 끝에 떨어지는 물방울 둘 '똑, 똑'
    end = tail_start + (dur - tail_start) * 0.7
    if end < dur - 0.05:
        bubble(x, end, 2.2, 0.55, rise=0.6)
    if end + 0.11 < dur - 0.02:
        bubble(x, end + 0.11, 2.6, 0.35, rise=0.6)

    # 아주 낮은 울렁임은 빼고, 날카로운 고음은 부드럽게
    x = one_pole_hp(x, 140)
    x = smooth_lp(x, 6500)
    fade = np.minimum(1, t / 0.01) * np.minimum(1, (dur - t) / 0.04)
    x = x * fade
    # 부드러운 눌러 담기: 첫 '촤'만 튀지 않고 흐르는 소리가 또렷하게
    x = x / (np.percentile(np.abs(x), 99.5) + 1e-9)
    return np.tanh(x * 0.9)


if __name__ == '__main__':
    groups = {
        'pour': [0.9, 1.2, 1.5, 1.8],
        'pour_slow': [1.575, 2.05, 2.525, 3.0],
        'pour_fast': [0.57, 0.76, 0.95, 1.14],
    }
    for gi, (prefix, durs) in enumerate(groups.items()):
        for i, d in enumerate(durs):
            name = prefix if (prefix == 'pour' and i == 0) else (f'{prefix}{i + 1}' if prefix != 'pour' else f'pour{i + 1}')
            save(name, pour(d, 1100 + gi * 10 + i))
            print(name, d, file=sys.stderr)
