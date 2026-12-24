#!/usr/bin/env python3
"""mkgeos.py PACKAGE.zip OUTDIR : a small PC/GEOS (FreeGEOS) for the PC
Transporter: the desktop (GeoManager) with a few small programs, the CGA
driver and the INT 33h mouse (PCTMOUSE). PACKAGE.zip is a non-EC
"pcgeos-ensemble_nc.zip" release of github.com/bluewaysw/pcgeos (Apache
License 2.0); its files are in GFS.IMG (format: Tools/gfs/gfs.h there), too
big for the PC's 32 MB disks, so only what is needed comes out."""
import os, re, shutil, struct, sys, zipfile
Z = zipfile.ZipFile(sys.argv[1]); out = sys.argv[2]
ROOT = [n for n in Z.namelist() if n.endswith('BOOT/GFS.IMG')][0][:-len('BOOT/GFS.IMG')]
d = Z.read(ROOT + 'BOOT/GFS.IMG'); KERNEL = Z.read(ROOT + 'BOOT/SYSTEM/GEOS.GEO'); SIG = KERNEL[:4]

def ent(o):
    e=d[o:o+53]; return dict(long=e[:32].split(b'\0')[0].decode('cp437'),dos=e[32:43],attr=e[43],data=struct.unpack('<I',e[44:48])[0],size=struct.unpack('<I',e[48:52])[0],type=e[52],o=o)
def dn(b): n=b[:8].decode('cp437').rstrip(); x=b[8:].decode('cp437').rstrip(); return n+('.'+x if x else '')
def ext(o): return d[o:o+238]
def hdr(x):   # ext attrs -> 256-byte GEOS file header
    ln=x[:32]; p=44
    typ,fl=struct.unpack('<HH',x[p:p+4]); rest=x[p+4:]
    rel,prot,tok,cre=rest[:8],rest[8:12],rest[12:18],rest[18:24]; notes=rest[24:124]; notice=rest[124:156]; created=rest[156:160]; desk=rest[160:176]
    h=SIG+ln+bytes(4)+struct.pack('<HH',typ,fl)+rel+prot+tok+cre+notes+notice+created+bytes(8)+desk+bytes(28)
    assert len(h)==256; return h
def walk(e,path,f):
    o,n=e['data'],e['size']; x=o+53*n
    for i in range(n):
        c=ent(o+53*i); c['x']=x+238*i; c['path']=path
        if c['long'] in ('.','..'): continue
        f(c)
        if c['attr']&0x10: walk(c,path+'/'+dn(c['dos']),f)
shutil.rmtree(out, ignore_errors=True)
drop=('HTML4PAR','PDF','PS2PDF','WEBPLIB','SVGLIB','WFWLIB','COOKIES','FTPLIB','INETMSG','MAILHUB','MAILPOP3','MAILSMTP','BBXMLIB','IDIALC','SITELIST','RESOLVER','SSL','CDAUDIO','WMLIB','CONVIEW','PNGLIB','IJGJPEG','FJPEG','MINIZIP','ISUI','BMPTOOLS',
# C code for the 386, which nothing here needs
'BASICDB','COMPRESS','DIRLIST','EXTGRAPH','EXTUI','FFILE','FLLLIB','GIFLIB','IBMS','ICMTOOL','RSFTOOL','SSTOR','THUMBDB','TREPLIB','ZLIB')
# (left out: Preferences, whose C code is for the 386 too, and the
# Calculator, whose sums come out wrong here: 9-4 = 0)
apps=('CLOCK','SOLI','TEDIT')
keep=[]
def f(c):
    p=c['path'][3:]; n=dn(c['dos']); b=n.split('.')[0]
    if c['attr']&0x10: return
    ok=False
    if p=='/SYSTEM': ok=b not in drop
    elif p in('/SYSTEM/SWAP','/SYSTEM/TASK'): ok=True
    elif p=='/SYSTEM/FS': ok=b in('MS4','MS3','DRI')
    elif p=='/SYSTEM/KBD': ok=b in('KBD','KBD_IT','KBDIT','ITALIAN') or 'IT' in b
    elif p=='/SYSTEM/MOUSE': ok=b in('GENMOUSE','MSBUS','MSYS','KBMOUSE')
    elif p=='/SYSTEM/VIDEO': ok=b in('CGA','VIDMEM')
    elif p=='/SYSTEM/SYSAPPL': ok=b in('MANAGER','SETUP')
    elif p=='/PRIVDATA/SHARED' or p=='/PRIVDATA': ok=True
    elif p in('/USERDATA/FONT','/USERDATA/DECK'): ok=True
    elif p=='/SYSTEM/DISTAPPL' and b in apps: ok=True; p='/WORLD'
    if ok: keep.append((p,n,c))
walk(ent(140),'',f); tot=0
for dd in 'DESKTOP DOCUMENT DOSROOM PRIVDATA/STATE PRIVDATA/SPOOL PRIVDATA/WASTE PRIVDATA/PREF SYSTEM/PRINTER SYSTEM/SOUND SYSTEM/SAVERS SYSTEM/IMPEX SYSTEM/FONT SYSTEM/PREF SYSTEM/FILEMGR USERDATA/HELP USERDATA/BACKGRND USERDATA/TEMPLATE WORLD'.split(): os.makedirs(out+'/'+dd,exist_ok=True)
for p,n,c in keep:
    os.makedirs(out+p,exist_ok=True); body=d[c['data']:c['data']+c['size']]
    if c['type']: body=hdr(ext(c['x']))+body
    open(out+p+'/'+n,'wb').write(body); tot+=len(body)
