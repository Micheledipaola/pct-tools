# GS Transporter icons: original designs, Apple IIgs Finder style, in the
# Finder's dithered 640-mode colours. Built from shapes: '#' black,
# '.' white, ' ' clear, and the colours in COLOURS below.
# An icon pixel is two 640-mode dots wide and one line high: it looks
# square, so 26 x 20 looks almost square.
W, H = 26, 20
# an icon pixel is two 640-mode dots: the first black/red/green/white,
# the second black/blue/yellow/white
COLOURS = {'#': 0x0, '.': 0xF, 'b': 0x1, 'T': 0xF, 'y': 0xE, 'Y': 0x2, 'r': 0x4,
           'o': 0x6, 'g': 0x8, 'G': 0xB, 'k': 0x3, 'L': 0xD}
def canvas(w=W, h=H): return [[' ']*w for _ in range(h)]
def rect(c, x0, y0, x1, y1, fill='.', edge='#'):
    for y in range(y0, y1+1):
        for x in range(x0, x1+1):
            c[y][x] = edge if y in (y0, y1) or x in (x0, x1) else fill
def box(c, x0, y0, x1, y1, v):
    for y in range(y0, y1+1):
        for x in range(x0, x1+1): c[y][x] = v
GLYPH = {'C': ["###", "#..", "#..", "#..", "###"],
         '>': ["#..", ".#.", "..#", ".#.", "#.."],
         ':': ["...", ".#.", "...", ".#.", "..."],
         'A': [".#.", "#.#", "###", "#.#", "#.#"],
         'B': ["##.", "#.#", "##.", "#.#", "##."],
         '_': ["...", "...", "...", "...", "###"]}
def text(c, x, y, s, ink):
    for ch in s:
        for dy, row in enumerate(GLYPH[ch]):
            for dx, p in enumerate(row):
                if p == '#': c[y+dy][x+dx] = ink
        x += 5
def monitor(c, x0, y0):
    """a PC monitor, 20 x 13: a blue screen with a yellow C>_"""
    rect(c, x0, y0, x0+19, y0+12)
    rect(c, x0+2, y0+2, x0+17, y0+10, fill='b')
    text(c, x0+3, y0+4, 'C>_', 'T')
def rows(c): return [''.join(r) for r in c]

def app():      # GS Transporter: the monitor on an Apple II card
    c = canvas()
    monitor(c, 3, 0)
    rect(c, 9, 13, 16, 14)                  # the monitor's foot
    rect(c, 0, 15, 25, 17, fill='g')        # the card, green
    for x in range(2, 24, 2):               # its gold edge connector
        c[18][x] = 'Y'; c[19][x] = 'Y'
    box(c, 19, 16, 22, 16, '#')             # a chip
    return rows(c)
def wrench(c, cx, cy, length):
    """an open-ended spanner, white with a black outline: a round head at
    (cx, cy) open towards the top right, the handle down to the left"""
    import math
    inside = set()
    for y in range(H):
        for x in range(W):
            dx, dy = x + .5 - cx, y + .5 - cy
            along = (dx - dy) / math.sqrt(2)       # towards the top right
            perp = abs(dx + dy) / math.sqrt(2)
            head = dx*dx + dy*dy <= 3.7**2 and not (along > 0.3 and perp < 1.3)
            handle = perp < 1.4 and -length < along < -1
            if head or handle: inside.add((x, y))
    for (x, y) in inside: c[y][x] = '.'
    for (x, y) in list(inside):
        for nx, ny in ((x+1,y),(x-1,y),(x,y+1),(x,y-1)):
            if 0 <= nx < W and 0 <= ny < H and (nx, ny) not in inside:
                c[ny][nx] = '#'
def tools():    # GS Transporter Tools: the monitor and a wrench
    c = canvas()
    monitor(c, 0, 0)
    rect(c, 6, 13, 13, 14)
    rect(c, 0, 15, 19, 17, fill='g')
    for x in range(2, 18, 2):
        c[18][x] = 'Y'; c[19][x] = 'Y'
    wrench(c, 21.0, 4.5, 13)                # in front of the monitor
    return rows(c)
