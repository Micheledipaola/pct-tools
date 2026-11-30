#!/usr/bin/env python3
"""dis816.py - flow-tracing 6502/65816 disassembler producing Merlin 32 source.

Driven by a small Python config module (see aepc_cfg.py):
  LOAD      = (file, load_address)
  MOVES     = [(load_start, load_end, run_address)]   blocks run elsewhere
  ENTRIES   = [(run_addr, 'e'|'n8'|'n16'...)]         code entry points
  LABELS    = {addr: 'name'}                          names
  COMMENTS  = {addr: 'text'}                          line comments
  BLOCKS    = {addr: 'text'}                          block comment before addr
  WORDTAB   = [(addr, count, 'code'|'data', minus1)]  tables of addresses
  SPLITTAB  = [(lo_addr, hi_addr, count, minus1)]     lo/hi split tables
  INLINE    = {jsr_target: kind}  'mli' (3 bytes), 'zstr', 'hstr' (high-bit end)
  DATA      = [(start, end)]                          force data
  HW        = {addr: name}                            hardware equates
"""
import sys, importlib.util

OPS = """
00 BRK imp|01 ORA dpix|02 COP imm8|03 ORA sr|04 TSB dp|05 ORA dp|06 ASL dp|07 ORA dpil
08 PHP imp|09 ORA immm|0A ASL acc|0B PHD imp|0C TSB abs|0D ORA abs|0E ASL abs|0F ORA absl
10 BPL rel|11 ORA dpiy|12 ORA dpi|13 ORA sriy|14 TRB dp|15 ORA dpx|16 ASL dpx|17 ORA dpily
18 CLC imp|19 ORA absy|1A INC acc|1B TCS imp|1C TRB abs|1D ORA absx|1E ASL absx|1F ORA abslx
20 JSR abs|21 AND dpix|22 JSL absl|23 AND sr|24 BIT dp|25 AND dp|26 ROL dp|27 AND dpil
28 PLP imp|29 AND immm|2A ROL acc|2B PLD imp|2C BIT abs|2D AND abs|2E ROL abs|2F AND absl
30 BMI rel|31 AND dpiy|32 AND dpi|33 AND sriy|34 BIT dpx|35 AND dpx|36 ROL dpx|37 AND dpily
38 SEC imp|39 AND absy|3A DEC acc|3B TSC imp|3C BIT absx|3D AND absx|3E ROL absx|3F AND abslx
40 RTI imp|41 EOR dpix|42 WDM imm8|43 EOR sr|44 MVP bm|45 EOR dp|46 LSR dp|47 EOR dpil
48 PHA imp|49 EOR immm|4A LSR acc|4B PHK imp|4C JMP abs|4D EOR abs|4E LSR abs|4F EOR absl
50 BVC rel|51 EOR dpiy|52 EOR dpi|53 EOR sriy|54 MVN bm|55 EOR dpx|56 LSR dpx|57 EOR dpily
58 CLI imp|59 EOR absy|5A PHY imp|5B TCD imp|5C JML absl|5D EOR absx|5E LSR absx|5F EOR abslx
60 RTS imp|61 ADC dpix|62 PER rell|63 ADC sr|64 STZ dp|65 ADC dp|66 ROR dp|67 ADC dpil
68 PLA imp|69 ADC immm|6A ROR acc|6B RTL imp|6C JMP ind|6D ADC abs|6E ROR abs|6F ADC absl
70 BVS rel|71 ADC dpiy|72 ADC dpi|73 ADC sriy|74 STZ dpx|75 ADC dpx|76 ROR dpx|77 ADC dpily
78 SEI imp|79 ADC absy|7A PLY imp|7B TDC imp|7C JMP indx|7D ADC absx|7E ROR absx|7F ADC abslx
80 BRA rel|81 STA dpix|82 BRL rell|83 STA sr|84 STY dp|85 STA dp|86 STX dp|87 STA dpil
88 DEY imp|89 BIT immm|8A TXA imp|8B PHB imp|8C STY abs|8D STA abs|8E STX abs|8F STA absl
90 BCC rel|91 STA dpiy|92 STA dpi|93 STA sriy|94 STY dpx|95 STA dpx|96 STX dpy|97 STA dpily
98 TYA imp|99 STA absy|9A TXS imp|9B TXY imp|9C STZ abs|9D STA absx|9E STZ absx|9F STA abslx
A0 LDY immx|A1 LDA dpix|A2 LDX immx|A3 LDA sr|A4 LDY dp|A5 LDA dp|A6 LDX dp|A7 LDA dpil
A8 TAY imp|A9 LDA immm|AA TAX imp|AB PLB imp|AC LDY abs|AD LDA abs|AE LDX abs|AF LDA absl
B0 BCS rel|B1 LDA dpiy|B2 LDA dpi|B3 LDA sriy|B4 LDY dpx|B5 LDA dpx|B6 LDX dpy|B7 LDA dpily
B8 CLV imp|B9 LDA absy|BA TSX imp|BB TYX imp|BC LDY absx|BD LDA absx|BE LDX absy|BF LDA abslx
C0 CPY immx|C1 CMP dpix|C2 REP imm8|C3 CMP sr|C4 CPY dp|C5 CMP dp|C6 DEC dp|C7 CMP dpil
C8 INY imp|C9 CMP immm|CA DEX imp|CB WAI imp|CC CPY abs|CD CMP abs|CE DEC abs|CF CMP absl
D0 BNE rel|D1 CMP dpiy|D2 CMP dpi|D3 CMP sriy|D4 PEI dpi|D5 CMP dpx|D6 DEC dpx|D7 CMP dpily
D8 CLD imp|D9 CMP absy|DA PHX imp|DB STP imp|DC JML indl|DD CMP absx|DE DEC absx|DF CMP abslx
E0 CPX immx|E1 SBC dpix|E2 SEP imm8|E3 SBC sr|E4 CPX dp|E5 SBC dp|E6 INC dp|E7 SBC dpil
E8 INX imp|E9 SBC immm|EA NOP imp|EB XBA imp|EC CPX abs|ED SBC abs|EE INC abs|EF SBC absl
F0 BEQ rel|F1 SBC dpiy|F2 SBC dpi|F3 SBC sriy|F4 PEA abs|F5 SBC dpx|F6 INC dpx|F7 SBC dpily
F8 SED imp|F9 SBC absy|FA PLX imp|FB XCE imp|FC JSR indx|FD SBC absx|FE INC absx|FF SBC abslx
"""
OP = {}
for part in OPS.replace('\n', '|').split('|'):
    part = part.strip()
    if part:
        h, mn, md = part.split()
        OP[int(h, 16)] = (mn, md)

