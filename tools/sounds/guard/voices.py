"""The laughs, the letters, the whispers: all from syllables. voices.py OUT [names]"""
from lib import *
R=np.random.RandomState
# pitch, head, pace, shake, rough
WHO={'man':(1.,1.,1.,0,0),'child':(2.7,1.36,.8,0,.03),'girl':(2.2,1.24,.86,0,0),'woman':(1.75,1.16,.95,0,0),'crone':(1.55,1.1,1.1,.06,.22),
 'elder':(.92,.98,1.2,.05,.25),'big':(.62,.8,1.35,0,.1),'deep':(.36,.62,2.1,0,.12)}
def laugh(who,voice,kind,n,step,rng,drift=0.,grow=0.,swing=.12,take=None,close=0.):
    """n syllables, one each step seconds: the pitch sinks or climbs by drift over the whole, the steps get shorter by close."""
    s=syl(kind,voice); up,form,pace,shake,rough=WHO[who]; up*=2**(rng.uniform(-1.4,1.4)/12); form*=2**(rng.uniform(-.8,.8)/12)
    y=np.zeros(int((n*step*1.4+2.5)*SR)); at=0.
    for i in range(n):
        u=i/max(1,n-1); x=s[(take or rng.randint(len(s)))%len(s)] if take is not None else s[rng.randint(len(s))]
        k=2**((drift*u+rng.uniform(-.7,.7))/12); d=min(pace,max(.55,step*(1-close*u)*1.15*SR/len(x)))
        z=throat(x,up*k,form,d,shake=shake,rough=rough,rng=rng); put(y,norm(z),at+rng.uniform(-1,1)*swing*step*.5,(1+grow*u)*rng.uniform(.75,1))
        at+=step*(1-close*u)
    e=np.nonzero(abs(y)>.003)[0]; return y[:e[-1]+1]
def one():
    """Dry, polite, wrong: even steps, no joy, and after a wait one more, too low."""
    s=syl('hah','bm_george')+syl('ha','bm_george'); r=R(4); y=np.zeros(int(2.1*SR)); pick=[s[i%len(s)] for i in (0,1,2,1,0)]
    for i,(x,at,up) in enumerate(zip(pick,[0,.225,.45,.675,1.2],[1.02,.96,.92,.86,.5])):
        end=i==4; z=norm(throat(x,up,.93 if not end else .78,.5*.225*SR/len(x)*1.75 if not end else 1.2,rough=.02 if not end else .2,rng=r))
        t=np.arange(len(z))/SR; z*=np.exp(-t/(.085 if not end else .22)); h=norm(whisper(x,.95,r))[:int(.07*SR)]
        put(y,ends(h,.01,.05),at-.035 if i else 0,.16); put(y,z,at+(0 if i else .03),[.95,1,.9,.8,1][i])
        if end: put(y,norm(throat(x,.25,.7,1.3,rng=r))*np.exp(-np.arange(int(1.3*len(x)))/SR/.25)[:int(1.3*len(x))],at,.4)      # something under it
    return final(room(norm(y),.05,hall(.7,2600),.3),-15.5,b=.12)
def crowd(crew,r,L,beat,apart,late=0.):
    """Everybody laughs on one beat at first; each keeps a slightly wrong time, and so they fall apart."""
    y=np.zeros(int((L+2)*SR))
    for i,(who,kind,n,g,wrong) in enumerate(crew):
        s=syl(kind,W[(i*5+2)%6]); up,form,pace,shake,rough=WHO[who]; up*=2**(r.uniform(-1.6,1.6)/12); form*=2**(r.uniform(-1,1)/12); at=late+r.uniform(0,.025); drift=r.uniform(-6,1)
        for k in range(n):
            u=k/max(1,n-1); x=s[r.randint(len(s))]; step=beat*(1+wrong*apart*(.3+u)); d=min(pace,.62*step*SR/len(x))
            z=norm(throat(x,up*2**((drift*u+r.uniform(-.8,.8))/12),form,max(.3,d),shake=shake,rough=rough,rng=r)); e=np.exp(-np.arange(len(z))/SR/(step*.45))
            put(y,z*e,at,g*r.uniform(.75,1)*(1-.35*u)); at+=step
    return y