open(out+'/SYSTEM/GEOS.GEO','wb').write(KERNEL)
os.replace(out+'/PRIVDATA/SHARED/TOKEN_DA.000',out+'/PRIVDATA/TOKEN_DA.000'); os.rmdir(out+'/PRIVDATA/SHARED')
for n in ('LOADER.EXE','GEOS.STR','LICENSE.TXT','VERSION.TXT'): open(out+'/'+n,'wb').write(Z.read(ROOT+'SETUP/ACTIVATE/'+n))
print(len(keep),'files',tot,'bytes')

# every library a program or a library asks for must have come out too: the
# names are in the geode's header (14 bytes each, from 158h; how many at 14Ch)
geo={}
for r,_,fs in os.walk(out):
    for n in fs:
        if n.endswith('.GEO'):
            b=open(r+'/'+n,'rb').read(); k=struct.unpack('<H',b[0x14C:0x14E])[0]
            geo[b[0x12C:0x134].rstrip().lower()]=(n,[b[0x158+14*i:0x160+14*i].rstrip().lower() for i in range(k)] if k<=40 else [])
for n,l in geo.values():
    for x in l:
        if x not in geo and x!=b'geos': print('note:',n,'asks for the library',x.decode('cp437'),'which is left out')

# ---- for the V30 ----
# The kernel is built with SUPPORT_32BIT_DATA_REGS: its thread switch saves
# the 386's registers, which a V30 does not have (it does not even trap: it
# runs on into garbage). The same bytes with 16-bit registers, the frame on
# the stack (ThreadBlockState) staying as it is.
X=bytes.fromhex
def patch(path,pairs):
    b=open(out+path,'rb').read()
    for old,new,n in pairs:
        old,new=X(old),X(new); assert len(old)==len(new), path
        if b.count(old)!=n: sys.exit(f'{path}: {b.count(old)} places to change, not {n}: another PC/GEOS build?')
        b=b.replace(old,new)
    open(out+path,'wb').write(b)
patch('/SYSTEM/GEOS.GEO',[
    # push esi, edi, ecx, flags, edx, eax.high:ebx.high, es, fs, gs
    ('6656 6657 6651 9c 6652 668bc8 66c1c310 8bcb 66c1cb10 6651 06 0fa0 0fa8',
     '5656 5757 5151 9c 5252 eb0b'+'90'*11+'          5151 06 0690 0690',4),
    ('0690 0690 6655','0690 0690 5555',2),              # push ebp
    ('e5 6655 8b1e','e5 5555 8b1e',1),
    # and back: ebp, gs, fs, es, the high halves, edx
    ('665d 0fa9 0fa1 07 6659 66c1cb10 8bd9 66c1c310 66c1c910 66c1c810 91 66c1c010 665a',
     '5d59 5990 5990 07 5959 eb15'+'90'*21+' 5a59',1),
    # ecx, edi, esi, ds: each high half goes where the next pop writes
    ('6659 665f 665e 1f c3','59 5f5f 5e5e 1f1f c3',1)])

# ---- GEOS.INI, from the package's NET.INI ----
s=Z.read(ROOT+'BOOT/NET.INI').decode('cp437').replace('\r\n','\n')
def sec(name,kv):
    global s
    m=re.search(r'(?m)^\['+re.escape(name)+r'\]\n',s)
    if not m: s+='\n['+name+']\n'; m=re.search(r'(?m)^\['+re.escape(name)+r'\]\n',s)
    i=m.end(); n=re.search(r'(?m)^\[',s[i:]); j=i+(n.start() if n else len(s)-i); b=s[i:j]
    for k,v in kv.items():
        b=re.sub(r'(?m)^'+re.escape(k)+r' *= *(\{[^}]*\}|.*)\n','',b)
        if v is not None: b=f'{k} = {v}\n'+b
    s=s[:i]+b+s[j:]
s=re.sub(r'(?m)^;.*\n','',s)
s=re.sub(r'(?m)^[a-zA-Z.* ]+\.list = .*\n','',s)
sec('paths',{'sharedTokenDatabase':None})
sec('system',{'handles':'2500','font':None,'fs':'ms4.geo','primaryFSD':'ms4.geo','power':None,'memory':'{\nemm.geo\ndisk.geo\n}'})
sec('ui',{'execOnStartupBackground':'{\n}','background':None,'backgroundattr':None,'scheme':None,'sound':'false','screenBlanker':'false','specific':'motif.geo','specname':'Motif Redux'})
sec('motif options',{'taskBarEnabled':'false'})
sec('uiFeatures',{'defaultLauncher':'GeoManager'}); sec('uiFeatures - advanced',{'defaultLauncher':'GeoManager'})
sec('screen 0',{'device':'CGA: 640x200 Black & White','driver':'cga.geo'})
sec('mouse',{'device':'MOUSE.COM or MOUSE.SYS','driver':'genmouse.geo'})
sec('sound',{'driver':None,'device':None,'synthDriver':None,'sampleDriver':None})
sec('diskswap',{'size':'2048'})
sec('Lights Out',{'enabled':'false'})
sec('printer',{'printers':None,'numPrinters':'0','count':'0'})
open(out+'/GEOS.INI','w',encoding='cp437',newline='\r\n').write(s)
