"""The syllables the choirs are built of: Kokoro is given sounds instead of words. Run in /home/claude/kokoro."""
import json,numpy as np,soundfile as sf,onnxruntime as ort,sys
o=ort.SessionOptions(); o.intra_op_num_threads=1
S=ort.InferenceSession('model.onnx',o); V=json.load(open('tokenizer.json'))['model']['vocab']
W=['am_fenrir','am_michael','am_onyx','bm_daniel','bm_george','bm_lewis']
st={v:np.fromfile(f'v/{v}.bin',np.float32).reshape(-1,1,256) for v in W}
mean=sum(st.values())/len(st)
P={'ha':'hˈɑ, hˈɑ, hˈɑ, hˈɑ, hˈɑ.','hah':'hˈʌhˈʌhˈʌhˈʌhˈʌ!','heh':'hˈɛ, hˈɛ, hˈɛ, hˈɛ.','hee':'hˈi, hˈi, hˈi, hˈi, hˈi!','hoo':'hˈu, hˈu, hˈu.',
 'mm':'hˈm, hˈm, hˈm.','aah':'ˈɑːːːːː!','ooh':'ˈuːːːːː.','eeh':'ˈɛːːːː!','breath':'hhhˈə… hhhh…','sh':'ʃʃʃʃ, sˈɪs θˈɪs, fˈɪθ.',
 'mur':'sˌɪlɐθ mˈɛɹɪθ hˌɑʃɪɹ, sˈuθɪl hˈɛɹɐs, θˌɪsɪl vˈɛʃɐm ɪsˈɪɹɪθ.'}
if len(sys.argv)>1: P={k:P[k] for k in sys.argv[1:]}
for v in W:
    # further from the mean: more of a character
    for k,p in P.items():
        ids=[V[c] for c in p if c in V]; s=mean[len(ids)]+(st[v][len(ids)]-mean[len(ids)])*1.35
        x=S.run(None,{'input_ids':np.array([[0]+ids+[0]],np.int64),'style':s.astype(np.float32).reshape(1,256),'speed':np.array([.9],np.float32)})[0].ravel()
        i=np.nonzero(abs(x)>.01)[0]; x=x[max(0,i[0]-600):i[-1]+1500]
        sf.write(f'/home/claude/sa3/guard/syl/{k}_{v}.wav',x,24000); print(k,v,round(len(x)/24000,2),round(abs(x).max(),2))
