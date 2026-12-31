"""As gen.py, for a machine that is short of memory. python gen_low.py jobs.json out/ : {"name": [prompt, seconds, variants, seed]} -> out/name-1.wav ..."""
import json, sys, time, pathlib
import torch, soundfile as sf
sys.path.insert(0, "/home/claude/stability-ai/stable-audio-3")
from stable_audio_3.model import StableAudioModel
import stable_audio_3.loading_utils as LU
def lay(model, given):
    """The weights stay in the file and are read from there: half the memory."""
    own = model.state_dict(); given = LU.remap_state_dict_keys(given, own)
    model.load_state_dict({k: v for k, v in given.items() if k in own and v.shape == own[k].shape}, strict=False, assign=True)
LU.copy_state_dict = lay
load_diffusion_cond = LU.load_diffusion_cond
torch.set_num_threads(2)
here = pathlib.Path("/home/claude/sa3/model")
cfg = json.load(open(here / "model_config.json"))
for c in cfg["model"]["conditioning"]["configs"]:
    if c["type"] == "t5gemma": c["config"]["repo_id"] = str(here)
t = time.time()
m = load_diffusion_cond(cfg, str(here / "model.safetensors"), device="cpu", model_half=False)
m.use_lora = False; m.lora_names = []
sa = StableAudioModel(m, cfg, "cpu", False)
print("loaded %.0fs" % (time.time() - t), flush=True)
out = pathlib.Path(sys.argv[2]); out.mkdir(exist_ok=True, parents=True)
for name, (prompt, sec, n, seed) in json.load(open(sys.argv[1])).items():
    if (out / f"{name}-1.wav").exists(): continue
    t = time.time()
    a = sa.generate(prompt=prompt, duration=sec, batch_size=n, seed=seed, steps=8, duration_padding_sec=1.0)
    if sec != int(sec): raise SystemExit('whole seconds only: other lengths come out as noise')
    for i in range(n):
        loud = (a[i].abs() > .98).float().mean().item()
        if loud > .05: print('NOISE', name, i+1, round(loud, 2))
        sf.write(str(out / f"{name}-{i+1}.wav"), a[i].float().cpu().numpy().T, cfg["sample_rate"])
    import resource; print(name, resource.getrusage(resource.RUSAGE_SELF).ru_maxrss//1024, 'MB', "%.1fs" % (time.time() - t), tuple(a.shape), flush=True)
