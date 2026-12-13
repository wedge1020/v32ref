#!/usr/bin/env python3
"""imgdiff.py A B: count the pixels that differ between two 640x360 screenshots, PPM (v32shot) or PNG (v32sim),
and give the box around them. Python 3 standard library only (v32sim chapter 17)."""
import zlib,struct,sys
def ppm(p):
    d=open(p,'rb').read(); parts=d.split(b'\n',3); w,h=map(int,parts[1].split()); return parts[3]
def png(p):
    d=open(p,'rb').read(); i=8; idat=b''
    while i<len(d):
        l=struct.unpack('>I',d[i:i+4])[0]; t=d[i+4:i+8]; c=d[i+8:i+8+l]
        if t==b'IHDR': w,h,bd,ct=struct.unpack('>IIBB',c[:10])
        if t==b'IDAT': idat+=c
        i+=12+l
    raw=zlib.decompress(idat); bpp={2:3,6:4}[ct]; stride=w*bpp; out=bytearray(); prev=bytearray(stride); p=0
    for y in range(h):
        f=raw[p]; p+=1; line=bytearray(raw[p:p+stride]); p+=stride
        for x in range(stride):
            a=line[x-bpp] if x>=bpp else 0; b=prev[x]; c=prev[x-bpp] if x>=bpp else 0
            if f==1: line[x]=(line[x]+a)&255
            elif f==2: line[x]=(line[x]+b)&255
            elif f==3: line[x]=(line[x]+(a+b)//2)&255
            elif f==4:
                pp=a+b-c; pa,pb,pc=abs(pp-a),abs(pp-b),abs(pp-c)
                pr=a if pa<=pb and pa<=pc else (b if pb<=pc else c); line[x]=(line[x]+pr)&255
        out+= bytes(v for i in range(0,stride,bpp) for v in line[i:i+3]); prev=line
    return bytes(out)
def load(p): return ppm(p) if p.endswith('.ppm') else png(p)
a=load(sys.argv[1]); b=load(sys.argv[2])
d=[i//3 for i in range(0,len(a),3) if a[i:i+3]!=b[i:i+3]]
if d:
    xs=[i%640 for i in d]; ys=[i//640 for i in d]
    print(len(d),'differ, in x %d..%d y %d..%d'%(min(xs),max(xs),min(ys),max(ys)))
else: print('identical')
