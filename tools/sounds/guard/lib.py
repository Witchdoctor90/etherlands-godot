"""Voices and rooms for the guard: other throats out of six voices, whispers, a stone hall, and the last polish."""
import sys,pathlib,numpy as np,soundfile as sf
here=pathlib.Path(__file__).parent; sys.path[:0]=[str(here),str(here.parent)]
from scipy.signal import resample_poly,butter,sosfiltfilt,sosfilt,fftconvolve,lfilter
from level2 import loud,split,phone,match
SR=44100; W=['am_fenrir','am_michael','am_onyx','bm_daniel','bm_george','bm_lewis']
SYL=here/'syl'; RAW=here/'raw'
db=lambda v:10**(v/20)
def norm(x,top=1.0): return x*top/max(abs(x).max(),1e-9)
def tone(x,lo=0,hi=0,order=2):
    if lo: x=sosfiltfilt(butter(order,lo,'high',fs=SR,output='sos'),x)
    if hi: x=sosfiltfilt(butter(order,hi,'low',fs=SR,output='sos'),x)
    return x
def ends(x,a=.002,b=.03):
    x=x.copy(); n=max(1,int(a*SR)); m=max(1,min(len(x),int(b*SR))); x[:n]*=np.linspace(0,1,n); x[-m:]*=np.linspace(1,0,m)**1.5; return x
def to44(x,sr): return resample_poly(x,147,80) if sr==24000 else x
_c={}
def syl(kind,voice):
    """One recording cut into its syllables at the valleys between them."""
    if (kind,voice) in _c: return _c[kind,voice]
    x,sr=sf.read(SYL/f'{kind}_{voice}.wav'); x=norm(to44(x,sr),.9)
    from scipy.signal import find_peaks
    e=20*np.log10(np.sqrt(np.convolve(tone(x,100,3000)**2,np.hanning(1800)/900,'same'))+1e-4)
    cut=[0]+list(find_peaks(-e,prominence=3.5,distance=int(.09*SR))[0])
    cut.append(len(x)); out=[ends(x[a:b],.004,.02) for a,b in zip(cut,cut[1:]) if b-a>.07*SR and abs(x[a:b]).max()>.12]
    _c[kind,voice]=out; return out
def pitch(x):
    """Period and voicing every 5 ms."""
    n=int(.036*SR); hop=int(.005*SR); a,b=SR//420,SR//62; T=[];V=[]; x=np.pad(tone(x,hi=1200),(n//2,n))
    for i in range(0,len(x)-n-hop,hop):
        w=x[i:i+n]*np.hanning(n); F=np.fft.rfft(w,2*n); c=np.fft.irfft(abs(F)**2)[:n]/np.maximum(np.fft.irfft(abs(np.fft.rfft(np.hanning(n),2*n))**2)[:n],1e-3)
        k=a+np.argmax(c[a:b]*(1-.25*np.arange(b-a)/(b-a))); T.append(k); V.append(c[k]>.5*c[0] and w.std()>.004)
    T=np.array(T,float); V=np.array(V); 
    if V.any(): T=np.interp(np.arange(len(T)),np.nonzero(V)[0],T[V])
    from scipy.ndimage import median_filter
    return median_filter(T,9),V,hop
def throat(x,up=1.,form=1.,slow=1.,bend=None,shake=0.,rough=0.,rng=None):
    """The same sound from another throat: pitch, size of the head and pace each on its own (PSOLA).
    bend(t 0..1) multiplies the pitch on the way; shake is an old voice, rough a broken one."""
    rng=rng or np.random.RandomState(1); T,V,hop=pitch(x); at=lambda s:min(int(s/hop),len(T)-1)
    marks=[0]
    while marks[-1]<len(x)-1:
        p=T[at(marks[-1])]; g=int(marks[-1]+p)
        if V[at(marks[-1])] and g+p/4<len(x):   # sit on the peak of the period
            a=int(g-p*.2); g=max(a+int(np.argmax(x[a:int(g+p*.2)+1])),marks[-1]+int(p*.6))
        marks.append(g)
    marks=np.array(marks); N=int(len(x)*slow); y=np.zeros(N+4000); g2=np.zeros(N+4000)+1e-3; s=0.; ph=rng.rand()*6.3
    while s<N:
        src=s/slow; j=int(np.argmin(abs(marks-src))); m=marks[j]; p=T[at(m)]; v=V[at(m)]
        k=up*(bend(s/N) if bend else 1.)*(1+shake*np.sin(ph+s/SR*6.28*6.2)) if v else 1.
        half=int(p); i=np.arange(-half,half+1); f=form if v else form**.7
        w=np.hanning(2*half+1); g=np.interp(m+i,np.arange(len(x)),x,0,0)*w
        L=int(half/f); q=np.interp(np.arange(-L,L+1)*f,i,g,0,0); o=int(s)-L; a=max(0,-o)
        amp=1-rough*rng.rand() ; seg=q[a:]; y[o+a:o+a+len(seg)]+=seg*amp*(f**.0)
        s+=p/k*(1+rough*.25*rng.randn()) if v else p*.9
    return y[:N]