FIXED = {'imp': 1, 'acc': 1, 'imm8': 2, 'dp': 2, 'dpx': 2, 'dpy': 2, 'dpi': 2,
         'dpix': 2, 'dpiy': 2, 'dpil': 2, 'dpily': 2, 'sr': 2, 'sriy': 2,
         'rel': 2, 'abs': 3, 'absx': 3, 'absy': 3, 'ind': 3, 'indx': 3,
         'indl': 3, 'rell': 3, 'bm': 3, 'absl': 4, 'abslx': 4}
STOP = {'RTS', 'RTI', 'RTL', 'BRK', 'STP', 'JMP', 'JML', 'BRA', 'BRL', 'COP', 'WDM'}
BRANCH = {'BPL', 'BMI', 'BVC', 'BVS', 'BCC', 'BCS', 'BNE', 'BEQ', 'BRA', 'BRL'}

MLI = {0x40: 'ALLOC_INTERRUPT', 0x41: 'DEALLOC_INTERRUPT', 0x65: 'QUIT',
       0x80: 'READ_BLOCK', 0x81: 'WRITE_BLOCK', 0x82: 'GET_TIME',
       0xC0: 'CREATE', 0xC1: 'DESTROY', 0xC2: 'RENAME', 0xC3: 'SET_FILE_INFO',
       0xC4: 'GET_FILE_INFO', 0xC5: 'ON_LINE', 0xC6: 'SET_PREFIX',
       0xC7: 'GET_PREFIX', 0xC8: 'OPEN', 0xC9: 'NEWLINE', 0xCA: 'READ',
       0xCB: 'WRITE', 0xCC: 'CLOSE', 0xCD: 'FLUSH', 0xCE: 'SET_MARK',
       0xCF: 'GET_MARK', 0xD0: 'SET_EOF', 0xD1: 'GET_EOF', 0xD2: 'SET_BUF',
       0xD3: 'GET_BUF'}


