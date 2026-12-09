# mkcard.py OUTDIR : the RAM test screen, an original drawing of the PC
# Transporter for the IIgs super hi-res 320 mode (16 colours, palette 1).
# Writes card.png (a preview), src/card.s (palette, packed pixels, and the
# rectangles of the 24 RAM chips) when OUTDIR is the src folder.
import sys
from PIL import Image, ImageDraw

PAL = [  # IIgs colours: 4 bits each of red, green, blue
    (0x0, 0x0, 0x0),   # 0 black
    (0xF, 0xF, 0xF),   # 1 background: white, as the desktop's windows
    (0x1, 0x5, 0x3),   # 2 board green
    (0x3, 0x8, 0x4),   # 3 board, lighter (traces, edges)
    (0xD, 0xA, 0x3),   # 4 gold
    (0x8, 0x5, 0x2),   # 5 dark gold, brown (ceramic)
    (0x2, 0x2, 0x2),   # 6 chip black
    (0x9, 0x9, 0x9),   # 7 grey (pins, metal)
    (0xF, 0xF, 0xF),   # 8 white
    (0xE, 0x2, 0x2),   # 9 red: errors
    (0x3, 0xD, 0x3),   # 10 green: good
    (0xF, 0xE, 0x2),   # 11 yellow: testing
    (0xB, 0xA, 0x8),   # 12 light grey: text
    (0x4, 0x4, 0x4),   # 13 dark grey
    (0x7, 0xB, 0xF),   # 14 light blue: titles
    (0xA, 0x2, 0x2),   # 15 dark red (jumpers)
]
W, H = 320, 200
im = Image.new('P', (W, H), 1)
im.putpalette([c * 17 for rgb in PAL for c in rgb])
d = ImageDraw.Draw(im)

# a title bar as GS/OS windows have: lines, the title (drawn at run time,
# on white) in the middle
for y in range(2, 11, 2):
    d.line([(4, y), (315, y)], fill = 0)
d.line([(0, 12), (319, 12)], fill = 0)

# the photo's layout (640 x 208) to the screen: x * SX, y * SY (pixels are
# taller than wide in 320 mode)
X0, Y0, SX = 6, 20, 308 / 635
SY = SX
def P(x, y): return (round(X0 + x * SX), round(Y0 + y * SY))
def R(x1, y1, x2, y2, fill, outline = None):
    a, b = P(x1, y1), P(x2, y2)
    d.rectangle([a, (max(a[0], b[0] - 1), max(a[1], b[1] - 1))], fill = fill, outline = outline)

# the board: a slanted corner top left, the gold edge connector bottom right
board = [P(5, 48), P(160, 12), P(635, 12), P(635, 182), P(5, 182)]
d.polygon(board, fill = 2, outline = 3)
for i in range(16):                                    # the connector
    x = 456 + i * 9.6
    R(x, 182, x + 6, 197, 4)
R(452, 182, 612, 184, 5)

def dip(x1, y1, x2, y2, pins = True):                  # a black chip
    R(x1, y1, x2, y2, 6)
    if pins:
        a, b = P(x1, y1), P(x2, y2)
        for x in range(a[0] + 1, b[0] - 1, 2):
            im.putpixel((x, a[1] - 1), 7)
            im.putpixel((x, b[1]), 7)
def ceramic(x1, y1, x2, y2):                           # a gold chip
    R(x1, y1, x2, y2, 5)
    R(x1 + 8, y1 + 8, x2 - 8, y2 - 8, 4)
    a = P((x1 + x2) / 2 - 5, (y1 + y2) / 2 - 5)
    d.ellipse([a, (a[0] + 2, a[1] + 1)], fill = 5)

R(10, 55, 125, 96, 6)                                  # the empty socket
for x in (22, 62, 102):
    R(x, 62, x + 14, 88, 13)
R(30, 40, 44, 48, 15)                                  # jumpers
R(150, 38, 160, 44, 15)
dip(140, 50, 186, 92, False)                           # a square chip
R(150, 60, 176, 82, 13)
for x, y in ((192, 22), (237, 22), (192, 62), (237, 62),
             (385, 20), (385, 60), (445, 110), (495, 110), (530, 20)):
    dip(x, y, x + 32, y + 20)
ceramic(292, 18, 366, 92)
ceramic(450, 18, 526, 92)
ceramic(552, 106, 600, 148)
R(578, 48, 604, 90, 7)                                 # the crystal
R(610, 30, 628, 170, 6)                                # the headers
R(560, 92, 576, 108, 6)
dip(395, 145, 426, 180, False)
for x in range(440, 520, 8):                           # resistors
    R(x, 165, x + 4, 172, 14)
for i in range(40):                                    # a few traces
    x = 190 + i * 6
    d.line([P(x, 100), P(x, 106)], fill = 3)
d.line([P(170, 98), P(430, 98)], fill = 3)
d.line([P(290, 100), P(290, 140)], fill = 3)

# the 24 RAM chips: 4 columns of 6. In the order of the test: row r of
# columns 0-1 holds card RAM 64K * r (low nibble left), columns 2-3 the
# same from 384K on.
COLS = [(12, 80), (100, 166), (188, 254), (272, 338)]
ROWS = [101, 116, 130, 145, 159, 173]
chips = []
for half in (0, 1):
    for r in range(6):
        for c in (0, 1):
            x1, x2 = COLS[half * 2 + c]
            y = ROWS[r]
            a, b = P(x1, y), P(x2, y + 11)
            chips.append((a[0], a[1], b[0], b[1]))
            d.rectangle([a, (b[0] - 1, b[1] - 1)], fill = 6)
            for x in range(a[0] + 1, b[0] - 1, 3):          # pins
                im.putpixel((x, b[1]), 7)

# preview: twice as wide, 2.4 times as tall (as a monitor shows it)
im.convert('RGB').resize((640, 480), Image.NEAREST).save(sys.argv[1] + '/card.png')

def packrle(data):          # runs: n (1-127) literal bytes, or $80 + n, byte
    out, i = bytearray(), 0
    while i < len(data):
        j = i
        while j < len(data) and j - i < 127 and data[j] == data[i]: j += 1
        if j - i >= 3:
            out += bytes([0x80 + j - i, data[i]]); i = j; continue
        j = i
        while j < len(data) and j - i < 127 and not (
                j + 2 < len(data) and data[j] == data[j+1] == data[j+2]): j += 1
        out += bytes([j - i]) + data[i:j]; i = j
    return out + b'\0'
px = im.tobytes()
pix = bytes((px[i] << 4) | px[i + 1] for i in range(0, len(px), 2))
pk = packrle(pix)
if len(sys.argv) > 2:
    with open(sys.argv[2], 'w') as f:
        f.write('* made by mkcard.py: the RAM test screen\n')
        f.write('cardpal  dw ' + ','.join('$%03X' % (r << 8 | g << 4 | b) for r, g, b in PAL) + '\n')
        f.write('* the 24 RAM chips: left, top, right, bottom\n')
        for i, (x1, y1, x2, y2) in enumerate(chips):
            f.write('%-9sdw %d,%d,%d,%d\n' % ('cardchip' if i == 0 else '', y1, x1, y2, x2))
        for i in range(0, len(pk), 32):
            f.write('%-9shex %s\n' % ('cardpix' if i == 0 else '', pk[i:i+32].hex().upper()))
print('packed', len(pk))
