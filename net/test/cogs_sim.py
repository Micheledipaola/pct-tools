#!/usr/bin/env python3
"""PCTPKT.COM on a simulated 8086 with a simulated CoGS card behind Ether.
Follows the CoGS Technical Reference (link layer, NETINFO, chapter 9): on
Wi-Fi the PC and the card share one MAC; the DHCP server gives one address
per client, so a client that looks like the card gets the card's address.
Usage: cogs_sim.py [PCTPKT.COM]     needs: pip install unicorn"""
import os, struct, sys
from unicorn import Uc, UC_ARCH_X86, UC_MODE_16, UC_HOOK_INSN, UC_HOOK_INTR, UcError
from unicorn.x86_const import *

COM = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'PCTPKT.COM')
SEG, APP, STUB = 0x1000, 0x3000, 0x0800
REAL = bytes.fromhex('28cdc1112233'); WIRE = bytes.fromhex('06a2c1112233')
CARD_IP, PC_IP = bytes([192,168,1,50]), bytes([192,168,1,77])

def csum(b):
    s = sum(struct.unpack('!%dH' % (len(b)//2), b))
    while s >> 16: s = (s & 0xffff) + (s >> 16)
    return ~s & 0xffff

class Card:
    def __init__(self, wifi, poll=True, busy=0):
        self.wifi, self.pollfw, self.busy = wifi, poll, busy
        self.rx = bytearray(); self.tx = bytearray(); self.q = []; self.sync = 0
        self.open = None; self.gs_ip = bytes(4); self.sent = []; self.log = []; self.hi = 0
        self.mac = REAL if wifi else WIRE
    def reply(self, op, pl): self.rx += bytes([op]) + struct.pack('<H', len(pl)) + pl
    def wr(self, r, v):
        if r == 4:
            if v & 8: self.tx.clear(); self.sync += 1
            if v & 4: self.rx.clear()
        elif r == 0:
            self.tx.append(v)
            if len(self.tx) >= 3 and len(self.tx) == 3 + (self.tx[1] | self.tx[2] << 8):
                f = bytes(self.tx); self.tx.clear(); self.cmd(f[0], f[3:])
    def rd(self, r):
        if r == 0:
            assert self.rx, 'DATA popped with nothing queued'
            return self.rx.pop(0)
        if r == 1: return 0x50 | (0x80 if self.rx else 0)
        if r == 2: self.hi = len(self.rx) >> 8; return len(self.rx) & 255
        if r == 3: return self.hi
        if r == 4: return min(len(self.q), 255) if self.pollfw else 0
        return {5: 0xA2, 6: 5, 10: self.sync & 255}.get(r, 0)
    def cmd(self, op, pl):
        self.log.append(op)
        if op == 0x40:
            if pl[0] & 0x80 and not self.pollfw: return self.reply(0xC0, b'\x0a')
            if self.busy: self.busy -= 1; return self.reply(0xC0, b'\x0f')
            self.open = pl[0]; self.reply(0xC0, b'\0')
        elif op == 0x08:
            ssid = b'casa' if self.wifi else b''
            self.reply(0x88, b'\x02' + CARD_IP + bytes([255,255,255,0]) + bytes([192,168,1,1])*2 + bytes(4) + self.mac
                       + b'\xd0' + bytes([len(ssid)]) + ssid + b'\1\x80' + self.gs_ip)
        elif op == 0x43: self.gs_ip = pl; self.reply(0xC3, b'\0')
        elif op == 0x44: self.reply(0xC4, self.q.pop(0) if self.q else b'')
        elif op == 0x41: self.sent.append(pl); self.net(pl)
        elif op == 0x42: self.open = None; self.reply(0xC2, b'\0')
    def inbound(self, f):
        """what the card passes to the host"""
        dst, et = f[:6], f[12:14]
        if self.wifi and et == b'\x08\0' and dst != b'\xff'*6:
            if f[30:34] == CARD_IP or dst != REAL: return
            if self.gs_ip != bytes(4) and f[30:34] != self.gs_ip: return
        if not self.wifi and dst not in (WIRE, b'\xff'*6): return
        if self.open & 0x80: self.q.append(f)
        else: self.reply(0x96, f)
    def net(self, f):
        """the router: DHCP and ARP"""
        assert f[6:12] == self.mac, 'Ethernet source is not the NETINFO MAC'
        if f[12:14] == b'\x08\x06' and f[21] == 1 and f[38:42] == bytes([192,168,1,1]):
            gw = bytes.fromhex('aabbccddeeff')
            self.inbound(f[6:12] + gw + f[12:21] + b'\2' + gw + f[38:42] + f[22:32])
        if f[12:14] == b'\x08\0' and f[23] == 17 and f[36:38] == b'\0\x43':
            assert csum(f[14:34]) == 0, 'IP checksum'
            n = struct.unpack('!H', f[16:18])[0]; u = struct.unpack('!H', f[38:40])[0]
            assert n == u + 20 and n + 14 <= len(f), 'lengths'
            b = f[42:]; o = {}; i = 240
            while b[i] != 255:
                if b[i] == 0: i += 1; continue
                o[b[i]] = b[i+2:i+2+b[i+1]]; i += 2 + b[i+1]
            assert i < u - 8, 'options past the UDP length'
            ident = o.get(61, b'\1' + b[28:34])
            ip = CARD_IP if ident == b'\1' + REAL else PC_IP
            r = bytes([2]) + b[1:16] + ip + b[20:236] + b[236:240] + bytes([53,1,5 if o[53] == b'\3' else 2, 255])
            bc = b[10] & 0x80
            r += bytes(300 - len(r))
            ih = struct.pack('!BBHHHBBH4s4s', 0x45, 0, 28+len(r), 1, 0, 64, 17, 0, bytes([192,168,1,1]), b'\xff'*4 if bc else ip)
            ih = ih[:10] + struct.pack('!H', csum(ih)) + ih[12:]
            self.dhcp = (b[28:34], ident, ip, bc)
            self.inbound((b'\xff'*6 if bc else b[28:34]) + bytes.fromhex('aabbccddeeff0800') + ih + struct.pack('!HHHH', 67, 68, 8+len(r), 0x1234) + r)

class PC:
    def __init__(self, card, args=b''):
        self.c = card; self.out = ''; self.lin = bytearray(7); self.got = []; self.rc = None
        self.hold = self.holds = self.loose = self.up = 0
        u = self.u = Uc(UC_ARCH_X86, UC_MODE_16); u.mem_map(0, 0x110000)
        u.mem_write(SEG*16 + 0x100, open(COM, 'rb').read())
        u.mem_write(SEG*16 + 0x80, bytes([len(args)]) + args + b'\r')
        # receiver upcall at STUB:0: AX=0 -> ES:DI = APP:4000; AX=1 -> a mark
        u.mem_write(STUB*16, bytes.fromhex('0bc0750ab80030 8ec0bf0040cb90 2e890e0001cb'.replace(' ', '')))
        u.mem_write(STUB*16 + 0x200, b'\xcf')         # the old INT 08: IRET
        u.mem_write(0x20, struct.pack('<HH', 0x200, STUB))
        u.hook_add(UC_HOOK_INSN, self.pin, None, 1, 0, UC_X86_INS_IN)
        u.hook_add(UC_HOOK_INSN, self.pout, None, 1, 0, UC_X86_INS_OUT)
        u.hook_add(UC_HOOK_INTR, self.intr)
        for r in (UC_X86_REG_CS, UC_X86_REG_DS, UC_X86_REG_ES, UC_X86_REG_SS): u.reg_write(r, SEG)
        u.reg_write(UC_X86_REG_SP, 0xFFFE); self.run(SEG, 0x100)
    def run(self, cs, ip):
        self.stop = False; self.u.reg_write(UC_X86_REG_CS, cs)
        self.u.emu_start(cs*16 + ip, 0x7FFF0, count=5_000_000)
    def pin(self, u, port, size, _):
        if port == 0x316: return 4
        if 0x300 <= port < 0x310 and self.up and not self.hold: self.loose += 1
        return self.c.rd(port & 15) if 0x300 <= port < 0x310 else 0xff
    def pout(self, u, port, size, v, _):
        if port == 0x317: self.hold = v; self.holds += v; self.up = 1
        if 0x300 <= port < 0x310 and self.up and not self.hold: self.loose += 1   # outside an exchange
        if 0x300 <= port < 0x310: self.c.wr(port & 15, v)
        elif 0x310 <= port < 0x316: self.lin[port & 7] = v
        elif port == 0x316:
            a = int.from_bytes(self.lin[:3], 'little'); n = self.lin[3] | self.lin[4] << 8; r = self.lin[5]
            for i in range(n):
                if v == 1: u.mem_write(a+i, bytes([self.c.rd(r)]))
                else: self.c.wr(r, u.mem_read(a+i, 1)[0])
    def intr(self, u, n, _):
        ah = u.reg_read(UC_X86_REG_AX) >> 8; al = u.reg_read(UC_X86_REG_AX) & 255
        dx = u.reg_read(UC_X86_REG_DX); ds = u.reg_read(UC_X86_REG_DS)
        if n != 0x21: raise RuntimeError('int %02x' % n)
        if ah == 9:
            a = ds*16 + dx
            while (c := u.mem_read(a, 1)[0]) != 0x24: self.out += chr(c); a += 1
        elif ah == 2: self.out += chr(dx & 255)
        elif ah == 0x35:
            o, s = struct.unpack('<HH', u.mem_read(al*4, 4)); u.reg_write(UC_X86_REG_BX, o); u.reg_write(UC_X86_REG_ES, s)
        elif ah == 0x25: u.mem_write(al*4, struct.pack('<HH', dx, ds))
        elif ah in (0x31, 0x4C): self.rc = (ah, al); u.emu_stop()
    def call(self, vec, **r):
        """INT vec, from APP, back to a HLT-like stop address"""
        u = self.u; o, s = struct.unpack('<HH', u.mem_read(vec*4, 4))
        u.reg_write(UC_X86_REG_SS, APP); sp = 0x3000
        u.mem_write(APP*16 + sp - 6, struct.pack('<HHH', 0xFFF0, 0x7000, 0x0202)); u.reg_write(UC_X86_REG_SP, sp - 6)
        for k in ('ds', 'es'): u.reg_write(getattr(__import__('unicorn.x86_const', fromlist=['x']), 'UC_X86_REG_' + k.upper()), APP)
        for k, v in r.items(): u.reg_write(getattr(__import__('unicorn.x86_const', fromlist=['x']), 'UC_X86_REG_' + k.upper()), v)
        self.u.mem_write(STUB*16 + 0x100, b'\0\0')
        u.reg_write(UC_X86_REG_CS, s); u.emu_start(s*16 + o, 0x7FFF0, count=5_000_000)
        assert (u.reg_read(UC_X86_REG_CS), u.reg_read(UC_X86_REG_IP)) == (0x7000, 0xFFF0), 'did not return'
        return u.reg_read(UC_X86_REG_EFLAGS) & 1
    def access(self, typ):
        self.u.mem_write(APP*16, typ)
        assert not self.call(0x60, ax=0x0201, bx=0xFFFF, dx=0, cx=len(typ), si=0, es=STUB, di=0), 'access_type'
    def mac(self):
        assert not self.call(0x60, ax=0x0600, bx=1, cx=6, di=0x100); return bytes(self.u.mem_read(APP*16 + 0x100, 6))
    def send(self, f):
        self.u.mem_write(APP*16 + 0x1000, f); self.u.mem_write(APP*16 + 0x4000, bytes(1600))
        assert not self.call(0x60, ax=0x0400, cx=len(f), si=0x1000), 'send_pkt'
        assert bytes(self.u.mem_read(APP*16 + 0x1000, len(f))) == f, "the program's own packet was changed"
        return self.recv()
    def recv(self):
        n, = struct.unpack('<H', self.u.mem_read(STUB*16 + 0x100, 2)); return bytes(self.u.mem_read(APP*16 + 0x4000, n))

def dhcp(mac, kind, opt=b'', pad=300):
    b = bytes([1,1,6,0]) + b'\xde\xad\xbe\xef' + bytes(20) + mac + bytes(202) + bytes.fromhex('63825363') + bytes([53,1,kind]) + opt + b'\xff'
    b += bytes(max(0, pad - len(b)))
    ih = struct.pack('!BBHHHBBH4s4s', 0x45, 0, 28+len(b), 7, 0, 64, 17, 0, bytes(4), b'\xff'*4); ih = ih[:10] + struct.pack('!H', csum(ih)) + ih[12:]
    return b'\xff'*6 + mac + b'\x08\0' + ih + struct.pack('!HHHH', 68, 67, 8+len(b), 0xBEEF) + b
def arp(mac, ip): return b'\xff'*6 + mac + bytes.fromhex('08060001080006040001') + mac + ip + bytes(6) + bytes([192,168,1,1]) + bytes(18)

def scenario(name, wifi, **k):
    opt = k.pop('opt', b''); pad = k.pop('pad', 300)
    c = Card(wifi, **k); p = PC(c)
    assert p.rc == (0x31, 0), p.out
    p.access(b'\x08\0'); p.access(b'\x08\x06'); m = p.mac()
    assert m == c.mac, 'MAC'
    for kind in (1, 3):
        r = p.send(dhcp(m, kind, opt, pad))
        assert r, 'no DHCP answer'
        assert r[70:76] == m, 'chaddr not put back'
        ip = r[58:62]
    assert ip == PC_IP, "the lease is the card's own address %s" % '.'.join(map(str, ip))
    r = p.send(arp(m, ip)); assert r[12:14] == b'\x08\x06' and r[21] == 2, 'no ARP reply'
    assert c.gs_ip == PC_IP, 'LINK_IP not sent'
    n = c.log.count(0x43); p.send(arp(m, ip)); assert c.log.count(0x43) == n, 'LINK_IP sent twice'
    # unicast to the PC arrives (through the timer), also to the card's own client it does not
    f = m + bytes.fromhex('aabbccddeeff0800') + bytes([0x45,0,0,40,0,0,0,0,64,6,0,0,1,1,1,1]) + PC_IP + bytes(26)
    c.inbound(f); p.call(8); assert p.recv() == f, 'unicast lost'
    if wifi:
        x = bytearray(dhcp(REAL, 5)); x[36:38] = b'\0\x44'; x[42] = 2
        c.inbound(bytes(x)); p.call(8); assert not p.recv(), "the card's own DHCP answer passed on"
    assert p.holds and not p.loose and not p.hold, f'{p.loose} accesses outside an exchange (port 317)'
    print('ok  ', name, '|', p.out.split('\n')[2].strip())

if __name__ == '__main__':
    fail = 0
    for a in (('Wi-Fi, stock DHCP client', True, {}), ('Wi-Fi, client identifier present', True, dict(opt=b'\x3d\x07\x01' + REAL)),
              ('Wi-Fi, no room after the end mark', True, dict(pad=0)), ('Wi-Fi, odd length', True, dict(pad=0, opt=b'\x0c\x02ab')),
              ('Wi-Fi, no free queue twice', True, dict(busy=2)), ('Wi-Fi, firmware before 1.26', True, dict(poll=False)),
              ('wired port', False, {})):
        try: scenario(a[0], a[1], **a[2])
        except (AssertionError, UcError, RuntimeError) as e: fail += 1; print('FAIL', a[0], '|', e)
    sys.exit(fail != 0)