class Dis:
    def __init__(self, cfg):
        self.cfg = cfg
        data = open(cfg.LOAD[0], 'rb').read()
        self.base = cfg.LOAD[1]
        self.size = len(data)
        self.data = data
        self.mem = {}          # run address -> (byte, file offset)
        self.run_of = {}       # file offset -> run address
        moves = getattr(cfg, 'MOVES', [])
        for i, b in enumerate(data):
            la = self.base + i
            ra = la
            for s, e, r in moves:
                if s <= la < e:
                    ra = r + (la - s)
            self.mem[ra] = (b, i)
            self.run_of[i] = ra
        self.code = {}         # run addr -> (len, mnemonic, mode, operand, state)
        self.owner = {}        # run addr -> start of instruction covering it
        self.inline = {}       # run addr -> (len, kind)
        self.labels = dict(getattr(cfg, 'LABELS', {}))
        self.refs = set()      # addresses used as targets / data refs
        self.warn = []
        self.indirect = []     # (addr, text) unresolved jumps

    def byte(self, a):
        v = self.mem.get(a)
        return None if v is None else v[0]

    def word(self, a):
        lo, hi = self.byte(a), self.byte(a + 1)
        if lo is None or hi is None:
            return None
        return lo | hi << 8

    # state: (emu, m8, x8)
    def trace(self, entries):
        work = list(entries)
        forced = set()
        for s, e in getattr(self.cfg, 'DATA', []):
            forced.update(range(s, e))
        while work:
            a, st = work.pop()
            while True:
                if a in forced or a not in self.mem:
                    break
                if a in self.code:
                    if self.code[a][4] != st:
                        self.warn.append('%04X state %s vs %s' % (a, self.code[a][4], st))
                    break
                if a in self.owner:
                    self.warn.append('%04X jumps into instruction at %04X' % (a, self.owner[a]))
                    break
                op = self.byte(a)
                mn, md = OP[op]
                emu, m8, x8 = st
                if md == 'immm':
                    n = 2 if m8 else 3
                elif md == 'immx':
                    n = 2 if x8 else 3
                else:
                    n = FIXED[md]
                bs = [self.byte(a + i) for i in range(n)]
                if None in bs:
                    break
                operand = 0
                for i in range(n - 1, 0, -1):
                    operand = operand << 8 | bs[i]
                clash = [a + i for i in range(1, n) if a + i in self.code or a + i in self.owner]
                if clash:
                    self.warn.append('%04X overlaps code at %04X' % (a, clash[0]))
                    break
                self.code[a] = (n, mn, md, operand, st)
                for i in range(1, n):
                    self.owner[a + i] = a
                nxt = a + n
                # flags
                if mn == 'REP' and not emu:
                    st = (emu, m8 and not (operand & 0x20), x8 and not (operand & 0x10))
                elif mn == 'SEP' and not emu:
                    st = (emu, m8 or bool(operand & 0x20), x8 or bool(operand & 0x10))
                elif mn == 'XCE':
                    prev = self.code.get(self.prev_insn(a))
                    if prev and prev[1] == 'CLC':
                        st = (False, True, True)
                    elif prev and prev[1] == 'SEC':
                        st = (True, True, True)
                    else:
                        self.warn.append('%04X XCE with unknown carry' % a)
                # flow
                if md == 'rel' or md == 'rell':
                    if md == 'rel':
                        t = nxt + (operand - 256 if operand & 0x80 else operand)
                    else:
                        t = nxt + (operand - 65536 if operand & 0x8000 else operand)
                    t &= 0xFFFF
                    self.refs.add(t)
                    work.append((t, st))
                if mn in ('JMP', 'JSR') and md == 'abs':
                    self.refs.add(operand)
                    work.append((operand, st))
                    if mn == 'JSR':
                        k = getattr(self.cfg, 'INLINE', {}).get(operand)
                        if k:
                            ln = self.inline_len(nxt, k)
                            self.inline[nxt] = (ln, k)
                            for i in range(ln):
                                self.owner[nxt + i] = nxt
                            nxt += ln
                            if k == 'mli' and self.byte(nxt - 3) == 0x65:
                                break       # QUIT does not return
                if mn in ('JSL', 'JML') and md == 'absl' and (operand >> 16) == 0:
                    self.refs.add(operand & 0xFFFF)
                    work.append((operand & 0xFFFF, st))
                if md in ('ind', 'indx', 'indl'):
                    self.indirect.append((a, '%s %s $%04X' % (mn, md, operand)))
                if mn in STOP:
                    break
                a = nxt

    def tables(self):
        """code entries from address tables"""
        out = []
        for a, n, kind, m1 in getattr(self.cfg, 'WORDTAB', []):
            for i in range(n):
                w = self.word(a + 2 * i)
                if w is None:
                    continue
                w = (w + (1 if m1 else 0)) & 0xFFFF
                self.refs.add(w)
                if kind == 'code' and w in self.mem:
                    out.append(w)
        for lo, hi, n, m1 in getattr(self.cfg, 'SPLITTAB', []):
            for i in range(n):
                w = (self.byte(lo + i) | self.byte(hi + i) << 8)
                w = (w + (1 if m1 else 0)) & 0xFFFF
                self.refs.add(w)
                if w in self.mem:
                    out.append(w)
        return out

    def prev_insn(self, a):
        for k in range(1, 5):
            if a - k in self.code and self.code[a - k][0] == k:
                return a - k
        return None

    def inline_len(self, a, kind):
        if kind == 'mli':
            return 3
        n = 0
        while self.byte(a + n) is not None:
            b = self.byte(a + n)
            n += 1
            if kind == 'zstr' and b == 0:
                break
            if kind == 'hstr' and b < 0x80:
                break
        return n


