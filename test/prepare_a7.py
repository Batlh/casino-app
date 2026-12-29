"""Reorder exact A3 app export rows only; do not synthesize timing or physics data."""
import copy,json,sys
from pathlib import Path
src,dst=map(Path,sys.argv[1:])
raw=json.loads(src.read_bytes())
by={x['variant']:x for x in raw['results']}
assert list(by)==['CHECK','Z0','Z1','Z2']
result=[copy.deepcopy(by['CHECK'])]
for i,order in enumerate([['Z0','Z1','Z2'],['Z1','Z2','Z0'],['Z2','Z0','Z1']],1):
    for v in order:
        row=copy.deepcopy(by[v]);row['round']=i;row['pauseBeforeUs']=5_000_000;result.append(row)
raw['results']=result
dst.write_text(json.dumps(raw,separators=(',',':'),ensure_ascii=False),encoding='utf-8')