def many():
    r=R(21); L=3.8; c=lambda *a:a
    near=crowd([c('man','ha',11,.75,.0),c('woman','ha',11,.6,.05),c('child','hee',14,.5,-.12),c('crone','heh',10,.55,.11),c('elder','hah',9,.6,.2),c('girl','ha',13,.42,-.07)],r,L,.265,1.)
    far=crowd([c('child','ha',13,.6,-.16),c('crone','hah',10,.6,.16),c('man','heh',10,.6,-.05),c('woman','hee',11,.5,.13),c('elder','ha',8,.6,.3),c('girl','hee',14,.4,-.2),c('child','hah',11,.5,.07)],r,L,.265,1.5,.03)
    deep=crowd([c('deep','ha',5,1.,0.),c('big','hah',9,.5,.02)],r,L,.265,0.)
    s=syl('ha','am_onyx')
    for k in range(4): put(deep,norm(throat(s[k%2],.4*2**(-k/12),.62,1.7,rough=.12,rng=r)),k*.795,.95)
    n=int(L*SR); x=norm(near)[:n]+.5*norm(drive(deep,1.8))[:n]
    # single ones that stay behind when the rest is gone
    lone=np.zeros(n); put(lone,norm(laugh('child','bm_daniel','hee',4,.27,r,drift=-8)),2.75,.5)
    x=norm(x)+.4*room(norm(far),.9,hall(1.6,2400,.04,9),0.)[:n]+room(lone,.6,hall(1.6,2400,.04,9),0.)[:n]*.6; x=room(norm(x),.13,hall(1.6,3000),0.)
    if (RAW/'crowd-1.wav').exists(): q=raw('crowd',PICK['crowd'])[:n]; x=norm(x)+.10*np.pad(tone(q,250,5000),(0,n-len(q)))
    return final(x,-13.5,b=.35)
def last():
    """One small dry laugh; others join, faster and higher, the whole bends out of tune, and it is cut."""
    r=R(33); L=4.62; n=int(L*SR); y=np.zeros(n+3*SR); g=syl('heh','bm_george'); beat=.29
    for i in range(3): put(y,norm(throat(g[i%len(g)],.8-.03*i,.93,.6,rng=r)),i*beat,.6)
    order=['man','crone','woman','child','elder','girl','man','child','crone','big','woman','child','girl','elder','child','big']; at=1.2
    t=[1.2]                                    # one beat for all, faster and faster
    while t[-1]<L: t.append(t[-1]+.27-.115*((t[-1]-1.2)/(L-1.2)))
    t=np.array(t)
    for i,who in enumerate(order):
        a=int(len(t)*.72*(i/len(order))); up,form,pace,shake,rough=WHO[who]; s=syl(['ha','hah','heh','hee'][r.randint(4)],W[r.randint(6)]); sl=r.uniform(-.018,.03)
        for k in range(a,len(t)):
            if who in('big','elder') and k%2: continue
            u=(t[k]-1.2)/(L-1.2); x=s[r.randint(len(s))]; step=t[min(k+1,len(t)-1)]-t[k] or .15; step*=2 if who in('big','elder') else 1
            z=norm(throat(x,up*2**((7*u+r.uniform(-1,1))/12),form,max(.28,min(pace,.66*step*SR/len(x))),shake=shake,rough=rough,rng=r)); put(y,z*np.exp(-np.arange(len(z))/SR/(step*(.33+.27*u))),t[k]+sl*(1+2.6*u),.34+.3*u)
    s=syl('hah','am_onyx')
    for k in range(0,len(t),3): put(y,norm(drive(throat(s[k%2],.38*2**(5*k/len(t)/12),.62,1.6,rough=.15,rng=r),2)),t[k],.75)
    a=throat(syl('aah','am_fenrir')[0],1.6,1.1,3.2,bend=lambda u:1+.9*u,rough=.1,rng=r); a=norm(a)*np.linspace(0,1,len(a))**2; put(y,a,L-len(a)/SR,.55)
    T=np.arange(len(y))/SR; u=np.clip((T-2.2)/2.4,0,1); p=np.cumsum(1+.05*u*np.sin(2*np.pi*(2+3*u)*T)+.1*u**2); y=np.interp(p,np.arange(len(y)),y)[:n]
    w=room(y*np.interp(T[:n],[0,1.1,3.2,L],[4.2,3.2,1.1,1.15]),.09,hall(1.3,3200),0.)[:n]; w=np.tanh(norm(w)*np.interp(T[:n],[0,2,L],[1.5,1.5,2.6]))
    return final(w,-12.5,b=.004)          # cut, no tail