def launcher(): # a launcher document: a page with a folded corner and the monitor
    c = canvas()
    rect(c, 2, 0, 23, 19)
    for i in range(5):                      # the folded corner
        for x in range(23 - 4 + i + 1, 24): c[i][x] = ' '
        c[i][23 - 4 + i] = '#'
    for y in range(0, 5): c[y][19] = '#'
    for x in range(19, 24): c[4][x] = '#'
    rect(c, 4, 5, 21, 15)                   # the little monitor
    rect(c, 6, 7, 19, 13, fill='b')
    text(c, 7, 8, 'C>_', 'T')
    box(c, 10, 16, 15, 16, '#')
    return rows(c)
def disk():     # an MS-DOS hard disk image: a drive labelled C:
    c = canvas()
    rect(c, 0, 4, 25, 16)
    rect(c, 2, 6, 23, 14, fill='.')
    for y in range(8, 13):                  # a bold C, clear of the frame
        c[y][4] = 'r'; c[y][5] = 'r'
    for x in range(4, 10):
        c[8][x] = 'r'; c[12][x] = 'r'
    for y in (9, 11): c[y][12] = 'r'; c[y][13] = 'r'   # the colon
    for y in (8, 10, 12): box(c, 16, y, 21, y, '#')    # the vents
    box(c, 20, 15, 22, 15, 'G')             # the light, green
    rect(c, 0, 4, 25, 16, fill=None) if False else None
    return rows(c)
def floppy35():  # a 720K image: a 3.5" disk labelled B:
    c = canvas()
    rect(c, 4, 0, 21, 19, fill='#')         # the black shell
    c[0][21] = ' '; c[1][21] = '#'          # its cut corner
    rect(c, 8, 0, 17, 7, fill='.')          # the metal shutter
    box(c, 13, 1, 15, 6, '#')               # its window
    rect(c, 7, 10, 18, 19, fill='.')        # the label
    text(c, 9, 12, 'B:', 'r')
    return rows(c)
def floppy525():  # a 360K image: a 5.25" disk labelled A:
    import math
    c = canvas()
    rect(c, 3, 0, 22, 19, fill='#')         # the black sleeve
    for y in range(H):                      # the hub: a white ring
        for x in range(W):
            d = math.hypot(x + .5 - 13, y + .5 - 11)
            if 1.6 < d <= 3.2: c[y][x] = '.'
    box(c, 12, 15, 13, 19, '.')             # the read slot
    box(c, 6, 11, 6, 11, '.')               # the index hole
    rect(c, 5, 1, 20, 7, fill='.')          # the label, as far from both sides
    text(c, 7, 2, 'A:', 'r')
    c[3][22] = ' '; c[4][22] = ' '          # the write-protect notch
    return rows(c)
F35, F525 = floppy35(), floppy525()
APP, TOOLS, LAUNCH, DISK = app(), tools(), launcher(), disk()

SMALL = {   # 8 x 8, drawn by hand
 'APP':    [" ###### ", " #....# ", " #.##.# ", " #....# ", " ###### ", "########", "#......#", "# # # # "],
 'TOOLS':  ["#####  #", "#...##.#", "#.#.#.# ", "#...#.  ", "####.#  ", "#####   ", "#....#  ", "# # #   "],
 'LAUNCH': ["#####   ", "#...##  ", "#.##.#  ", "#.##.## ", "#.....# ", "#.###.# ", "#.....# ", "####### "],
 'F35':    ["########", "##....##", "##.#..##", "########", "#......#", "#..r...#", "#......#", "########"],
 'F525':   ["########", "#....###", "#.r..###", "########", "###..###", "###..###", "####.###", "########"],
 'DISK':   ["        ", "########", "#......#", "#.#.##.#", "#......#", "#.####.#", "########", "        "],
}
