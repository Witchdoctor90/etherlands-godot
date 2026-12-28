"""Level and tone for a phone speaker: the bass a phone cannot play gives way to what it can."""
import numpy as np,soundfile as sf
from scipy.signal import butter,sosfilt,sosfiltfilt
from level import read,loud,match
def split(x,sr,at=300): 
    lo=sosfiltfilt(butter(2,at,'low',fs=sr,output='sos'),x); return lo,x-lo
def phone(x,sr): return loud(split(x,sr)[1],sr)
def fit(x,sr,old,sr2,trim=0.0):
    lo,hi=split(x,sr); gap=20*np.log10(loud(x,sr)/max(loud(hi,sr),1e-6))
    cut=min(12.,max(0.,gap-5)); y=lo*10**(-cut/20)+hi
    target=phone(old,sr2)*10**((trim-1.5)/20)
    # match by what is heard on a phone
    k=loud(y,sr)/max(phone(y,sr),1e-6); y=match(y/abs(y).max()*.95,sr,min(target*k,.5),10.)
    return y,cut,20*np.log10(phone(y,sr)/phone(old,sr2))
