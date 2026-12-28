"""Three ways to an older machine: 16-bit samples, 8-bit samples, and a sound chip playing the same thing."""
import numpy as np
from scipy.signal import resample_poly,butter,sosfiltfilt
from level2 import *
from math import gcd
def rate(x,a,b): g=gcd(a,b); return resample_poly(x,b//g,a//g)
def crush(x,sr,to,bits,hold):
    y=rate(x,sr,to); y=y/abs(y).max()*.98; q=2**(bits-1); y=np.round(y*q)/q
    t=np.arange(int(len(y)*sr/to))*to/sr
    return y[np.minimum(t.astype(int),len(y)-1)] if hold else np.interp(t,np.arange(len(y)),y)
def chip(x,sr,fps=60):
    """A square and a noise channel, 60 steps a second, 16 volumes, like the console did it."""
    n=sr//fps; k=max(1,int(np.ceil(len(x)/n))); x=np.pad(x,(0,k*n-len(x)))
    W=4096; tone=np.zeros(k); hz=np.zeros(k); noise=np.zeros(k); cen=np.zeros(k); fr=np.fft.rfftfreq(W,1/sr)
    for i in range(k):
        f=x[i*n:(i+1)*n]; s=abs(np.fft.rfft(f*np.hanning(n),W))**2+1e-12; s[fr<70]=0
        band=(fr<2200); p=np.argmax(s*band); near=abs(fr-fr[p])<90; share=s[near].sum()/s.sum(); e=np.sqrt((f**2).mean())
        hz[i]=max(fr[p],110); tone[i]=e*np.sqrt(share); noise[i]=e*np.sqrt(1-share); cen[i]=np.clip((s*fr).sum()/s.sum(),400,9000)
    top=max(tone.max(),noise.max()); v=lambda a:np.round(15*np.sqrt(np.clip(a/top,0,1)))/15
    v=lambda a:np.round(15*np.clip(a/top,0,1)**.8)/15
    hz=np.array([np.median(hz[max(0,i-1):i+2]) for i in range(k)]); hz=55*2**(np.round(12*np.log2(hz/55))/12)
    ph=np.cumsum(np.repeat(hz,n))/sr; sq=np.where(ph%1<.25,1.,-1.)
    lf=np.random.RandomState(7).choice([-1.,1.],1<<15); np_=np.cumsum(np.repeat(cen*2.2,n))/sr; ns=lf[np_.astype(int)%len(lf)]
    y=sq*np.repeat(v(tone),n)*.55+ns*np.repeat(v(noise),n)*.7
    return sosfiltfilt(butter(1,12000,'low',fs=sr,output='sos'),y)
def styles(x,sr):
    return [crush(x,sr,16000,8,False),crush(x,sr,9000,5,True),chip(x,sr)]
