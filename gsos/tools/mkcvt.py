# mkcvt.py OUT.s : the tables of Convert Files (src/convert.s): DOS and
# Windows characters <-> the Apple IIgs's (Mac Roman), Apple's -> ASCII for
# AppleWorks, how likely a byte is in each set, an AppleWorks word
# processor header and the resource fork of a plain Teach document.
import struct, sys, unicodedata
MAC = [bytes([c]).decode('mac_roman') for c in range(128, 256)]
CPS = ['cp850', 'cp437', 'cp1252']
NEAR = {'“': '"', '”': '"', '„': '"', '‘': "'", '’': "'", '‚': ',', '–': '-', '—': '-', '•': '*', '·': '.',
    '‹': '<', '›': '>', '«': '"', '»': '"', 'œ': 'o', 'Œ': 'O', 'æ': 'a', 'Æ': 'A', 'ø': 'o', 'Ø': 'O', 'ß': 's', 'ı': 'i',
    '†': '+', '‡': '+', '…': '.', '⁄': '/', '÷': '/', '×': 'x', '£': 'L', '¢': 'c', '¥': 'Y', '€': 'E', 'ƒ': 'f',
    '¡': '!', '¿': '?', '§': '#', '°': 'o', '´': "'", '¨': '"', '¸': ',', 'ˆ': '^', '˜': '~', '¯': '-', '¬': '-',
    '²': '2', '³': '3', '¹': '1', 'ª': 'a', 'º': 'o', '®': 'R', '©': 'C', '™': 't', '¦': '|', 'Š': 'S', 'š': 's',
    'Ž': 'Z', 'ž': 'z', 'Ð': 'D', 'ð': 'd', 'Þ': 'P', 'þ': 'p', '‰': '%', '≤': '<', '≥': '>', '≡': '=', '≈': '~',
    '─': '-', '═': '=', '│': '|', '║': '|', '█': '#', '▓': '#', '▒': '#', '░': ':', '▄': '_', '▀': '-', '▌': '|',
    '▐': '|', '■': '*', '∙': '.', '\u00ad': '-', '‗': '_', 'ⁿ': 'n', '₧': 'P', '⌐': '-', 'α': 'a', 'β': 'ß', 'μ': 'µ'}
for c in range(0x250C, 0x256D):
    NEAR.setdefault(chr(c), '+')
def near(ch, ok):                       # ch, or the nearest that ok() takes; '' if none
    for _ in range(3):
        if ok(ch): return ch
        if ch in NEAR: ch = NEAR[ch]; continue
        n = unicodedata.normalize('NFKD', ch)[0]
        if n == ch: return ''
        ch = n
    return ''
def enc(cp):
    def ok(ch):
        try: return len(ch.encode(cp)) == 1
        except UnicodeError: return False
    return ok
o = ['* made by mkcvt.py: do not edit', '* DOS (850, 437) and Windows characters $80-$FF -> Apple IIgs; 0: none']
def table(label, data, note=''):
    data = bytes(data)
    for i in range(0, len(data), 32):
        o.append('%-8s hex %s%s' % (label if i == 0 else '', data[i:i+32].hex().upper(), '   ; ' + note if i == 0 and note else ''))
def dec(cp, c):
    try: return bytes([c]).decode(cp)
    except UnicodeError: return ''
for cp in CPS:
    t = []
    for c in range(128, 256):
        u = dec(cp, c); u = near(u, enc('mac_roman')) if u else ''
        t.append(u.encode('mac_roman')[0] if u else 0)
    table('cvtin' if cp == 'cp850' else '', t, cp)
o.append('* Apple IIgs $80-$FF -> 850, 437, Windows; 0: none')
for cp in CPS:
    t = []
    for u in MAC:
        u = near(u, enc(cp)); t.append(u.encode(cp)[0] if u else 0)
    table('cvtout' if cp == 'cp850' else '', t, cp)
o.append("* Apple IIgs $80-$FF -> ASCII; bit 7: an accent, an apostrophe at a word's end")
t = []
for u in MAC:
    a = near(u, str.isascii); n = unicodedata.normalize('NFD', u)
    t.append((ord(a) if a else 0) | (0x80 if a and len(n) > 1 and n[1] in '\u0300\u0301' else 0))
