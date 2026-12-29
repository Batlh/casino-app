"""Independent REV2 +5 measurement evaluator; no device access or fabricated samples."""
import argparse, json, statistics, math, hashlib
from pathlib import Path
from collections import Counter
import zipfile

ORDER=['CHECK','Z0','Z1','Z2','Z1','Z2','Z0','Z2','Z0','Z1']
G3_SHA='a1b78b4f708de20bac54973d06a406cdeca5806cceb31cb5d5893a11b1694648'
FLAGS={'ANSCHLAG':True,'ABBRUCH':False,'P3B_STRICT':True,'R196_BROADPHASE':True,'T1_PROFILE':False,'PINBALL_R193_LAB':True}
FRAME=['shownUs','shownSimUs','held','buildUs','rasterUs','vsyncUs']
class Hold(ValueError):
    def __init__(self,reason,coverage=None,run=None):
        super().__init__(reason);self.coverage=coverage;self.run=run
def require(ok,why):
    if not ok: raise ValueError(why)
def rank(values,p):return sorted(values)[math.ceil(len(values)*p)-1]
def med(values):return statistics.median(values)
def rate(values):return sum(values)/len(values) if values else None
def strictly(xs):return all(a<b for a,b in zip(xs,xs[1:]))
def ints(xs):return isinstance(xs,list) and all(type(x)==int for x in xs)
def alternate(run,lag,start=None):
    # Compare arrival on the actual wall clock at this lag. Each alternative
    # has its own desired simulation times and its own terminal exclusion.
    ready,sim=run['readyUs'],run['readySimUs'];idx=0
    results=[];terminal=[]
    if start is None:start=sim[4]+lag
    for t in run['shownUs']:
        while idx<len(ready) and ready[idx]<=t:idx+=1
        target=t-lag
        if t>=start:
            missing=not(idx and sim[0]<=target<=sim[idx-1])
            (results if target<=sim[-2] else terminal).append(missing)
    return rate(results),{'frames':len(terminal),'held':rate(terminal)}
