import numpy as np, soundfile as sf, glob, os, json, subprocess, csv, sys
src,dst=sys.argv[1:3]; os.makedirs(dst,exist_ok=True)
want=json.load(open(sys.argv[3])); info={}
def env(x,sr,ms=5):
    n=int(sr*ms/1000); k=len(x)//n
    return np.sqrt((x[:k*n].reshape(k,n)**2).mean(1)+1e-12),n
for f in sorted(glob.glob(src+'/*.wav')):
    n=os.path.basename(f)[:-4]; key=n.rsplit('-',1)[0]
    x,sr=sf.read(f); x=x.mean(1) if x.ndim>1 else x
    pk=abs(x).max(); e,h=env(x,sr); top=e.max(); db=20*np.log10(e/top)
    a=max(np.argmax(db>-30)-1,0); after=np.where(db>-38)[0][-1]+2
    # peaks at least 90 ms apart that climb 12 dB out of a dip: more than one event
    ev=1; low=0; last=np.argmax(db>-9)
    for i in range(last,len(db)):
        low=min(low,db[i])
        if db[i]>-10 and db[i]-low>14 and i-last>18: ev+=1; last=i; low=db[i]
    y=x[a*h:min(after*h,len(x))].copy(); lim=int(want[key]*sr); y=y[:lim]
    fade=min(len(y)//3,int(.06*sr)); y[-fade:]*=np.linspace(1,0,fade)**1.5
    y[:32]*=np.linspace(0,1,32); y*=0.9/abs(y).max()
    sp=abs(np.fft.rfft(y))**2; fr=np.fft.rfftfreq(len(y),1/sr); cen=(sp*fr).sum()/sp.sum()
    sf.write(f'{dst}/{n}.wav',y,sr)
    info[n]=dict(raw_db=round(20*np.log10(pk+1e-9)),len=round(len(y)/sr,2),events=ev,centre=int(cen))
    print(n,info[n])
json.dump(info,open(dst+'/info.json','w'))