# ---------------------------------------------------------------- output

def ascii_of(bs):
    s = ''
    for b in bs:
        c = b & 0x7F
        s += chr(c) if 32 <= c < 127 else '.'
    return s


class Out:
    def __init__(self, d):
        self.d = d
        c = d.cfg
        self.hw = getattr(c, 'HW', {})
        self.comments = getattr(c, 'COMMENTS', {})
        self.blocks = getattr(c, 'BLOCKS', {})
        self.mli = MLI

    def lab(self, a):
        """label for an address inside the image, or None"""
        d = self.d
        if a in d.labels:
            return d.labels[a]
        return None

    def start_of(self, a):
        d = self.d
        if a in d.owner:
            return d.owner[a]
        return a

    def name(self, a, width=4):
        """operand text for address a"""
        d = self.d
        if a in self.hw:
            return self.hw[a]
        if a in d.mem and a in d.reflabels:
            return d.reflabels[a]
        if a in d.mem:
            s = self.start_of(a)
            if s != a and s in d.reflabels:
                return '%s+%d' % (d.reflabels[s], a - s)
        return '$%0*X' % (width, a)

    def operand(self, a, n, mn, md, op):
        nm = self.name
        if md in ('imp',):
            return ''
        if md == 'acc':
            return ''
        if md in ('imm8', 'immm', 'immx'):
            return '#$%0*X' % (2 * (n - 1), op)
        if md in ('dp', 'dpx', 'dpy', 'dpi', 'dpix', 'dpiy', 'dpil', 'dpily', 'sr', 'sriy'):
            v = '$%02X' % op
            return {'dp': v, 'dpx': v + ',X', 'dpy': v + ',Y', 'dpi': '(' + v + ')',
                    'dpix': '(' + v + ',X)', 'dpiy': '(' + v + '),Y', 'dpil': '[' + v + ']',
                    'dpily': '[' + v + '],Y', 'sr': v + ',S', 'sriy': '(' + v + ',S),Y'}[md]
        if md in ('rel', 'rell'):
            if md == 'rel':
                t = a + 2 + (op - 256 if op & 0x80 else op)
            else:
                t = a + 3 + (op - 65536 if op & 0x8000 else op)
            return nm(t & 0xFFFF)
        if md == 'bm':
            return '$%02X,$%02X' % (op >> 8, op & 0xFF)
        if md in ('absl', 'abslx'):
            v = nm(op) if op < 0x10000 and op in self.d.mem else '$%06X' % op
            return v + (',X' if md == 'abslx' else '')
        v = nm(op)
        return {'abs': v, 'absx': v + ',X', 'absy': v + ',Y', 'ind': '(' + v + ')',
                'indx': '(' + v + ',X)', 'indl': '[' + v + ']'}[md]

    def insn(self, a):
        d = self.d
        n, mn, md, op, st = d.code[a]
        o = self.operand(a, n, mn, md, op)
        m = mn
        if md in ('absl', 'abslx') and mn not in ('JSL', 'JML'):
            m = mn + 'L'
        if md in ('abs', 'absx', 'absy') and op < 0x100:
            m = mn + ':'
        if mn == 'BRK':
            return None          # emitted as data
        if md == 'acc':
            o = ''
        return m, o

    def run(self, path):
        d = self.d
        cfg = d.cfg
        # labels for every referenced address that starts code or data
        d.reflabels = {}
        for a in sorted(set(d.refs) | set(d.labels) | set(getattr(d, 'spec', []))):
            if a not in d.mem:
                continue
            if a in d.owner and a not in d.code and a not in d.inline:
                continue          # middle of an instruction: label+n
            d.reflabels[a] = d.labels.get(a) or ('L%04X' % a if a in d.code else 'D%04X' % a)
        L = []
        L.append('* %s - disassembly by dis816.py' % cfg.LOAD[0])
        L.append('')
        for a, nmv in sorted(self.hw.items(), key=lambda x: x[1]):
            pass
        for a, nmv in sorted(getattr(cfg, 'HWEQU', {}).items()):
            L.append('%-12s EQU $%04X' % (nmv, a))
        L.append('')
        L.append(' DSK %s.bin' % getattr(cfg, 'NAME', 'out'))
        L.append(' MX %11')
        L.append(' ORG $%04X' % d.base)
        mx = (True, True, True)
        i = 0
        cur_org = d.base
        while i < d.size:
            a = d.run_of[i]
            expect = cur_org + 0
            if a != expect:
                L.append(' ORG $%04X' % a)
                cur_org = a
            if a in self.blocks:
                L.append('')
                for line in self.blocks[a].split('\n'):
                    L.append('* ' + line if line else '*')
            lab = d.reflabels.get(a, '')
            com = self.comments.get(a, '')
            if a in getattr(d, 'spec', []):
                L.append('* (not seen running: entry found by decoding)')
            if a in d.code and d.code[a][1] != 'BRK':
                n, mn, md, op, st = d.code[a]
                want = (st[0], st[1], st[2])
                if want != mx:
                    L.append(' MX %%%d%d' % (1 if st[1] else 0, 1 if st[2] else 0))
                    mx = want
                m, o = self.insn(a)
                line = '%-12s %-5s %s' % (lab, m, o)
                if com:
                    line = '%-40s ; %s' % (line, com)
                L.append(line.rstrip())
            elif a in d.inline:
                n, k = d.inline[a]
                bs = [d.byte(a + j) for j in range(n)]
                if k == 'mli':
                    pa = bs[1] | bs[2] << 8
                    line = '%-12s %-5s $%02X' % (lab, 'DFB', bs[0])
                    L.append('%-40s ; %s' % (line, self.mli.get(bs[0], 'MLI $%02X' % bs[0])))
                    L.append('%-12s %-5s %s' % ('', 'DA', self.name(pa)))
                else:
                    L.append('%-12s %-5s %s' % (lab, 'HEX', ''.join('%02X' % b for b in bs)) + '  ; "%s"' % ascii_of(bs))
            else:
                # data run up to the next code, inline, label or block
                j = i
                bs = []
                while j < d.size:
                    aa = d.run_of[j]
                    if j > i and (aa in d.code and d.code[aa][1] != 'BRK' or aa in d.inline
                                  or aa in d.reflabels or aa in self.blocks or aa in self.comments
                                  or aa != a + (j - i)):
                        break
                    bs.append(d.byte(aa))
                    j += 1
                    if len(bs) == 16:
                        break
                line = '%-12s %-5s %s' % (lab, 'HEX', ''.join('%02X' % b for b in bs))
                txt = ascii_of(bs)
                c = com or ('"%s"' % txt if sum(1 for b in bs if 32 <= (b & 0x7F) < 127) * 4 >= len(bs) * 3 else '')
                if c:
                    line = '%-40s ; %s' % (line, c)
                L.append(line)
                i = j
                cur_org = a + len(bs)
                continue
            n = d.code[a][0] if a in d.code and d.code[a][1] != 'BRK' else d.inline[a][0] if a in d.inline else 1
            i += n
            cur_org = a + n
        open(path, 'w').write('\n'.join(L) + '\n')


