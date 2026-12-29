"""B8: archived real Android route identity and synthetic timing scenarios.
Never use any result here as a Samsung measurement. No evaluate test switch.
"""
import argparse,copy,hashlib,json,math,zipfile
from pathlib import Path
from analyze_visual import evaluate,ORDER,FLAGS
G3_SHA='a1b78b4f708de20bac54973d06a406cdeca5806cceb31cb5d5893a11b1694648'
G3B_SHA='2effa62896ded394f1b4b5c3515d35e74cb6f3788e8b8250f25c944c63fa1b62'
OBS={'seriesDisturbed':False,'durationDisturbed':False,'screenOff':False,'crash':False}
def read(p,expected,member):
 b=Path(p).read_bytes();assert hashlib.sha256(b).hexdigest()==expected
 with zipfile.ZipFile(p) as z:return json.loads(z.read(member))
def format_record(base,variant,scenario):
 r=copy.deepcopy(base);r.pop('variantEffective',None);r.pop('cpuTelemetry',None)
 r['variant']=variant;r['round']=None;r['thermalRoute']=None
 n=r['committed'];k=r['requestCount'];sim=[min(n,i*50//3)*1000 for i in range(1,k+1)]
 # Fixture values only: known timings to exercise each decision branch.
 # Original identity/digests, route, states/lengths and geometry stay from archived Android.
 target_ms=15 if scenario=='slow' else 7
 r['stepTicks']=[round(r['frequency']*target_ms/1000/17)]*n
 delays=[1000]*k
 if scenario in ('lag','held'):
  for i in range(10,k-3,35):delays[i]=28000 if scenario=='lag' else 90000
 ready=[]
 for t,d in zip(sim,delays):ready.append(max((ready[-1] if ready else 0),t+d))
 r['readyUs']=ready;r['readySimUs']=sim
 r['cpu']=[{'cpuBefore':0,'cpuAfter':0} for _ in sim];r['refreshHz']=[60.0,60.0]
 frames=['shownUs','shownSimUs','held','buildUs','rasterUs','vsyncUs','shownFrameNumbers','timingFrameNumbers']
 for f in frames:r[f]=[]
 if variant in ('CHECK','Z0'):return r
 shown=list(range(0,n*1000+33300,16667));target=[x-33300 for x in shown]
 j=0;held=[]
 for t,x in zip(shown,target):
  while j<len(ready) and ready[j]<=t:j+=1
  held.append(not(j and sim[0]<=x<=sim[j-1]))
 count=len(shown)
 late=[1000]*count
 if scenario=='late':
  late=[25000 if i%5==0 else 1000 for i in range(count)]
 elif scenario=='near':
  late=[25000 if i%30==0 else 1000 for i in range(count)]
 r.update(shownUs=shown,shownSimUs=target,held=held,buildUs=late,rasterUs=[1000]*count,vsyncUs=[v+500000 for v in shown],shownFrameNumbers=list(range(count)),timingFrameNumbers=list(range(count)))
 return r
def fixture(g3,g3b,scenario):
 base=g3b['results'][0];ref=g3['results'][0]['digests'];assert base['digests']==ref
 source=next(r for r in g3b['results'] if r['status']=='PASS_P4' and r['variant']=='A')
 runs=[format_record(base,'CHECK',scenario)]
 for i,v in enumerate(ORDER[1:]):
  r=format_record(source,v,scenario);r['round']=i//3+1;r['pauseBeforeUs']=5000000;runs.append(r)
 for i in range(3):
  r=format_record(source,'Z2',scenario);r['thermalRoute']=i+1;r['thermalWallUs']=(i+1)*90000000;runs.append(r)
 runs.append({'status':'THERMAL_PARTIAL_NOT_EVALUATED','variant':'Z2','thermalRoute':4,'thermalWallUs':300001500,'valid':False,'evaluated':False,'committed':12})
 # Archived device context (not a new device sample); repeat a real cool unplugged sample.
 ds=[copy.deepcopy(g3b['deviceSamples'][0]) for _ in runs]
 doc={k:copy.deepcopy(v) for k,v in g3b.items() if k not in ('variantSupport','results','deviceSamples')}
 doc.update(appVersion='0.10.1+5',results=runs,deviceSamples=ds)
 assert doc['platform']=='android' and doc['releaseMode'] is True
 return doc,ref
def main():
 p=argparse.ArgumentParser();p.add_argument('g3');p.add_argument('g3b');p.add_argument('--out');a=p.parse_args()
 g3=read(a.g3,G3_SHA,'V6-Labor-Messwerte.json')
 g3b=read(a.g3b,G3B_SHA,'Samsung-Exports/V6-Labor-Messwerteb.json')
 expected={'good':'PROPOSE_PLAYABLE_TEST_APP','slow':'KAI_DECISION','held':'PHYSICS_SLOW_HELD_REVIEW','late':'SIMPLIFY_DISPLAY_REVIEW','near':'NEAR_FLUID_REVIEW','lag':'LAG_DECISION'}
 records={}
 for scenario,decision in expected.items():
  d,ref=fixture(g3,g3b,scenario)
  result=evaluate(d,ref,observations=OBS)
  assert result['status']=='REVIEW' and result['next_step']==decision,(scenario,result.get('status'),result.get('next_step'),result.get('groups'))
  records[scenario]={'expected':decision,'actual':result['next_step'],'groups':result['groups']}
  print('B8',scenario,decision,'PASS')
 d,ref=fixture(g3,g3b,'good')
 x=d['results'][2];measured=[i for i,t in enumerate(x['shownSimUs']) if x['readySimUs'][4]<=t<=x['readySimUs'][-2]]
 remove=set(measured[:math.ceil(len(measured)*.06)])
 for k in ('buildUs','rasterUs','vsyncUs','timingFrameNumbers'):x[k]=[v for i,v in enumerate(x[k]) if i not in remove]
 result=evaluate(d,ref,observations=OBS);assert result['status']=='HOLD',result;records['B6_android']=result
 d,ref=fixture(g3,g3b,'good')
 d['results'][0]['digests'][0]='wrong';assert evaluate(d,ref,observations=OBS)['status']=='STOP'
 d,ref=fixture(g3,g3b,'good')
 d['results'].append({'status':'STOP_CANCELLED_MANUAL'});assert evaluate(d,ref,observations=OBS)['status']=='DISCARD_CANCELLED'
 d['results'].append({'status':'STOP_P4'});assert evaluate(d,ref,observations=OBS)['status']=='STOP'
 print('B6/B7 Android full path PASS')
 if a.out:Path(a.out).write_text(json.dumps({'format_test_only':True,'source_archives':[G3_SHA,G3B_SHA],'results':records},indent=2))
if __name__=='__main__':main()
