"""One file to listen to and the times in it. page.py SOUNDS OUT(without ending)"""
import sys,subprocess
from lib import *
D,OUT=sys.argv[1:3]; g=lambda n:sf.read(f'{D}/{n}.ogg')[0]; r=np.random.RandomState(2)
def said(names,pitch,text):
    """As in the game: 36 letters a second, stops, a blip no more than every 5th frame."""
    y=np.zeros(int(6*SR)); t=0.; last=-1.
    for i,c in enumerate(text):
        if c not in ' .,;:!?-\'"' and t-last>=.0833:
            x=g(names[r.randint(len(names))]); k=pitch*r.uniform(.93,1.07); put(y,np.interp(np.arange(int(len(x)/k))*k,np.arange(len(x)),x),t); last=t
        t+=1/36+({',':.09,'.':.2,'?':.24,'!':.2}.get(c,0) if text[i+1:i+2]==' ' else 0)
    return y[:int((t+.15)*SR)]
G=['guardvoice','guardvoice2','guardvoice3']; line='You came back. Again, and again. I kept your place.'
L=[('guardlaugh','один голос: сухий, ввічливий, неправильний'),('guardlaughs','сміх багатьох голосів, що розпадається'),('guardlaughlast','сміх, що наростає і обривається'),
 (said(G,1,line),'репліка гварда по літерах (guardvoice, 3 дублі)'),(said(G,.82,line),'те саме, четверта форма: нижче'),(said(['seraphvoice'],1,'Hold on. I am holding it.'),'репліка Серафима по літерах (seraphvoice)'),
 ('guardwhisper','багато шепотів без слів'),('guardbreath','його подих'),('guardscream','крик: чудовисько йде'),('guarddeath','голоси відходять, лишається один людський подих'),
 ('guardrise','колос підіймається'),('guardsink','колос іде вниз'),('guardslam','найважчий удар'),('guardslam2','він же, другий дубль'),('guardgather','замах перед мечем світла'),('guardstrike','меч світла падає'),
 (np.r_[g('guardgather'),np.zeros(int(.1*SR)),g('guardstrike')],'замах, тиша, удар разом'),('belllow','один похоронний дзвін'),('riftopen','розлом відкривається'),('riftbreak','розлом ламають зсередини'),
 ('realitytear','екран рветься'),('eyeopen','око розплющується'),('gaze','промінь погляду'),('bonehand','кістяна рука лізе з каменю'),('bonehand2','вона ж, другий дубль'),('bonebreak','рука розлітається'),
 ('heartbeat','подвійний удар серця'),(np.tile(g('voidwind'),2),'вітер падіння, коло двічі (voidwind)')]
y=[];at=0;T=['Звуки гварда: що й коли звучить','Сигнали складені на комп\'ютері й відібрані за вимірами. На слух їх ще ніхто не перевіряв.','']
for n,w in L:
    x=g(n) if isinstance(n,str) else n; T.append('%d:%04.1f  %s%s'%(at//60,at%60,w,f' ({n})' if isinstance(n,str) else '')); y+=[x,np.zeros(SR)]; at+=len(x)/SR+1
sf.write('/tmp/page.wav',np.concatenate(y),SR); subprocess.run(['ffmpeg','-v','error','-y','-i','/tmp/page.wav','-b:a','192k',OUT+'.mp3'],check=True); open(OUT+'.txt','w').write('\n'.join(T)+'\n'); print('\n'.join(T),at)
