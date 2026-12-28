#!/usr/bin/env python3
"""What the bots went through: python3 tools/bots/report.py logs/*.log"""
import json,sys,statistics as st,os
def load(p): return [json.loads(l[4:]) for l in open(p,errors='ignore') if l.startswith('RUN {')]
for p in sys.argv[1:]:
    R=load(p)
    if not R: print(os.path.basename(p),'nothing'); continue
    won=next((r['run'] for r in R if r['won']),None)
    way=' '.join(f"{r['floor']}-{r['stage']}{'*' if r['won'] else ''}" for r in R)
    print(f"{os.path.basename(p)[:-4]:26s} runs {len(R):2d} won at {won} | {way} | min/run {st.mean(r['min'] for r in R):.1f} | last hp {R[-1]['hp']} arm {R[-1]['armor']} lvl {R[-1]['level']}")
