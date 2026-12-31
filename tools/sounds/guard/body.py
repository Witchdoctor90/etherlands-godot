"""Everything of the guard that is not only a voice: takes of the model (raw/), voices and drawn tones laid over each other. body.py OUT [names]"""
from lib import *
from voices import WHO
import json
R=np.random.RandomState; PICK=json.load(open(here/'pick.json'))
def take(name,k=0): return raw(name,PICK[name][k])
def hit(x,at=.3):
    """From the blow itself on: 4 ms before it first gets loud."""
    e=np.sqrt(np.convolve(x**2,np.ones(66)/66,'same')); return x[max(0,int(np.argmax(e>e.max()*at))-176):]
def cut(x,s): return x[:int(s*SR)]
def mix(sec,*rows):
    y=np.zeros(int(sec*SR))
    for x,at,g in rows: put(y,norm(x),at,g)
    return y
def low(x,semi): return np.interp(np.arange(int(len(x)*2**(semi/12)))/2**(semi/12),np.arange(len(x)),x)
def swell(sec,*pts): return np.interp(np.arange(int(sec*SR))/SR,[p[0] for p in pts],[p[1] for p in pts])
def choir(sec,chord,seed,kinds=('aah','ooh'),bend=None,stop=None,rough=.02):
    """Held vowels of many throats on a chord (Hz); stop: when each falls silent."""
    r=R(seed); y=np.zeros(int((sec+.5)*SR))
    for i,f in enumerate(chord):
        v=W[(i*5+seed)%6]; s=syl(kinds[i%len(kinds)],v); x=max(s,key=len); T,V,_=pitch(x); f0=SR/np.median(T[V]) if V.any() else 110
        end=stop[i] if stop else sec; form=np.clip((f/115)**.28,.68,1.35); d=r.uniform(0,.12)
        m=x[len(x)//5:-len(x)//4]; z=throat(np.concatenate([m,m[::-1]]),f/f0*2**(r.uniform(-.25,.25)/12),form,(end-d)*SR/(2*len(m)),bend=bend,shake=.012,rough=rough,rng=r)
        z=norm(z); put(y,ends(z,min(.35,end/3),min(.6,end/2)),d,r.uniform(.6,1)*(1.1 if f<120 else .8))
    return y[:int(sec*SR)]
def breath():
    s=syl('aah','bm_lewis')[-1]; r=R(2); out=norm(whisper(throat(s,1,.72,2.4,rng=r),.8,r)); inn=norm(whisper(throat(s,1,.9,1.5,rng=r),1.0,r))[::-1]
    rat=throat(syl('aah','am_onyx')[-1],.3,.66,3.2,rough=.5,rng=r)
    y=mix(2.5,(cut(take('breath'),2.3)*swell(2.3,(0,.3),(.75,1),(.95,.5),(1.2,1),(2.3,0)),0,.75),(ends(inn,.2,.05),.05,.4),(ends(out,.12,.7),1.0,.7),(ends(rat,.2,.6),1.0,.22))
    return final(room(y,.18,hall(1.4,2600),.2),-19,b=.4,lim=14)
def scream():
    up=lambda u:.72+.6*np.sin(np.pi*min(1,u*1.25)**.7)-.25*u; r=R(5)
    v=choir(2.2,[196,233,311,415,466,622,740],5,('aah','eeh'),up,rough=.14); d=choir(2.2,[49,58,73],6,('aah',),lambda u:1.1-.35*u,rough=.25)
    y=mix(2.5,(cut(take('scream'),2.3),0,1),(low(cut(take('scream',1),1.7),5),0,.8),(take('screamb'),.02,.3),(drive(v,3),.03,.62),(drive(d,3),.02,.6))
    y*=swell(2.5,(0,.7),(.12,1.15),(1.5,1),(2.5,.0)); return final(room(np.tanh(norm(y)*2.2),.22,hall(2.,3400),.4,back=.05),-12,b=.5)
def rise():
    n=3.6; t=np.arange(int(n*SR))/SR; s=np.sin(2*np.pi*np.cumsum(30+16*t/n)/SR)*swell(n,(0,.1),(2.3,1),(3.6,0)); s=np.tanh(2.6*s)
    c=choir(3.4,[65,98,103.8,130.8,155.6,196,207.6],9,('ooh','aah'),lambda u:.94+.12*u)
    st=take('rise'); y=mix(n,(st,0,.9),(tone(take('rise',1),260,7000),.1,.8),(s,0,.42),(c*swell(3.4,(0,.05),(2.5,1),(3.4,.2)),.1,.55),(tone(take('choir'),120,3500)*swell(4,(0,0),(2.3,1),(3.4,0),(4,0)),0,.25))
    return final(room(y*swell(n,(0,.45),(.9,.9),(2.4,1.1),(3.6,0)),.2,hall(2.,2600),.2),-15.5,b=.5)
def sink():
    n=2.5; c=choir(2.2,[62,93,98,123,147,185],12,('ooh','aah'),lambda u:1.05-.5*u**1.3); t=np.arange(int(n*SR))/SR; s=np.sin(2*np.pi*np.cumsum(52-26*t/n)/SR)*swell(n,(0,0),(.4,1),(2.5,0))
    y=mix(n,(take('sink'),0,1),(tone(take('sink',1),300,7000),.05,.7),(np.tanh(2*s),0,.35),(c,0,.4)); return final(room(y*swell(n,(0,.5),(.35,1.1),(2.5,0)),.18,hall(1.8,2400),.3),-17,b=.5)
def slam(k=0):
    x=hit(take('slam',k)); c=tone(hit(take('riftbreak')),900,7000)[:int(.16*SR)]; t=np.arange(len(c))/SR
    y=mix(1.45,(np.tanh(2.6*norm(cut(x,1.4))),0,.95),(sub(.9,[118,104][k],[37,33][k],.2),0,.95),(c*np.exp(-t/.035),0,.6),(tone(x,280,6500),0,.7))
    return final(room(np.tanh(norm(y)*1.7),.13,hall(1.5,2200,.03),.25),-12.5,bits=8,to=20000,b=.35,a=.0005,cap=-6.5,lim=12)
def strike():
    x=hit(take('strike')); t=np.arange(int(1.5*SR))/SR; g=sum(a*np.sin(2*np.pi*f*t+f)*np.exp(-t/d) for f,a,d in [(1244.5,.5,.32),(1864,.4,.28),(2793,.35,.22),(3729,.2,.15),(622,.3,.25)])
    y=mix(1.6,(cut(x,1.6),0,1),(cut(hit(take('slam')),.8),0,.6),(sub(.7,140,46,.16),0,.6),(g,.004,.17)); return final(room(np.tanh(norm(y)*1.6),.2,hall(1.7,4500),.25),-12.5,b=.4,a=.0005,cap=-7,lim=12)
def gather():
    y=take('gather'); e=np.nonzero(abs(y)>.05)[0][-1]; y=y[max(0,e-int(.72*SR)):e]; c=choir(.72,[233,311,466,622],3,('ooh',),lambda u:.9+.25*u)
    return final(mix(.72,(y,0,1),(c*swell(.72,(0,0),(.72,1)),0,.4)),-17,a=.05,b=.004)
def bell():
    t=np.arange(int(4.4*SR))/SR; f=58.; y=sum(a*np.sin(2*np.pi*f*k*(1+w)*t+k)*np.exp(-t/d) for k,a,d,w in [(1,.9,2.6,0),(1,.5,2.4,.004),(2,1,1.9,0),(2.4,.8,1.5,0),(2.4,.45,1.5,.003),(3,.5,1.1,0),(4,.75,.95,0),(5.33,.35,.6,0),(6.7,.25,.4,0),(8.2,.15,.25,0)])*np.minimum(1,t/.003)
    x=cut(hit(take('bell'),.2),4.3); return final(room(mix(4.4,(x,0,.8),(y,0,.75))*swell(4.4,(0,1),(3,.8),(4.4,0)),.3,hall(2.6,1800,.03),0.),-16.5,b=1.0,bass=8)
def riftopen():
    y=mix(2.,(low(cut(take('riftopen'),1.05),5),0,1),(tone(cut(take('riftopen'),1.05),700),.25,.4),(choir(1.6,[73,110,116.5,220],15,('ooh',),lambda u:.7+.5*u),.1,.35)); return final(room(y,.12,hall(1.4,3000),.2),-15.5,b=.4)
def riftbreak():
    y=mix(1.5,(cut(hit(take('riftbreak')),1.5),0,1),(cut(hit(take('burst')),.9),.05,.6),(sub(.6,110,44,.14),0,.6),(cut(hit(take('riftbreak',1)),.9),.12,.5)); return final(room(np.tanh(1.5*norm(y)),.12,hall(1.4,4000),.2),-12.5,b=.35,a=.0005,cap=-7.5,lim=11)
def tear():
    x=take('tear'); r=R(11); h=np.argmax(np.convolve(x**2,np.ones(4000),'same')); o=[]; n=0
    for d in [.09,.028,.028,.028,.05,.018,.018,.018,.018,.07,.035,.035,.11,.014,.014,.014,.014,.014,.05]:
        if not o or d!=last: at=int(np.clip(h+r.randint(-7000,9000),0,len(x)-6000))
        last=d; z=x[at:at+int(d*SR)]; o.append(ends(np.sign(z)*abs(z)**.7,.0004,.0008)); 
    y=np.concatenate(o); t=np.arange(len(y))/SR; b=np.sign(np.sin(2*np.pi*np.cumsum(np.where((t*1000)%61<30,880-900*t,91))/SR))
    return final(mix(len(y)/SR+.12,(y,0,1),(b*np.abs(np.convolve(y,np.ones(300)/300,'same'))**.5,0,.3),(sub(.35,160,50,.1),0,.4)),-13.5,to=11025,bits=6,b=.05,a=.0005)
def eye():
    y=take('eye'); return final(mix(1.5,(cut(y,1.45),0,1),(choir(1.4,[55,58.3],17,('ooh',),lambda u:.8+.4*u),.0,.3))*swell(1.5,(0,.8),(1.1,1),(1.5,0)),-17,b=.3)
def gaze():
    y=cut(take('gaze'),1.7); return final(mix(1.7,(y,0,1),(choir(1.6,[116.5,123.5,466,493.9],19,('eeh',),lambda u:1+.03*np.sin(40*u)),0,.4))*swell(1.7,(0,.3),(.25,1),(1.2,.95),(1.7,0)),-16.5,b=.3,a=.01)
def hand(k=0): return final(room(mix(1.2,(cut(take('hand',k),1.2),0,1),(sub(.4,90,45,.1),.0,.3)),.08,hall(.9,3000),.15),-15.5,b=.25,lim=12)
def bones():
    y=cut(hit(take('burst')),.95); return final(room(mix(1.,(y,0,1),(tone(cut(hit(take('burst',1)),.8),500),.05,.5),(sub(.3,150,60,.045),0,.4)),.1,hall(1.,3500),.15),-13.5,b=.2,a=.0005,lim=12)
def heart():
    x=hit(take('heart')); y=mix(.95,(cut(x,.9),0,.5),(sub(.3,92,48,.085,.6),0,1),(sub(.3,78,42,.075,.6),.36,.72)); k=tone(R(1).randn(1200),200,900)*np.exp(-np.arange(1200)/220)
    put(y,norm(k),0,.22); put(y,norm(k),.36,.14); return final(np.tanh(norm(y)*1.8),-20,to=16000,b=.15,bass=12,cap=-9)
def wind():
    """A loop: the end is laid over the beginning."""
    x=take('wind'); L=int(5*SR); f=int(1.4*SR); e=np.sqrt(np.convolve(x**2,np.ones(SR//2)*2/SR,'same')); on=np.nonzero(e>.45*np.median(e))[0]; x=x[on[0]+SR//8:on[-1]-SR//8]; e=np.sqrt(np.convolve(np.pad(x,SR//2,'reflect')**2,np.ones(SR)/SR,'valid'))[:len(x)]; x=x/np.maximum(e,1e-3)
    assert len(x)>L+f,len(x)/SR; y=x[:L].copy(); u=np.linspace(0,1,f); y[:f]=y[:f]*np.sqrt(u)+x[L:L+f]*np.sqrt(1-u)
    c=choir(6.4,[98,103.8,147,155.6],23,('ooh',)); c=norm(c)[:L+f]; d=c[:L].copy(); d[:f]=d[:f]*np.sqrt(u)+c[L:L+f]*np.sqrt(1-u); t=np.arange(L)/SR
    y=norm(y)*(1+.18*np.sin(2*np.pi*2*t/5))+.10*d; y=retro(np.tile(y,3))[L:2*L]; lo,hi=split(np.tile(y,3),SR); y=(lo*.5+hi)[L:2*L]; y=norm(y,.85); return y*min(1,db(-20.5)/phone(y,SR))
def death():
    n=5.7; ch=[55,82.4,110,130.8,164.8,220,261.6,329.6,440,523]; r=R(27); stop=[3.0,2.2,3.5,1.6,2.7,1.3,3.7,1.9,2.4,1.5]
    c=choir(3.8,ch,27,('aah','ooh'),lambda u:1.03-.42*u**1.6,stop); s=syl('aah','bm_daniel')[-1]
    inn=whisper(throat(s,1,1.05,1.0,rng=r)[::-1],1.05,r); out=whisper(throat(s,1,1.,1.7,rng=r),1.0,r); v=norm(throat(s,.9,1.,1.5,rng=r))
    w=room(mix(4.,(c,0,1),(cut(take('dying'),3.8)*swell(3.8,(0,1),(2.6,.7),(3.8,0)),0,.5)),.5,hall(2.4,3500),.5)[:int(4.3*SR)]; w=ends(norm(w),.02,1.2)
    y=np.zeros(int(n*SR)); put(y,w,0,1); put(y,ends(norm(inn),.12,.08),4.0,.2); put(y,ends(norm(out)+.12*v[:len(out)] if len(v)>=len(out) else norm(out),.09,.6),4.74,.27)
    return final(y,-15.5,b=.35,gate=-60)
def slam2(): return slam(1)
def hand2(): return hand(1)
DO={'guardbreath':breath,'guardscream':scream,'guardrise':rise,'guardsink':sink,'guardslam':slam,'guardslam2':slam2,'guardstrike':strike,'guardgather':gather,'belllow':bell,'riftopen':riftopen,'riftbreak':riftbreak,
 'realitytear':tear,'eyeopen':eye,'gaze':gaze,'bonehand':hand,'bonehand2':hand2,'bonebreak':bones,'heartbeat':heart,'voidwind':wind,'guarddeath':death}
if __name__=='__main__':
    for k in sys.argv[2:] or DO:
        try: save(k,DO[k](),sys.argv[1]); print(k,flush=True)
        except Exception as e:
            import traceback; traceback.print_exc()