table('cvasc', t)
o.append('* how likely a byte $80-$FF is: 850 bits 0-1, Windows 2-3, Apple 4-5')
w = []
for c in range(128, 256):
    v = 0
    for i, cp in enumerate(['cp850', 'cp1252', 'mac_roman']):
        u = dec(cp, c)
        k = 3 if u and u in 'àèéìòùÈ' else 2 if cp == 'cp850' and u and u in '─│═║' else \
            0 if cp == 'cp850' and 0xC9 <= c <= 0xD5 else 1 if cp == 'cp850' and u and 0x2500 <= ord(u) <= 0x25A0 else \
            1 if u and u in 'çäöüÄÖÜñÑêâôîûáíóúÀÉÌÒÙ“”‘’–—…°€£«»ß' else 0
        v |= k << (2 * i)
    w.append(v)
table('cvwt', w)
# AppleWorks: 300 bytes of header, no tabs set by us but every 5 columns
h = bytearray(300); h[4] = 0x4F; h[5:85] = (b'====|' * 16)
table('cvawh', h)
# WordPerfect 5's characters: sets 1 (multinational), 3 (boxes), 4 (typographic)
# in Unicode, as WordPerfect's character charts number them
WP1 = """300 B7 303 302 335 338 301 308 304 313 315 2BC 326 315 B0 307 30B 327
    328 30C 337 305 306 DF 138 6A C1 E1 C2 E2 C4 E4 C0 E0 C5 E5
    C6 E6 C7 E7 C9 E9 CA EA CB EB C8 E8 CD ED CE EE CF EF
    CC EC D1 F1 D3 F3 D4 F4 D6 F6 D2 F2 DA FA DB FB DC FC
    D9 F9 178 FF C3 E3 110 111 D8 F8 D5 F5 DD FD D0 F0 DE FE
    102 103 100 101 104 105 106 107 10C 10D 108 109 10A 10B 10E 10F 11A 11B
    116 117 112 113 118 119 1F4 1F5 11E 11F 1E6 1E7 122 123 11C 11D 120 121
    124 125 126 127 130 69 12A 12B 12E 12F 128 129 132 133 134 135 136 137
    139 13A 13D 13E 13B 13C 13F 140 141 142 143 144 0 149 147 148 145 146
    150 151 14C 14D 152 153 154 155 158 159 156 157 15A 15B 160 161 15E 15F
    15C 15D 164 165 162 163 166 167 16C 16D 170 171 16A 16B 172 173 16E 16F
    168 169 174 175 176 177 179 17A 17D 17E 17B 17C 14A 14B 0 0 0 0
    0 0 0 0 0 0 0 0 0 0 1EF2 1EF3 10E 10F 1A0 1A1 1AF 1B0
    114 115 12C 12D 49 131 14E 14F"""
WP3 = """2591 2592 2593 2588 258C 2580 2590 2584 2500 2502 250C 2510 2518 2514 251C 252C 2524 2534
    253C 2550 2551 2554 2557 255D 255A 2560 2566 2563 2569 256C 2552 2555 255B 2558 2553 2556
    255C 2559 255E 2565 2561 2568 255F 2564 2562 2567 256B 256A 2574 2575 2576 2577 2578 2579
    257A 257B 257C 257E 257D 257F 251F 2522 251E 2521 252E 2532 252D 2531 2527 2526 252A 2529
    2536 253A 2535 2539 2541 2546 253E 2540 2544 254A 253D 2545 2548 2543 2549 2547"""
WP4 = """25CF 25CB 25A0 2022 2A B6 A7 A1 BF AB BB A3 A5 20A7 192 AA BA BD
    BC A2 B2 207F AE A9 A4 BE B3 201B 2019 2018 201F 201D 201C 2013 2014 2039
    203A 25CB 25A1 2020 2021 2122 2120 211E 25CF 25E6 25A0 25AA 25A1 25AB 2012 FB00 FB03 FB04
    FB01 FB02 2026 24 20A3 20A2 20A0 20A4 201A 201E 2153 2154 215B 215C 215D 215E 24C2 24C5
    20AC 2105 2106 2030 2116 2014 B9 2409"""
o.append('* WordPerfect 5 characters, sets 1, 3, 4 -> Apple IIgs; 0: none')
for n, w in (('1', WP1), ('3', WP3), ('4', WP4)):
    t = []
    for u in w.split():
        u = near(chr(int(u, 16)), enc('mac_roman')) if int(u, 16) else ''
        t.append(u.encode('mac_roman')[0] if u else 0)
    table('cvwp' + n, t); o.append('CVWP%s    = %d' % (n, len(t)))