def whisper(x,form=1.,rng=None,order=26):
    """Breath through the same mouth: the voice is taken out and noise put in its place."""
    rng=rng or np.random.RandomState(3); n=1024; h=256; w=np.hanning(n); y=np.zeros(int(len(x))+n); x=lfilter([1,-.9],1,x)
    if form!=1: x=np.interp(np.arange(int(len(x)/form))*form,np.arange(len(x)),x); y=np.zeros(len(x)+n)
    for i in range(0,len(x)-n,h):
        f=x[i:i+n]*w; r=np.fft.irfft(abs(np.fft.rfft(f,2*n))**2)[:order+1]
        if r[0]<1e-6: continue
        r[0]*=1.001; from scipy.linalg import solve_toeplitz
        a=np.r_[1,-solve_toeplitz(r[:-1],r[1:])]; e=np.sqrt(max((a*r).sum(),1e-9)/n)
        y[i:i+n]+=lfilter([1],a,rng.randn(n)*e)*w
    return y[:len(x)]
def hall(sec=2.2,dark=3200,pre=.018,seed=5,size=1.):
    """The answer of a stone room that is not there: a few hard echoes, then noise that dies, the highs first."""
    r=np.random.RandomState(seed); n=int(sec*SR); t=np.arange(n)/SR; out=np.zeros(n)
    for lo,hi,k in [(60,300,1.15),(300,1200,1.),(1200,3500,.7),(3500,9000,.36)]:
        out+=tone(r.randn(n),lo,hi)*10**(-3*t/(sec*k))*(1 if hi<=dark*1.2 else .35)
    out*=np.minimum(1,t/.03); out*=.02
    for d,g in [(.011,.5),(.019,-.42),(.031,.36),(.047,.3),(.067,-.22)]: out[int(d*size*SR)]+=g
    return np.r_[np.zeros(int(pre*SR)),out]
def room(x,wet=.35,ir=None,tail=1.2,back=0.):
    """back: the room is heard before the sound, too."""
    ir=hall() if ir is None else ir; w=fftconvolve(x,ir); n=len(x)+int(tail*SR); w=np.pad(w,(0,max(0,n-len(w))))[:n]
    k=wet*loud(x,SR)/max(loud(w,SR),1e-9); out=w*k; out[:len(x)]+=x
    if back:
        r=fftconvolve(x[::-1],ir)[:n][::-1]; r=r[-len(x):] if len(r)>len(x) else r; out[:len(r)]+=r*back*loud(x,SR)/max(loud(r,SR),1e-9)
    return out
def drive(x,k): return np.tanh(norm(x)*k)/np.tanh(k)
def put(y,x,at,g=1.):
    i=int(at*SR); 
    if i<0: x=x[-i:]; i=0
    m=min(len(x),len(y)-i)
    if m>0: y[i:i+m]+=x[:m]*g
def sweep(x,curve):
    """Played at a changing speed: curve(t 0..1)."""
    n=len(x); p=0.; o=[]; u=np.arange(n)/n; v=np.interp(u,np.linspace(0,1,200),[curve(q) for q in np.linspace(0,1,200)])
    pos=np.r_[0,np.cumsum(1/v)]; m=int(pos[-1]); return np.interp(np.interp(np.arange(m),pos,np.arange(n+1)),np.arange(n),x)
def sub(sec,f0,f1,decay,harm=.35):
    """A falling low tone, with overtones so that a phone hints at it."""
    t=np.arange(int(sec*SR))/SR; f=f1+(f0-f1)*np.exp(-t*14); p=2*np.pi*np.cumsum(f)/SR; e=np.exp(-t/decay)*np.minimum(1,t/.002)
    return (np.sin(p)+harm*np.sin(2*p)+harm*.6*np.sin(3*p+.4)+harm*.35*np.sin(5*p))*e
def raw(name,i):
    x,sr=sf.read(RAW/f'{name}-{i}.wav'); assert sr==SR; x=x.mean(1) if x.ndim>1 else x
    return norm(x-x.mean())
def retro(x,to=22050,bits=8):
    """The older machine of the other effects: a low sample rate and few steps, finer where it is quiet."""
    y=resample_poly(x,to,SR); y=norm(y,.98); q=2**(bits-1); c=np.sign(y)*abs(y)**.6; c=np.round(c*q)/q; y=np.sign(c)*abs(c)**(1/.6)
    t=np.arange(int(len(y)*SR/to))*to/SR; return np.interp(t,np.arange(len(y)),y)
def final(x,phone_db,to=22050,bits=8,bass=6.,cap=-8.5,a=.002,b=.04,gate=-46,lim=9.):
    """Bass a phone cannot play gives way, the old machine, then as loud as asked where a phone can hear it."""
    x=tone(x,lo=35); lo,hi=split(x,SR); gap=20*np.log10(loud(x,SR)/max(loud(hi,SR),1e-6)); cut=min(12.,max(0.,gap-bass)); x=lo*db(-cut)+hi
    x=retro(x,to,bits); e=np.sqrt(np.convolve(x**2,np.ones(882)/882,'same')); on=np.nonzero(e>e.max()*db(gate))[0]; x=x[max(0,on[0]-60):on[-1]+1]
    x=ends(x,a,b); k=loud(x,SR)/max(phone(x,SR),1e-6)
    y=match(norm(x,.82),SR,min(db(phone_db)*k,db(cap)),lim); y*=min(1,.82/abs(y).max()); return y
def save(name,y,out):
    pathlib.Path(out).mkdir(exist_ok=True,parents=True); sf.write(f'{out}/{name}.ogg',y,SR,format='OGG',subtype='VORBIS',compression_level=.65)
