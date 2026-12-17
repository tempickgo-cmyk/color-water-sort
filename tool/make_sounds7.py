# 7차: 진짜 물소리 (기포 공명 모델) + 물방울 + 첨벙 + 얼음 깨짐
# 물소리는 "물속에서 터지는 작은 기포들의 울림"을 합쳐 만듦 (화이트노이즈 쉬익 소리 없이)
import sys, wave, numpy as np, os
SR = 44100
out = sys.argv[1]
rng = np.random.default_rng(77)

def save(name, x, peak=0.85):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    pcm = (x * 32767).astype(np.int16)
    with wave.open(os.path.join(out, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())

def biquad(x, b, a):
    y = np.zeros_like(x); x1 = x2 = y1 = y2 = 0.0
    b0, b1, b2 = b; a1, a2 = a
    for i in range(len(x)):
        xi = x[i]
        yi = b0*xi + b1*x1 + b2*x2 - a1*y1 - a2*y2
        x2, x1, y2, y1 = x1, xi, y1, yi
        y[i] = yi
    return y

def lowpass(x, fc, q=0.707):
    w = 2*np.pi*fc/SR; al = np.sin(w)/(2*q); c = np.cos(w); a0 = 1+al
    return biquad(x, ((1-c)/2/a0, (1-c)/a0, (1-c)/2/a0), (-2*c/a0, (1-al)/a0))

def highpass(x, fc, q=0.707):
    w = 2*np.pi*fc/SR; al = np.sin(w)/(2*q); c = np.cos(w); a0 = 1+al
    return biquad(x, ((1+c)/2/a0, -(1+c)/a0, (1+c)/2/a0), (-2*c/a0, (1-al)/a0))

def bubble(x, start, r_mm, amp, xi=0.12):
    """기포 하나: 반지름 r(mm)에서 울리고 위로 올라가며 음이 살짝 올라감"""
    f0 = 3000.0 / r_mm
    d = 0.13*f0 + 0.0072*f0**1.5
    n = int(min(5.0/d, 0.25) * SR)
    s = int(start*SR)
    if s >= len(x): return
    n = min(n, len(x)-s)
    t = np.arange(n)/SR
    f = f0*(1 + xi*d*t)
    ph = 2*np.pi*np.cumsum(f)/SR
    att = np.minimum(1, t/0.0015)
    x[s:s+n] += amp*np.sin(ph)*np.exp(-d*t)*att

def pour(dur, seed):
    r = np.random.default_rng(seed)
    n = int(dur*SR); x = np.zeros(n); t = np.arange(n)/SR
    # 흐름 세기: 천천히 시작해서 고르게 흐르다 부드럽게 끝남 (게임의 붓기 곡선과 같음)
    u = np.clip((t - 0.04)/(dur - 0.12), 0, 1)
    flow = np.sin(np.pi*u)**0.6
    # 작은 기포 (졸졸)
    tt = 0.0
    while tt < dur:
        k = int(tt*SR); fl = flow[min(k, n-1)]
        rate = 40 + 260*fl
        tt += r.exponential(1/rate)
        if tt >= dur: break
        fl = flow[min(int(tt*SR), n-1)]
        if fl < 0.05: continue
        rad = np.clip(r.lognormal(np.log(2.2), 0.4), 1.0, 6.0)
        bubble(x, tt, rad, fl*(0.25 + 0.12*rad)*r.uniform(0.5, 1.0))
    # 꿀렁 (큰 기포, 일정하지 않은 박자)
    tt = 0.08
    while tt < dur - 0.1:
        fl = flow[int(tt*SR)]
        bubble(x, tt, r.uniform(5.5, 9), 0.75*fl, xi=0.25)
        tt += r.uniform(0.11, 0.2)
    # 물이 차오르며 울림이 높아지는 낮은 물결음 (아주 작게)
    nz = r.standard_normal(n)
    bed = lowpass(nz, 900)
    fill = 0.5 + 0.5*t/dur
    res = np.sin(2*np.pi*np.cumsum(260 + 340*fill)/SR)
    x += bed*0.05*flow + res*0.03*flow*(0.6 + 0.4*np.sin(2*np.pi*7*t))
    x = lowpass(highpass(x, 120), 4200)
    fade = np.minimum(1, t/0.03)*np.minimum(1, (dur - t)/0.08)
    return x*fade

# 10차: 속도 단계를 하나씩 내림. 보통 = 9차의 느리게 길이
durs = {'pour': 1.575, 'pour2': 2.05, 'pour3': 2.525, 'pour4': 3.0}
for i, (name, d) in enumerate(durs.items()):
    save(name, pour(d, 700 + i), 0.8)

# drip: 물방울 '똑' (물줄기가 끊길 때)
n = int(SR*0.22); x = np.zeros(n)
bubble(x, 0.0, 2.4, 1.0, xi=0.9)
bubble(x, 0.05, 3.4, 0.35, xi=0.5)
save('drip', lowpass(x, 5000), 0.7)

# select2: 병 고르기 '똑' (같은 물방울 톤, 더 짧고 작게)
n = int(SR*0.14); x = np.zeros(n)
bubble(x, 0.0, 2.0, 1.0, xi=0.7)
save('select2', lowpass(x, 5000), 0.6)

# splash: 물이 다 옮겨진 뒤 '찰랑' (기포 몇 개 + 낮은 출렁임)
n = int(SR*0.4); x = np.zeros(n)
for k in range(9):
    bubble(x, rng.uniform(0, 0.12), rng.uniform(1.8, 5.5), rng.uniform(0.4, 1.0))
bubble(x, 0.02, 9.0, 0.9, xi=0.2)
tt = np.arange(n)/SR
x += lowpass(rng.standard_normal(n), 700)*0.06*np.exp(-tt/0.08)
save('splash', lowpass(highpass(x, 120), 4500), 0.7)

# ice: 얼음이 녹으며 '쨍그랑' (높은 금 가는 소리 + 녹는 물방울)
n = int(SR*0.7); x = np.zeros(n); tt = np.arange(n)/SR
for k in range(14):
    s0 = int(SR*rng.uniform(0, 0.12)); m = n - s0; t2 = np.arange(m)/SR
    fr = rng.uniform(2800, 6500)
    x[s0:] += rng.uniform(0.3, 1.0)*np.sin(2*np.pi*fr*t2)*np.exp(-t2/rng.uniform(0.02, 0.09))
crack = highpass(rng.standard_normal(n), 2500)*np.exp(-tt/0.015)
x += crack*0.6
for k in range(4):
    bubble(x, 0.25 + 0.08*k, rng.uniform(2, 3.5), 0.5, xi=0.8)
save('ice', lowpass(x, 9000), 0.75)

# boss: 보스 등장 '둥-둥' (낮은 북 + 울림)
n = int(SR*1.1); x = np.zeros(n)
for st, fr in [(0.0, 70), (0.28, 70), (0.56, 55)]:
    s0 = int(SR*st); m = n - s0; t2 = np.arange(m)/SR
    f = fr*(1 + 0.8*np.exp(-t2/0.03))
    x[s0:] += np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t2/0.25)
    x[s0:] += 0.3*lowpass(rng.standard_normal(m), 300)*np.exp(-t2/0.04)