import json; PICK={k:v[0] for k,v in json.load(open(here/'pick.json')).items()}
def letter(seed,voice,kind,up,form,ms,broken):
    """A grain of a throat with a click of bone on it."""
    r=R(seed); x=syl(kind,voice)[0]; i=int(np.argmax(np.convolve(x**2,np.ones(900),'same'))); x=x[max(0,i-1800):i+2600]
    z=throat(x,up,form,1.,rough=broken,rng=r); i=int(np.argmax(np.convolve(z**2,np.ones(900),'same'))); n=int(ms*SR/1000); z=z[max(0,i-300):][:n]; z=np.pad(z,(0,n-len(z)))
    t=np.arange(n)/SR; z=norm(z)*np.minimum(1,t/.003)*np.exp(-t/(ms/1000*.42))
    b=sum(g*np.sin(2*np.pi*f*t)*np.exp(-t/d) for f,g,d in [(1130*form,.5,.006),(1870*form,.28,.004),(640*form,.5,.010)])
    if broken>.1: z=z*np.where((t*1000)%17<11,1,.4)
    y=norm(z)+.38*norm(b); return final(tone(y,110,5200),-24,to=16000,b=ms/1000*.35,gate=-60,cap=-17)
def glass():
    n=int(.075*SR); t=np.arange(n)/SR; y=sum(g*np.sin(2*np.pi*f*t+p)*np.exp(-t/d) for f,g,d,p in [(1318,.8,.022,0),(1976,.4,.016,1),(2637*1.004,.35,.012,2),(3951,.12,.007,0)])
    v=syl('ooh','bm_daniel')[0]; v=throat(v,2.4,1.2,1.); v=norm(v[len(v)//3:len(v)//3+n]); y=norm(y)+.25*np.pad(v,(0,n-len(v)))
    return final(tone(y*np.minimum(1,t/.004),400,7000),-26,to=22050,b=.03,gate=-60,cap=-20)
def whispers():
    r=R(8); L=3.4; y=np.zeros(int(L*SR)); 
    for i in range(16):
        v=W[i%6]; x,sr=sf.read(SYL/f'mur_{v}.wav'); x=to44(norm(x),sr); a=r.randint(0,len(x)//2); x=x[a:a+int(r.uniform(.8,1.9)*SR)]
        if i%4==3: x=x[::-1]
        z=whisper(ends(x,.05,.15),r.choice([.82,.95,1.05,1.2,1.32]),r); z=ends(z,.08,.25)
        far=tone(z,300,3500) if i%2 else z; put(y,norm(far),r.uniform(0,L-1.1) if i>2 else i*.12,r.uniform(.35,1.)*(.6 if i%2 else 1))
    e=np.interp(np.arange(len(y))/SR,[0,.7,2.3,L],[.35,.9,1.,.0]); x=room(norm(y*e),.4,hall(1.8,4000),.0,back=.25)[:len(y)]
    try: x=norm(x)+.2*norm(tone(raw('whisper',PICK['whisper']),500,7000))[:len(x)]
    except Exception: pass
    return final(x*np.interp(np.arange(len(x))/SR,[0,2.6,L],[1,1,0]),-19,b=.3)
DO={'guardlaugh':one,'guardlaughs':many,'guardlaughlast':last,'guardvoice':lambda:letter(1,'bm_george','ha',.62,.84,58,.05),'guardvoice2':lambda:letter(2,'am_onyx','heh',.78,.8,50,.08),
 'guardvoice3':lambda:letter(3,'bm_lewis','hah',.7,.76,66,.18),'seraphvoice':glass,'guardwhisper':whispers}
if __name__=='__main__':
    for k in sys.argv[2:] or DO: save(k,DO[k](),sys.argv[1]); print(k,flush=True)
