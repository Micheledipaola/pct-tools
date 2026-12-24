#!/usr/bin/env python3
"""mkopl.py > ../opltab.s : the tables of adlib.s (YM3812 on the Ensoniq)"""
import math
def b(name, v):
    for i in range(0, len(v), 32):
        print(f"{name if i == 0 else '':8} hex " + ''.join('%02X' % (x & 255) for x in v[i:i+32]))
def w(name, v):
    for i in range(0, len(v), 8):
        print(f"{name if i == 0 else '':8} dw " + ','.join('$%04X' % (x & 65535) for x in v[i:i+8]))
print('* made by tools/mkopl.py: do not edit')
s = [math.sin(2*math.pi*(i+.5)/256) for i in range(256)]
W = [s, [max(x, 0) for x in s], [abs(x) for x in s], [abs(x) if (i & 64) == 0 else 0 for i, x in enumerate(s)]]
print('* the four waveforms, signed')
for i, t in enumerate(W): b('ow%d' % i, [round(127*x) for x in t])
print('* attenuation (units of .1875 dB) -> Ensoniq volume')
b('ovol', [round(150*10**(-i*.1875/20)) for i in range(512)])
print('* phase shift for one unit of the modulator (8.8), by its level (3 dB steps)')
w('ostep', [round(4*256*10**(-3*i/20)/127*256) if i < 15 else 0 for i in range(16)])
print('* the same as an amplitude, for the additive voices')
w('oamp', [round(256*10**(-3*i/20)) if i < 15 else 0 for i in range(16)])
T = 1000/60
print('* envelope steps for a 60th of a second, 1/128 of a unit, by rate 0-63')
w('odec', [0 if r < 4 else min(65535, max(1, round(65408*T/(39280.6/2**((r-4)/4))))) for r in range(64)])
w('oatk', [0 if r < 4 else min(65535, max(1, round(32768*T/(2826.2/2**((r-4)/4))))) for r in range(64)])
print('* MULT in halves')
b('omul', [1, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 20, 24, 24, 30, 30])
print('* key scale level by the F-number (times 4, less 32 for each block under 8)')
b('oksl', [0, 32, 40, 45, 48, 51, 53, 55, 56, 58, 59, 60, 61, 62, 63, 64])
print('* operator register offset -> channel * 2, $FF none')
ch = [255]*32
for o in range(32):
    g, r = o >> 3, o & 7
    if g < 3 and r < 6: ch[o] = (g*3 + r % 3)*2
b('ooch', ch)