t2 = np.arange(n)/SR
x += 0.18*np.sin(2*np.pi*110*t2)*np.minimum(1, t2/0.3)*np.exp(-t2/0.5)
save('boss', lowpass(x, 2000), 0.85)

# mission: 미션 완료 '띵동' 
n = int(SR*0.6); x = np.zeros(n)
for st, fr in [(0, 1318.5), (0.12, 1760.0)]:
    s0 = int(SR*st); m = n - s0; t2 = np.arange(m)/SR
    x[s0:] += (np.sin(2*np.pi*fr*t2) + 0.25*np.sin(2*np.pi*2*fr*t2))*np.minimum(1, t2/0.002)*np.exp(-t2/0.2)
save('mission', x, 0.75)

# 7차 추가: 붓기 속도 설정(느리게·빠르게)에 맞춘 물소리. 길이는 GameScreenTiming 과 같음
slow = {'pour_slow1': 2.7, 'pour_slow2': 3.5, 'pour_slow3': 4.3, 'pour_slow4': 5.1}  # 10차 느리게
for i, (name, d) in enumerate(slow.items()):
    save(name, pour(d, 800 + i), 0.8)
fast = {'pour_fast1': 0.9, 'pour_fast2': 1.2, 'pour_fast3': 1.5, 'pour_fast4': 1.8}  # 10차 빠르게 = 9차 보통
for i, (name, d) in enumerate(fast.items()):
    save(name, pour(d, 900 + i), 0.8)
print('ok')
