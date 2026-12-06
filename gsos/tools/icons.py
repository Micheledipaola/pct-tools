# GS Transporter icons: original designs, Apple IIgs Finder style, in the
# Finder's dithered 640-mode colours. Built from shapes: '#' black,
# '.' white, ' ' clear, and the colours in COLOURS below.
# An icon pixel is two 640-mode dots wide and one line high: it looks
# square, so 26 x 20 looks almost square.
W, H = 26, 20
# an icon pixel is two 640-mode dots: the first black/red/green/white,
# the second black/blue/yellow/white
COLOURS = {'#': 0x0, '.': 0xF, 'b': 0x1, 'y': 0xE, 'Y': 0x2, 'r': 0x4,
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
    text(c, x0+3, y0+4, 'C>_', 'y')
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
def tools():    # GS Transporter Tools: the monitor and a screwdriver
    c = canvas()
    monitor(c, 0, 0)
    rect(c, 6, 13, 13, 14)
    rect(c, 0, 15, 19, 17, fill='g')
    for x in range(2, 18, 2):
        c[18][x] = 'Y'; c[19][x] = 'Y'
    for i in range(7):                      # the steel shaft
        x, y = 25 - i, i
        c[y][x] = 'k'
    for i in range(5):                      # the red handle
        x, y = 19 - i, 6 + i * 2
        for dy in (0, 1):
            if y + dy < 18:
                c[y+dy][x-1] = '#'; c[y+dy][x] = 'r'; c[y+dy][x+1] = 'r'; c[y+dy][x+2] = '#'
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
    text(c, 7, 8, 'C>_', 'y')
    box(c, 10, 16, 15, 16, '#')
    return rows(c)
def disk():     # an MS-DOS hard disk image: a drive labelled C:
    c = canvas()
    rect(c, 0, 4, 25, 16)
    rect(c, 2, 6, 23, 14, fill='.')
    for y in range(7, 13):                  # a bold C
        c[y][4] = 'r'; c[y][5] = 'r'
    for x in range(4, 10):
        c[7][x] = 'r'; c[12][x] = 'r'
    for y in (8, 11): c[y][12] = 'r'; c[y][13] = 'r'   # the colon
    for y in (8, 10, 12): box(c, 16, y, 21, y, '#')    # the vents
    box(c, 20, 15, 22, 15, 'G')             # the light, green
    rect(c, 0, 4, 25, 16, fill=None) if False else None
    return rows(c)
APP, TOOLS, LAUNCH, DISK = app(), tools(), launcher(), disk()

SMALL = {   # 8 x 8, drawn by hand
 'APP':    [" ###### ", " #....# ", " #.##.# ", " #....# ", " ###### ", "########", "#......#", "# # # # "],
 'TOOLS':  ["#####  #", "#...# # ", "#.#.##  ", "#...#   ", "#####   ", "######  ", "#....#  ", "# # #   "],
 'LAUNCH': ["#####   ", "#...##  ", "#.##.#  ", "#.##.## ", "#.....# ", "#.###.# ", "#.....# ", "####### "],
 'DISK':   ["        ", "########", "#......#", "#.#.##.#", "#......#", "#.####.#", "########", "        "],
}
