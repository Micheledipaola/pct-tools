#!/usr/bin/env python3
"""gsres.py - a small resource compiler for the Apple IIgs.

    python3 gsres.py DESCRIPTION.py OUT [ARGUMENT...]

DESCRIPTION is a Python program that calls the functions below, one for each
resource or window control; `args` has the ARGUMENTs. OUT gets the resource
fork alone. It knows the types GS Transporter Tools needs, no others.
Needs Python 3 only.

Numbers (resource IDs) that are not given are chosen here: menu items from
$100, controls and their texts from $2001, titles and control lists from 1.
Texts are in the Mac's character set, and a line ends in \\r.
The formats are those of the Apple IIgs Toolbox Reference, volume 3.

MIT License - (C) 2026 Michele Di Paola
"""
import struct, sys

(rControlList, rControlTemplate, rPString, rMenuBar, rMenu, rMenuItem,
 rTextForLETextBox2, rWindParam1, rToolStartup, rAlertString, rVersion,
 rComment) = (0x8003, 0x8004, 0x8006, 0x8008, 0x8009, 0x800A, 0x800B, 0x800E,
              0x8013, 0x8015, 0x8029, 0x802A)
RESOURCE = 2                    # a reference is a resource ID


class Error(Exception):
    pass


def text(s):
    try:
        return s.encode('mac_roman')
    except UnicodeEncodeError as e:
        raise Error('not in the Mac character set: %r in %r' % (s[e.start], s))


def pstr(s):
    b = text(s)
    if len(b) > 255:
        raise Error('over 255 characters: %r' % s)
    return bytes([len(b)]) + b


class Fork:
    def __init__(self):
        self.res = {}           # (type, ID) -> bytes
        self.titles = []        # what gets a title when all is known
        self.items = 0x100
        self.control = 0x2000
        self.lists = 0
        self.edit_default = None

    def add(self, kind, ident, data):
        if not 0 < ident < 0x08000000:
            raise Error('resource ID %r' % ident)
        if (kind, ident) in self.res:
            raise Error('resource $%04X, ID $%X: made twice' % (kind, ident))
        self.res[kind, ident] = data
        return ident

    def next_control(self):
        self.control += 1
        return self.control

    def finish(self):
        """The titles: of the menu items first, then of menus and windows."""
        n = 0
        for first in (True, False):
            for is_item, key, title, build in self.titles:
                if is_item == first:
                    n += 1
                    while (rPString, n) in self.res:
                        n += 1
                    self.add(rPString, n, pstr(title))
                    self.res[key] = build(n)
        self.titles = []

    def later(self, kind, ident, title, build):
        """A resource with a title, whose ID is not known yet."""
        self.add(kind, ident, b'')
        self.titles.append((kind == rMenuItem, (kind, ident), title, build))
        return ident

    def image(self):
        """The file: header, 128 bytes of the system's, map, data. The index
        is in order of type and ID: the Resource Manager searches it so."""
        self.finish()
        keys = sorted(self.res)
        slots, free = len(keys) + 8, 10
        toindex = 32 + 8 * free + 4
        size = toindex + 20 * slots
        at = 140 + size
        index, data = b'', b''
        for kind, ident in keys:
            d = self.res[kind, ident]
            index += struct.pack('<HIIHII', kind, ident, at + len(data), 0, len(d), 0)
            data += d
        end = at + len(data)
        out = struct.pack('<III', 0, 140, size) + bytes(128)
        out += struct.pack('<IHIIHHHIIHH', 0, 0, 140, size, toindex, 0, 0,
                           slots, len(keys), free, 1)
        out += struct.pack('<II', end, (1 << 32) - end - 1)     # the free space
        out = out.ljust(140 + toindex, b'\0') + index
        return out.ljust(at, b'\0') + data


fork = Fork()

# ---- texts ----

def string(ident, s):
    return fork.add(rPString, ident, pstr(s))

def alert(ident, s):
    return fork.add(rAlertString, ident, text(s) + b'\0')

def comment(ident, s):
    return fork.add(rComment, ident, text(s))