# RTF's \\u: Unicode (word) -> Apple IIgs (byte), over $FF or in Mac Roman
o.append('* Unicode, then the Apple IIgs character')
us = {}
for u in MAC + list(NEAR):
    a = near(u, enc('mac_roman'))
    if a and ord(u) >= 128: us[ord(u)] = a.encode('mac_roman')[0]
table('cvuni', b''.join(struct.pack('<HB', k, us[k]) for k in sorted(us)) + b'\0\0')
# Teach: rStyleBlock 1 (one ruler, eight styles: bold 1, italic 2, underline
# 4, then the runs, which convert.s writes) and the window ($7001)
ruler = struct.pack('<6HI2H', 0, 0, 601, 0, 0, 0, 0, 1, 56)     # a tab every 56 pixels
style = b''.join(struct.pack('<HBBHHI', 22, i, 10, 0, 0xFFFF, 0) for i in range(8))     # Courier 10
sb = struct.pack('<HI', 0, len(ruler)) + ruler + struct.pack('<I', len(style)) + style + struct.pack('<I', 0)
win = struct.pack('<4HI', 173, 538, 26, 2, 0)
MS = 318; d0 = 140 + MS
idx = b''.join(struct.pack('<HIIHII', *e) for e in ((0x7001, 1, d0, 0, len(win), 0), (0x8012, 1, d0 + len(win), 0x300, len(sb), 0)))
end = d0 + len(win) + len(sb)
m = struct.pack('<IHIIHHHIIHH', 0, 0, 140, MS, 116, 0, 0, 10, 2, 10, 1) + struct.pack('<II', end, 0xFFFFFFFF - end)
m = m.ljust(116, b'\0') + idx
r = (struct.pack('<III', 0, 140, MS).ljust(140, b'\0') + m.ljust(MS, b'\0') + win + sb)
table('cvrf', r); o.append('cvrfe')
o.append('CVRNUM   = %d              ; in it: how many runs (long)' % (len(r) - 4))
o.append('CVRFNT   = %d              ; the first of the 8 styles, 12 bytes each' % (d0 + len(win) + 6 + len(ruler) + 4))
o.append('CVRSIZ   = %d              ; the length of the rStyleBlock' % (140 + 116 + 20 + 12))
o.append('CVRFRE   = %d              ; the free space: where it starts, how much' % (140 + 32))
o.append('CVRLEN   = %d              ; the length without the runs, in the block' % len(sb))
# AppleWorks GS: the document header, the word processor's variables, and what
# follows the text: a header and a footer with nothing in them
pal = bytes.fromhex('0000000ff000ff0f00000f00f00fff0f' * 2)
prec = bytes.fromhex('020201004800500000000000f4028002eeffecff060394024b002805fc030000'        # a print
    '01000000c0030000000001004800500000000000f402800250002000800200280c00000101010000'      # record: the
    '000000000000000001000f270100800100').ljust(160, b'\0')                                 # default one
hd = struct.pack('<3H', 0x1011, 282, 48) + bytes.fromhex('00000000ff0fe007ff013f0201000100010001000000') + bytes(26) + \
    struct.pack('<H', 64) + pal + bytes(32) + struct.pack('<H', 160) + prec
def swap(paper):
    v = [0] * 40
    for a, x in ((4, 10), (5, 1), (6, 756), (7, 18), (8, 18), (9, paper), (10, 80), (11, 18), (12, 1), (14, 1), (17, 1), (19, 7),
            (31, 3), (32, 0xC00), (34, 1), (36, 0xFFFF), (37, 0xFFFF), (38, 0xFFFF), (39, 1)): v[a] = x
    return struct.pack('<40H', *v)
gl = struct.pack('<3H', 2, 0, 0) + bytes(36) + b'\x011' + bytes(6) + struct.pack('<4H', 1, 1, 0, 1) + struct.pack('<IHH', 0, 16, 16)
assert len(hd) == 282 and len(gl) == 66
table('cvagh', hd + gl + swap(792) * 2 + swap(110) * 2)
rul = struct.pack('<8H', 1, 0x11, 40, 40, 560, 1, 350, 0).ljust(52, b'\0')
table('cvagr', rul)
table('cvagf', (struct.pack('<7H', 1, 0, 4, 0, 0, 16, 1) + rul + struct.pack('<IHHHBBBHB', 12, 12, 12, 3, 0, 12, 0, 0, 13)) * 2)
o.append('cvagfe')
open(sys.argv[1], 'w').write('\n'.join(o) + '\n')