def load_cfg(path):
    spec = importlib.util.spec_from_file_location('cfg', path)
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


if __name__ == '__main__':
    cfg = load_cfg(sys.argv[1])
    d = Dis(cfg)
    d.trace([(a, (True, True, True)) for a in cfg.ENTRIES])
    d.trace([(a, (True, True, True)) for a in d.tables()])
    # weak entries (run-time log): keep only those that trace cleanly
    import copy as _c
    rej = 0
    for a, s in getattr(cfg, 'ENTRIES_STATE', []):
        if a in d.code or a in d.owner:
            continue
        t = _c.copy(d)
        t.code, t.owner, t.inline = dict(d.code), dict(d.owner), dict(d.inline)
        t.refs, t.indirect, t.warn = set(d.refs), list(d.indirect), []
        t.trace([(a, s)])
        if t.warn:
            rej += 1
        else:
            d = t
    print('weak entries rejected: %d' % rej)
    # speculative pass: gaps that decode cleanly and join known code
    spec = []
    for lo, hi in getattr(cfg, 'SPECULATE', []):
        changed = True
        while changed:
            changed = False
            cov = set()
            for x, v in d.code.items():
                cov.update(range(x, x + v[0]))
            for x, v in d.inline.items():
                cov.update(range(x, x + v[0]))
            a = lo
            while a < hi:
                if a in cov or d.byte(a) in (0, None) or any(s0 <= a < e0 for s0, e0 in getattr(cfg, 'DATA', [])):
                    a += 1
                    continue
                win = [d.byte(x) for x in range(a, a + 12) if d.byte(x) is not None]
                if sum(1 for b in win if 33 <= (b & 0x7F) < 127) >= 10:
                    a += 1
                    continue
                t = _c.copy(d)
                t.code, t.owner, t.inline = dict(d.code), dict(d.owner), dict(d.inline)
                t.refs, t.indirect, t.warn = set(d.refs), list(d.indirect), []
                before = set(d.code)
                t.trace([(a, (True, True, True))])
                new = [x for x in t.code if x not in before]
                ok = not t.warn and len(new) >= 3 and all(
                    t.code[x][1] not in ('BRK', 'COP', 'WDM', 'STP', 'WAI', 'XCE') for x in new)
                joins = ok and any(
                    (t.code[x][1] in ('JSR', 'JMP') and t.code[x][3] in before) or
                    (t.code[x][2].startswith('abs') and 0xC000 <= t.code[x][3] < 0xD000) for x in new)
                if ok and joins:
                    d = t
                    spec.append(a)
                    changed = True
                    break
                a += 1
    d.spec = spec
    print('speculative entries: %d' % len(spec))
    Out(d).run(sys.argv[2])
    cov = sum(v[0] for v in d.code.values())
    print('code bytes %d of %d, %d warnings' % (cov, d.size, len(d.warn)))
    for w in d.warn:
        print('  warn', w)
    for a, t in d.indirect:
        print('  indirect %04X %s' % (a, t))
