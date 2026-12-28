"""Brings a new sound to the loudness of the one it replaces: level.py new.wav old.ogg out.ogg"""
import sys,numpy as np,soundfile as sf
def loud(x,sr):
    n=int(sr*.04); x=np.pad(x,(0,max(0,n-len(x)))); c=np.cumsum(np.r_[0,x**2]); return np.sqrt((c[n:]-c[:-n]).max()/n)
def read(f):
    x,sr=sf.read(f); return (x.mean(1) if x.ndim>1 else x),sr
def match(x,sr,target,most=8.0):
    """Louder up to the target; what no longer fits under the ceiling is rounded off, by 8 dB at most."""
    room=.95/abs(x).max(); g=target/loud(x,sr)
    if g<=room: return x*g
    lo,hi=room,room*10**(most/20)
    f=lambda k:.95*np.tanh(x*k/.95)/np.tanh(abs(x).max()*k/.95)
    for _ in range(24):
        m=(lo+hi)/2
        if loud(f(m),sr)<target: lo=m
        else: hi=m
    return f(lo)
if __name__=="__main__":
    x,sr=read(sys.argv[1]); o,s2=read(sys.argv[2]); t=loud(o,s2)
    y=match(x,sr,t*10**(-1.5/20)); sf.write(sys.argv[3],y,sr,format='OGG',subtype='VORBIS')
    print(sys.argv[3].split('/')[-1],'%.2fs was %.2fs'%(len(y)/sr,len(o)/s2),'loud vs old %+.1f'%(20*np.log10(loud(y,sr)/t)))
