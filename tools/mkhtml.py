# AEPCC.S + Merlin listing -> a browsable HTML (addresses, bytes, links)
import re, html, sys, importlib.util
src, lst, cfgp, out, title = sys.argv[1:6]
L = open(src, encoding='latin-1').read().split('\n')
spec = importlib.util.spec_from_file_location('cfg', cfgp); cfg = importlib.util.module_from_spec(spec); spec.loader.exec_module(cfg)
blocks = getattr(cfg, 'BLOCKS', {}); names = getattr(cfg, 'LABELS', {})
info = {}
for l in open(lst, encoding='latin-1'):
    p = l.split('|')
    if len(p) < 8: continue
    m = re.match(r'\s*\d+\s+\S+\s+(\d+)', p[1]);
    a = re.search(r'([0-9A-F]{2})/([0-9A-F]{4})(?:\s*:\s*([0-9A-F ]+?))?\s*$', p[6])
    if m and a: info[int(m.group(1))] = (a.group(2), (a.group(3) or '').strip())
defs = {}
for i, l in enumerate(L, 1):
    m = re.match(r'^([A-Za-z_][A-Za-z0-9_]*)\b', l)
    if m and not l.startswith('*'):
        defs.setdefault(m.group(1), i)
idre = re.compile(r'\b([A-Za-z_][A-Za-z0-9_]*)\b')
OPS = set('LDA STA LDX STX LDY STY JMP JSR JML JSL BEQ BNE BCC BCS BMI BPL BVC BVS BRA BRL ADC SBC AND ORA EOR CMP CPX CPY BIT INC DEC ASL LSR ROL ROR STZ TSB TRB HEX ASC DFB DW DA EQU ORG DSK PEA PEI MVN MVP REP SEP MX A X Y S'.split())
def link(t):
    def r(m):
        w = m.group(1)
        if w in defs and w.upper() not in OPS:
            return '<a href="#%s">%s</a>' % (w, w)
        return w
    return idre.sub(r, t)
rows = []
for i, l in enumerate(L, 1):
    ad, by = info.get(i, ('', ''))
    if l.startswith('*'):
        rows.append('<tr class="c"><td></td><td></td><td>%s</td></tr>' % html.escape(l))
        continue
    code, sep, com = l.partition(';')
    if code.startswith(' ASC') or ' ASC ' in code:
        code, sep, com = l, '', ''
    m = re.match(r'^([A-Za-z_][A-Za-z0-9_]*)', code)
    lab = ''
    if m:
        n = m.group(1); lab = n
        rest = code[len(n):]
        cell = '<span class="l" id="%s">%s</span>%s' % (n, n, link(html.escape(rest)))
    else:
        cell = link(html.escape(code))
    if sep:
        cell += '<span class="k">;%s</span>' % html.escape(com)
    rows.append('<tr><td class="a">%s</td><td class="b">%s</td><td>%s</td></tr>' % (ad, by[:24], cell))
idx = []
for a in sorted(names):
    n = names[a]
    if n in defs:
        note = blocks.get(a, '').split('\n')[0]
        idx.append('<li><a href="#%s">$%04X %s</a><div>%s</div></li>' % (n, a, n, html.escape(note)))
page = """<!DOCTYPE html><html><head><meta charset="utf-8"><title>%s</title><style>
body{margin:0;font:13px/1.35 Menlo,Consolas,monospace;color:#1b1b1b;background:#fbfaf7}
#side{position:fixed;top:0;left:0;bottom:0;width:330px;overflow:auto;border-right:1px solid #ddd;background:#f3f1ec;padding:8px}
#side h1{font-size:14px;margin:4px 0 6px} #side input{width:95%%;margin-bottom:6px}
#side ul{list-style:none;padding:0;margin:0} #side li{margin:0 0 5px} #side li div{color:#666;font-size:11px}
#main{margin-left:350px;padding:8px}
table{border-collapse:collapse} td{padding:0 8px 0 0;white-space:pre;vertical-align:top}
td.a{color:#888} td.b{color:#a0a0a0;font-size:11px}
tr.c td{color:#2f6f3e} .l{font-weight:bold;color:#7a2f00} .k{color:#2f6f3e}
a{color:#0b4fa8;text-decoration:none} a:hover{text-decoration:underline} :target{background:#ffe9a8}
.note{color:#a00;font-size:11px;margin-bottom:6px}
</style></head><body>
<div id="side"><h1>%s</h1><div class="note">Private: Applied Engineering's code, for study only. Do not publish.</div>
<input id="q" placeholder="filter names..." oninput="f()"><ul id="ix">%s</ul></div>
<div id="main"><table>%s</table></div>
<script>function f(){var q=document.getElementById('q').value.toLowerCase();
for(const li of document.querySelectorAll('#ix li')){li.style.display=li.textContent.toLowerCase().includes(q)?'':'none'}}</script>
</body></html>""" % (title, title, '\n'.join(idx), '\n'.join(rows))
open(out, 'w').write(page)
print(len(rows), 'lines,', len(idx), 'named routines')
