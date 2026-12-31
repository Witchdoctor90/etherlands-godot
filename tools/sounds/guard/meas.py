import sys,numpy as np,glob; sys.path.insert(0,'/home/claude/sa3')
from level2 import *
def line(f):
    x,sr=read(f); db=lambda v:20*np.log10(v+1e-9); e=np.sqrt(np.convolve(x**2,np.ones(220)/220,'same')); p=e.argmax()/sr
    lead=np.argmax(abs(x)>.01)/sr
    return '%-34s %5.2fs peak %5.1f loud %5.1f phone %5.1f rms %5.1f loudest at %.2f lead %.0fms last %.3f'%(f.split('/')[-1],len(x)/sr,db(abs(x).max()),db(loud(x,sr)),db(phone(x,sr)),db(np.sqrt((x**2).mean())),p,lead*1e3,abs(x[-64:]).max())
if __name__=='__main__':
    for f in sys.argv[1:]: print(line(f))