def version(number, name, info, country = 0):
    """number: '0.8', '1.2.3' (a release)"""
    p = [int(x) for x in number.split('.')] + [0, 0]
    if p[0] > 99 or max(p[1:3]) > 9 or len(p) > 5:
        raise Error('version %r' % number)
    return fork.add(rVersion, 1, struct.pack('<BBBBH', 0, 0xA0, p[1] << 4 | p[2],
        p[0] // 10 << 4 | p[0] % 10, country) + pstr(name) + pstr(info))

# ---- tools and menus ----

def tool_startup(mode, *tools):
    """tools: (number, lowest version)"""
    return fork.add(rToolStartup, 1, struct.pack('<HHHIH', 0, mode, 0, 0, len(tools))
                    + b''.join(struct.pack('<HH', *t) for t in tools))

def item(title, keys = '', id = 0, divider = False):
    """A menu item: its key equivalents ('Qq'), its number, a line below"""
    k = text(keys).ljust(2, b'\0')
    if len(k) > 2:
        raise Error('key equivalents %r' % keys)
    fork.items += 1
    return fork.later(rMenuItem, fork.items - 1, title, lambda t: struct.pack('<HH2sHHI',
        0, id, k, 0, RESOURCE << 14 | (0x40 if divider else 0), t))

def menu(number, title, *items, ident = None):
    return fork.later(rMenu, ident or number, title, lambda t: struct.pack('<HHHI',
        0, number, RESOURCE << 14 | RESOURCE << 12, t)
        + struct.pack('<%dI' % (len(items) + 1), *items, 0))

def menu_bar(*menus):
    return fork.add(rMenuBar, 1, struct.pack('<HH', 0, RESOURCE << 14)
                    + struct.pack('<%dI' % (len(menus) + 1), *menus, 0))

# ---- windows and their controls ----
# Rectangles are top, left, bottom, right in the window. moreFlags: $1000 the
# control's procedure is a number, $2000 it wants keys, $4000 it can be the
# target; the low bits say that its references are resource IDs.

def control(number, rect, proc, flag, more, fmt, *values, count = 0):
    """count: of the values, when it is not one for each field"""
    return fork.add(rControlTemplate, fork.next_control(),
        struct.pack('<HI4HIHHI', 6 + (count or len(values)), number, *rect, proc, flag, more, 0)
        + struct.pack('<' + fmt, *values))

def title(s):
    return string(fork.next_control(), s)

def label(top, left, right, s, just = 0, h = 10, number = None):
    """just: 0 left, 1 centre, -1 right"""
    t = fork.add(rTextForLETextBox2, fork.next_control(), text(s))
    return control(number or 0x100 + t, (top, left, top + h, right), 0x81000000,
                   0, 0x1002, 'IHh', t, 0, just)

def edit(number, top, left, right, more = 0x7002, longest = 100):
    if fork.edit_default is None:
        raise Error('edit_default(ID) first: the string in the edit lines')
    return control(number, (top, left, top + 13, right), 0x83000000, 0, more,
                   'HI', longest, fork.edit_default)

def edit_default(ident, s = ''):
    fork.edit_default = string(ident, s)

def button(number, top, left, right, s, flag = 0, key = 0):
    """flag 1: the default one; key: the character that presses it"""
    r = top, left, top + 13, right
    if key:
        return control(number, r, 0x80000000, flag, 0x3002, 'IIBBHH',
                       title(s), 0, key, key, 0, 0, count = 3)
    return control(number, r, 0x80000000, flag, 0x1002, 'II', title(s), 0)

def check(number, top, left, right, s, value = 1):
    return control(number, (top, left, top + 11, right), 0x82000000, 0, 0x1002,
                   'IH', title(s), value)

def radio(number, top, left, right, s, family, value = 0):
    return control(number, (top, left, top + 11, right), 0x84000000, family, 0x1002,
                   'IH', title(s), value)

def popup(number, top, left, right, width, s, choices, first):
    """width: of its title; first: the number of the first item, which is on"""
    m = menu(number, s, *[item(c, id = first + i) for i, c in enumerate(choices)],
             ident = fork.next_control())
    return control(number, (top, left, top + 13, right), 0x87000000, 0x40, 0x1082,
                   'HIHI', width, m, first, 0)

def window(ident, rect, s, *controls, frame = 0):
    fork.lists += 1
    n = fork.add(rControlList, fork.lists, struct.pack('<%dI' % (len(controls) + 1), *controls, 0))
    return fork.later(rWindParam1, ident, s, lambda t: struct.pack('<HHI', 80, frame, t)
        + bytes(54)             # refCon, zoom, colours, origin, sizes, info
        + struct.pack('<4HiIH', *rect, -1, n, 0x0209))  # in front; IDs of resources


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__.split('\n\n')[1])
    names = {k: v for k, v in globals().items() if k[0] != '_' and k not in ('main', 'sys')}
    names.update(args = sys.argv[3:], __file__ = sys.argv[1], __name__ = '__gsres__')
    with open(sys.argv[1], encoding = 'utf-8') as f:
        source = f.read()
    try:
        exec(compile(source, sys.argv[1], 'exec'), names)
        out = fork.image()
    except (Error, struct.error) as e:
        tb = e.__traceback__
        line = [t for t in iter_tb(tb) if t[0] == sys.argv[1]]
        sys.exit('%s%s: %s' % (sys.argv[1], ':%d' % line[-1][1] if line else '', e))
    with open(sys.argv[2], 'wb') as f:
        f.write(out)


def iter_tb(tb):
    while tb:
        yield tb.tb_frame.f_code.co_filename, tb.tb_lineno
        tb = tb.tb_next


if __name__ == '__main__':
    main()
