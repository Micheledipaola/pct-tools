"""A tiny two-pass 65C02 assembler on top of py65's instruction encoder.

Source lines:   [label:] [OPCODE operand] [; comment]
Directives:     .org $1000   .byte 1,$02,"text"   .word label,$1234
                .text "len-prefixed"   (Pascal string: length byte + text)
                label = expression  (constants)
Expressions:    labels, $hex, decimal, + - , <expr (low byte), >expr (high)
"""
import re, sys
from py65.devices.mpu65c02 import MPU
from py65.assembler import Assembler

_asm = Assembler(MPU())


def _val(expr, syms, pc, strict):
    expr = expr.strip()
    lo = hi = False
    if expr.startswith('<'):
        lo, expr = True, expr[1:]
    elif expr.startswith('>'):
        hi, expr = True, expr[1:]
    total = 0
    for sign, tok in re.findall(r'([+-]?)\s*([^+\-\s]+)', expr):
        if tok == '*':
            v = pc
        elif tok.startswith('$'):
            v = int(tok[1:], 16)
        elif tok.isdigit():
            v = int(tok)
        elif tok in syms:
            v = syms[tok]
        elif strict:
            raise ValueError('undefined: ' + tok)
        else:
            v = 0x1000
        total += -v if sign == '-' else v
    if lo:
        total &= 0xff
    if hi:
        total = (total >> 8) & 0xff
    return total


def _split_args(s):
    out, cur, q = [], '', False
    for ch in s:
        if ch == '"':
            q = not q
        if ch == ',' and not q:
            out.append(cur)
            cur = ''
        else:
            cur += ch
    out.append(cur)
    return [a.strip() for a in out if a.strip()]


def assemble(src):
    lines = []
    for raw in src.splitlines():
        line = raw.split(';', 1)[0] if '"' not in raw else raw
        if '"' in raw:                     # keep ; inside strings
            q = False
            for i, ch in enumerate(raw):
                if ch == '"':
                    q = not q
                if ch == ';' and not q:
                    line = raw[:i]
                    break
            else:
                line = raw
        lines.append(line.rstrip())
    syms = {}
    for strict in (False, True, True):
        pc = 0
        out = {}
        for line in lines:
            if not line.strip():
                continue
            m = re.match(r'^\s*([A-Za-z_][\w]*)\s*=\s*(.+)$', line)
            if m:
                syms[m.group(1)] = _val(m.group(2), syms, pc, strict)
                continue
            m = re.match(r'^([A-Za-z_][\w]*):\s*(.*)$', line.strip())
            body = line.strip()
            if m:
                syms[m.group(1)] = pc
                body = m.group(2).strip()
            if not body:
                continue
            parts = body.split(None, 1)
            op = parts[0].upper()
            arg = parts[1] if len(parts) > 1 else ''
            data = []
            if op == '.ORG':
                pc = _val(arg, syms, pc, strict)
                continue
            elif op == '.BYTE':
                for a in _split_args(arg):
                    if a.startswith('"'):
                        data += list(a[1:-1].encode())
                    else:
                        data.append(_val(a, syms, pc, strict) & 0xff)
            elif op == '.TEXT':
                t = arg.strip()[1:-1].encode()
                data = [len(t)] + list(t)
            elif op == '.WORD':
                for a in _split_args(arg):
                    v = _val(a, syms, pc, strict)
                    data += [v & 0xff, (v >> 8) & 0xff]
            elif op == '.FILL':
                n, v = [_val(a, syms, pc, strict) for a in _split_args(arg)]
                data = [v] * n
            else:
                # substitute expressions in the operand
                def sub(mm):
                    return '$%04X' % (_val(mm.group(0), syms, pc, strict) & 0xffff)
                a2 = arg
                if a2.strip().upper() == 'A':
                    a2 = 'A'
                elif a2:
                    imm = a2.startswith('#')
                    core = a2[1:] if imm else a2
                    mm = re.match(r'^(\()?([^,)]+)(.*)$', core)
                    pre, expr, post = mm.group(1) or '', mm.group(2), mm.group(3)
                    v = _val(expr, syms, pc, strict) & 0xffff
                    zp_ok = expr.strip().startswith('$') and len(expr.strip()) <= 3
                    if imm:
                        a2 = '#$%02X' % (v & 0xff)
                    elif zp_ok or (pre == '(' and post.endswith(',X)') is False and post.startswith('),Y')):
                        a2 = pre + '$%02X' % v + post if v < 0x100 else pre + '$%04X' % v + post
                    else:
                        a2 = pre + '$%04X' % v + post
                stmt = (op + ' ' + a2).strip()
                enc = _asm.assemble(stmt, pc)
                if enc is None:
                    raise ValueError('cannot assemble: %r (%s)' % (stmt, line))
                data = enc
            for b in data:
                out[pc] = b & 0xff
                pc += 1
    return out, syms


def image(out, start, end):
    return bytes(out.get(a, 0) for a in range(start, end))


if __name__ == '__main__':
    # usage: asm6502.py source.s [output.bin]
    o, s = assemble(open(sys.argv[1]).read())
    if len(sys.argv) > 2:
        open(sys.argv[2], 'wb').write(image(o, min(o), max(o) + 1))
    else:
        print(s)
