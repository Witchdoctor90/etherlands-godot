"""see.py out.png cols files... : waveform and spectrogram of each"""
import sys,numpy as np,soundfile as sf,matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
fs=sys.argv[3:]; c=int(sys.argv[2]); r=-(-len(fs)//c)
fig,ax=plt.subplots(r*2,c,figsize=(5*c,3*r),height_ratios=[1,2.4]*r,squeeze=False)
for a in ax.ravel(): a.axis('off')
for i,f in enumerate(fs):
    x,sr=sf.read(f); x=x.mean(1) if x.ndim>1 else x; t=np.arange(len(x))/sr; a,b=ax[i//c*2,i%c],ax[i//c*2+1,i%c]
    a.axis('on'); b.axis('on'); a.plot(t,x,lw=.4); a.set_ylim(-1,1); a.set_xlim(0,t[-1]); a.set_title(f.split('/')[-1]+' %.2fs pk%.2f'%(t[-1],abs(x).max()),fontsize=8); a.tick_params(labelsize=5)
    n=min(1024,len(x)//4); b.specgram(x+1e-7*np.random.randn(len(x)),n,sr,noverlap=n*3//4,vmin=-130,vmax=-30,cmap='magma'); b.set_yscale('symlog',linthresh=500); b.set_ylim(30,min(16000,sr/2)); b.tick_params(labelsize=5)
plt.tight_layout(pad=.3); plt.savefig(sys.argv[1],dpi=70)
