import sys; sys.path.insert(0,'.')
import importlib, icons; importlib.reload(icons)
from PIL import Image
S=6; names=('APP','TOOLS','LAUNCH','DISK','F35','F525'); CW=32*S+20
W=Image.new('RGB',(len(names)*CW,20*S+80),(100,100,170))
EVEN=[(0,0,0),(255,0,0),(0,200,0),(255,255,255)]
ODD=[(0,0,0),(0,0,255),(255,255,0),(255,255,255)]
def blit(rows,ox,oy,s):
    h=s//2 or 1
    for y,r in enumerate(rows):
        for x,c in enumerate(r):
            if c==' ': continue
            v=icons.COLOURS[c]
            W.paste(EVEN[v>>2],(ox+x*s,oy+y*s,ox+x*s+h,oy+y*s+s))
            W.paste(ODD[v&3],(ox+x*s+h,oy+y*s,ox+x*s+s,oy+y*s+s))
for i,n in enumerate(names):
    blit(getattr(icons,n),i*CW+10,10,S)
    blit(icons.SMALL[n],i*CW+10,20*S+20,4)
W.save('/tmp/icons_preview.png')
