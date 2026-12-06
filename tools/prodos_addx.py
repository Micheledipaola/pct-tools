# usage: prodos_addx.py image.po [/DIR/]NAME ftype auxhex datafile rforkfile
# Adds an extended ProDOS file (storage type 5): a data fork and a resource fork.
import sys,struct
img=bytearray(open(sys.argv[1],'rb').read())
parts=sys.argv[2].strip('/').upper().split('/'); name=parts[-1]; dirs=parts[:-1]
ft=int(sys.argv[3],16); aux=int(sys.argv[4],16)
data=open(sys.argv[5],'rb').read(); rsrc=open(sys.argv[6],'rb').read()
total=img[2*512+0x29]|img[2*512+0x2a]<<8; bmp=img[2*512+0x27]|img[2*512+0x28]<<8
_next=[0]
def alloc():
    for b in range(_next[0],total):
        o=bmp*512+b//8; bit=0x80>>(b%8)
        if img[o]&bit:
            img[o]&=~bit; img[b*512:b*512+512]=bytes(512); _next[0]=b+1; return b
    raise Exception("full")
def entries(key):
    b=key; first=True
    while b:
        for e in range(13):
            if first and e==0: continue
            yield b, b*512+4+e*39
        first=False; b=img[b*512+2]|img[b*512+3]<<8
def fork(d):
    """write a fork; returns (storage type, key block, blocks used)"""
    nb=max(1,(len(d)+511)//512)
    blocks=[alloc() for _ in range(nb)]
    for i,b in enumerate(blocks): img[b*512:b*512+512]=d[i*512:(i+1)*512].ljust(512,b'\0')
    if nb==1: return 1,blocks[0],1
    if nb<=256:
        ib=alloc()
        for i,b in enumerate(blocks): img[ib*512+i]=b&255; img[ib*512+256+i]=b>>8
        return 2,ib,nb+1
    mb=alloc(); used=nb+1
    for j in range(0,nb,256):
        ib=alloc(); used+=1
        img[mb*512+j//256]=ib&255; img[mb*512+256+j//256]=ib>>8
        for i,b in enumerate(blocks[j:j+256]): img[ib*512+i]=b&255; img[ib*512+256+i]=b>>8
    return 3,mb,used
key=2
for dname in dirs:
    for b,off in entries(key):
        st=img[off]>>4; nl=img[off]&15
        if st==0xD and img[off+1:off+1+nl].decode()==dname: key=img[off+17]|img[off+18]<<8; break
    else: raise Exception('no dir '+dname)
for b,off in entries(key):
    st=img[off]>>4; nl=img[off]&15
    if st and img[off+1:off+1+nl].decode()==name: raise Exception('exists')
xb=alloc()
used=1
for half,d in ((0,data),(256,rsrc)):
    st,k,u=fork(d); used+=u
    o=xb*512+half
    img[o]=st; struct.pack_into('<H',img,o+1,k); struct.pack_into('<H',img,o+3,u)
    img[o+5:o+8]=len(d).to_bytes(3,'little')
for b,off in entries(key):
    if img[off]>>4==0:
        ent=bytearray(39); ent[0]=5<<4|len(name); ent[1:1+len(name)]=name.encode()
        ent[16]=ft; struct.pack_into('<H',ent,17,xb); struct.pack_into('<H',ent,19,used)
        ent[21:24]=(512).to_bytes(3,'little'); ent[30]=0xe3; struct.pack_into('<H',ent,31,aux)
        struct.pack_into('<H',ent,37,key)
        img[off:off+39]=ent
        h=key*512+4; c=struct.unpack_from('<H',img,h+0x21)[0]; struct.pack_into('<H',img,h+0x21,c+1)
        open(sys.argv[1],'wb').write(img); print('added',sys.argv[2],'(extended)'); sys.exit()
raise Exception('dir full')