def evaluate_run(r,n,allow_synthetic=False):
    require(r['status']=='PASS_P4' and all(r[k] is True for k in ('valid','evaluated','deviceEquivalent')),'invalid complete route')
    require(r['committed']==n and r['stateValueCount']==n*52,'state length')
    require(r['fault'] is None and r['constraintFault'] is None and r['fallbackFailure'] is None and r['precisionFailures']==0,'physics fault')
    require(len(r['cycles'])==2 and r['cycles'][-1]['finish']==n,'cycle length')
    require(sorted((x['id'],x['number']) for x in r['drains'])==[('A-shooter',1),('B-route',1),('B-route',2)],'drains')
    ticks=r['stepTicks'];freq=r['frequency']
    require(ints(ticks) and len(ticks)==n and freq>0,'tick timing')
    bucket=[sum(ticks[(i-1)*50//3:i*50//3])*1000/freq for i in range(1,n*3//50+1)]
    require(len(bucket)>5,'too few blocks')
    ready,sim,cpu=r['readyUs'],r['readySimUs'],r['cpu']
    require(ints(ready) and ints(sim) and len(ready)==len(sim)==len(cpu)==r['requestCount'],'block telemetry')
    require(all(a<=b for a,b in zip(ready,ready[1:])) and all(a<=b for a,b in zip(sim,sim[1:])),'block order')
    start=sim[4]+33300
    out={'warmup_ms':bucket[:5],'p95_ms':rank(bucket[5:],.95),'cpu_before':dict(Counter(str(x['cpuBefore']) for x in cpu[5:])),
         'cpu_after':dict(Counter(str(x['cpuAfter']) for x in cpu[5:])),'p95_class':'good' if rank(bucket[5:],.95)<=8 else 'tight' if rank(bucket[5:],.95)<=12 else 'slow'}
    require(all(isinstance(r[k],list) for k in FRAME),'frame fields')
    if r['variant'] in ('CHECK','Z0'):
        require(all(not r[k] for k in FRAME),'nonvisual frame data');return out
    shown,target,held,bld,rast,vsync=(r[k] for k in FRAME)
    require(ints(shown) and ints(target) and len(shown)==len(target)==len(held) and all(type(x)==bool for x in held),'shown frame arrays')
    require(strictly(shown) and all(x-y==33300 for x,y in zip(shown,target)),'frame clock')
    require(ints(vsync) and ints(bld) and ints(rast) and len(vsync)==len(bld)==len(rast),'Flutter timing arrays')
    end=sim[-2]
    warm=[h for t,h in zip(target,held) if t<sim[4]]
    measured=[h for t,h in zip(target,held) if sim[4]<=t<=end]
    terminal=[h for t,h in zip(target,held) if t>end]
    require(bool(measured),'no measured display')
    out.update(held=rate(measured),warmup_held=rate(warm),measured_frames=len(measured),
               route_end={'frames':len(terminal),'held':rate(terminal)})
    for lag in (16700,25000,41700,50000):
        alt,tail=alternate(r,lag)
        out['alternate_'+str(lag)]=alt
        out['route_end']['alternate_'+str(lag)]=tail
    if not vsync:raise Hold('FrameTiming coverage 0.000% below 95%',0,{'variant':r.get('variant'),'round':r.get('round'),'thermalRoute':r.get('thermalRoute')})
    require(strictly(vsync),'unordered Flutter frame timings')
    # Match frame IDs, not timestamps: the two independent clocks need no offset estimate.
    frame_ids=r['shownFrameNumbers']; timing_ids=r['timingFrameNumbers']
    require(ints(frame_ids) and len(frame_ids)==len(shown) and len(set(frame_ids))==len(shown),'shown frame IDs')
    require(ints(timing_ids) and len(timing_ids)==len(vsync) and len(set(timing_ids))==len(vsync),'timing frame IDs')
    by_id=dict(zip(frame_ids,target))
    require(all(i in by_id for i in timing_ids),'foreign timing frames')
    covered=sum(sim[4]<=by_id[i]<=end for i in timing_ids)
    coverage=covered/len(measured)
    if coverage<.95:raise Hold(f'FrameTiming coverage {coverage:.3%} below 95%',coverage,{'variant':r.get('variant'),'round':r.get('round'),'thermalRoute':r.get('thermalRoute')})
    require(len(vsync)>=2,'insufficient timing intervals')
    duration=med([b-a for a,b in zip(vsync,vsync[1:])])
    warm_late=[a>duration or b>duration for i,a,b in zip(timing_ids,bld,rast) if by_id[i]<sim[4]]
    late=[a>duration or b>duration for i,a,b in zip(timing_ids,bld,rast) if sim[4]<=by_id[i]<=end]
    end_late=[a>duration or b>duration for i,a,b in zip(timing_ids,bld,rast) if by_id[i]>end]
    coverage=len(late)/len(measured)
    out['timing_coverage']=coverage
    out['route_end'].update(timed_frames=len(end_late),late=rate(end_late))
    if coverage<.95:raise Hold(f'FrameTiming coverage {coverage:.3%} below 95%',coverage,{'variant':r.get('variant'),'round':r.get('round'),'thermalRoute':r.get('thermalRoute')})
    require(bool(late),'no measured Flutter timings')
    intervals=[b-a for a,b in zip(vsync,vsync[1:])]
    out['omitted_frame_gaps']=sum(x>1.5*duration for x in intervals)
    out['estimated_omitted_frames']=sum(max(0,round(x/duration)-1) for x in intervals if x>1.5*duration)
    h,l=out['held'],rate(late)
    out.update(late=l,warmup_late=rate(warm_late),frame_duration_us=duration,fluidity='fluid' if h<=.001 and l<=.01 else 'near' if h<=.01 and l<=.05 else 'stutter')
    return out
def _evaluate(doc,reference,allow_synthetic=False,observations=None):
    require(doc['appVersion']=='0.10.1+5' and doc['buildFlags']==FLAGS,'build/version mismatch')
    require('variantSupport' not in doc,'obsolete header')
    runs=doc['results']
    if isinstance(observations,dict) and observations.get('crash') is True:return {'status':'STOP','reason':'reported crash'}
    require(bool(runs),'no routes')
    require(all('variantEffective' not in r for r in runs),'obsolete variant field')
    cancelled={'STOP_CANCELLED_MANUAL','STOP_CANCELLED_LIFECYCLE'}
    # Actual physics/crash/incorrect digest wins even if a later record says cancelled.
    if any(str(r['status']).startswith('STOP') and r['status'] not in cancelled|{'STOP_DEVICE'} for r in runs):
        return {'status':'STOP','reason':'non-cancellation STOP in export'}
    if any((r.get('status')=='PASS_P4' and (r.get('fault') is not None or r.get('deviceEquivalent') is not True)) or r.get('constraintFault') is not None or r.get('fallbackFailure') is not None or (r.get('precisionFailures') or 0)>0 for r in runs):
        return {'status':'STOP','reason':'physics fault'}
    checks=[r for r in runs if r.get('variant')=='CHECK' and r.get('status')=='PASS_P4']
    if any(r.get('digests')!=reference for r in checks):
        return {'status':'STOP','reason':'CHECK digest mismatch'}
    if isinstance(observations,dict) and observations.get('crash') is True:
        return {'status':'STOP','reason':'reported crash'}
    if any(r['status'] in cancelled for r in runs):
        return {'status':'DISCARD_CANCELLED','reason':'manual or lifecycle cancellation'}
    if isinstance(observations,dict) and any(observations.get(k) is True for k in ('seriesDisturbed','durationDisturbed','screenOff')):
        return {'status':'DISCARD_DISTURBED','reason':'reported disturbance'}
    if any(r['status']=='STOP_DEVICE' for r in runs):return {'status':'HOLD','reason':'device condition STOP'}
    if allow_synthetic and [r['variant'] for r in runs] in (ORDER[:4],ORDER):
        n=17287
        require(runs[0]['digests']==reference,'Windows exact digest mismatch')
        if len(runs)==10:
            require(all(r['round']==i//3+1 and r['pauseBeforeUs']==5000000 for i,r in enumerate(runs[1:10])),'synthetic order/pause')
        return {'status':'A7_EXPORT_SCHEMA_ACCEPTED_SYNTHETIC_TEST_TIMING_NOT_DEVICE_RESULT','runs':[evaluate_run(r,n,True) for r in runs]}
    require(doc['platform']=='android' and doc['releaseMode'] is True,'not actual Android release export')
    require(isinstance(observations,dict) and all(observations.get(k) is False for k in ('seriesDisturbed','durationDisturbed','screenOff','crash')),'disturbance observations missing or positive')
    require([r['variant'] for r in runs[:10]]==ORDER,'series order')
    require(runs[0]['digests']==reference,'G3 CHECK digest mismatch')
    require(all(r['round']==i//3+1 and r['pauseBeforeUs']>=5000000 for i,r in enumerate(runs[1:10])),'round/pause')
    n=len(reference);series=[evaluate_run(r,n) for r in runs[:10]]
    thermal=runs[10:];complete=[r for r in thermal if r['status']=='PASS_P4']
    require(len(complete)>=3 and thermal[-1]['thermalWallUs']>=300000000,'thermal duration incomplete')
    require(all(r['variant']=='Z2' and r['thermalRoute']==i+1 for i,r in enumerate(thermal)),'thermal order')
    require(all(r['status']=='PASS_P4' for r in thermal[:-1]),'partial placement')
    require(thermal[-1]['status'] in ('PASS_P4','THERMAL_PARTIAL_NOT_EVALUATED'),'unknown terminal state')
    ds=doc['deviceSamples'];require(bool(ds),'missing device samples')
    require(all(x['plugged']==0 and x['powerSave'] is False for x in ds),'disturbed device')
    require(ds[0]['thermalStatus']==0 and ds[0]['temperatureTenthsC']<=350 and 50<=100*ds[0]['level']/ds[0]['scale']<=100,'start conditions')
    require(all(x['thermalStatus']<2 for x in ds[:11]),'warm series')
    require(all(x['thermalStatus']<3 and x['temperatureTenthsC']<=430 for x in ds),'thermal limit')
    therm=[evaluate_run(r,n) for r in complete]
    def group(xs):
        p=med([x['p95_ms'] for x in xs]);h=med([x['held'] for x in xs]) if 'held' in xs[0] else None
        l=med([x['late'] for x in xs]) if 'late' in xs[0] else None
        alternatives={f'alternate_{lag}':med([x[f'alternate_{lag}'] for x in xs]) if f'alternate_{lag}' in xs[0] else None for lag in (16700,25000,41700,50000)}
        return {**alternatives,'p95_ms':p,'p95_class':'good' if p<=8 else 'tight' if p<=12 else 'slow','held':h,'late':l,
                'fluidity':None if h is None else 'fluid' if h<=.001 and l<=.01 else 'near' if h<=.01 and l<=.05 else 'stutter'}
    groups={v:group([x for r,x in zip(runs,series) if r['variant']==v]) for v in ['Z0','Z1','Z2']}
    groups['thermal_Z2']=group(therm[-3:])
    groups['relative_Z0']={v:groups[v]['p95_ms']/groups['Z0']['p95_ms'] for v in ['Z1','Z2']}
    checked=[groups['Z2'],groups['thermal_Z2']]
    if any(x['held']>.01 for x in checked) and all(x['alternate_50000'] is not None and x['alternate_50000']<=.01 for x in checked):next_step='LAG_DECISION'
    elif any(x['held']>.01 for x in checked):next_step='PHYSICS_SLOW_HELD_REVIEW'
    elif any(x['late']>.05 for x in checked):next_step='SIMPLIFY_DISPLAY_REVIEW'
    elif any(x['p95_ms']>12 for x in checked):next_step='KAI_DECISION'
    elif all(x['fluidity']=='fluid' for x in checked):next_step='PROPOSE_PLAYABLE_TEST_APP'
    else:next_step='NEAR_FLUID_REVIEW'
    return {'status':'REVIEW','series':series,'thermal':therm,'groups':groups,'next_step':next_step}
def evaluate(doc,reference,allow_synthetic=False,observations=None):
    try:return _evaluate(doc,reference,allow_synthetic,observations)
    except Hold as exc:return {'status':'HOLD','reason':str(exc),'timing_coverage':exc.coverage,'run':exc.run}

def main():
    p=argparse.ArgumentParser();p.add_argument('export');p.add_argument('reference');p.add_argument('--synthetic-windows',action='store_true');p.add_argument('--observations');a=p.parse_args()
    raw=Path(a.reference).read_bytes()
    if a.synthetic_windows:ref=json.loads(raw)
    else:
        require(hashlib.sha256(raw).hexdigest()==G3_SHA,'G3 archive SHA')
        with zipfile.ZipFile(a.reference) as z:ref=json.loads(z.read('V6-Labor-Messwerte.json'))['results'][0]['digests']
    try:out=evaluate(json.loads(Path(a.export).read_text()),ref,a.synthetic_windows,json.loads(Path(a.observations).read_text()) if a.observations else None)
    except (ValueError,TypeError,KeyError,IndexError) as e:
        print(json.dumps({'status':'HOLD_OR_STOP','reason':str(e)},indent=2));raise SystemExit(1)
    print(json.dumps(out,indent=2))
    if out.get('status') in ('HOLD','STOP'):raise SystemExit(1)
if __name__=='__main__':main()
