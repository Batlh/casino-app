"""Non-device tests for REV2 +5, fixtures explicitly synthetic."""
import unittest
from analyze_visual import alternate,evaluate_run,evaluate,Hold,FLAGS
class AnalyzerTest(unittest.TestCase):
 def fixture(self):
  n=1000;sim=[k*50//3*1000 for k in range(1,61)]
  target=list(range(0,1030001,5000));shown=[x+33300 for x in target]
  return {'status':'PASS_P4','valid':True,'evaluated':True,'deviceEquivalent':True,'committed':n,'stateValueCount':n*52,'fault':None,'constraintFault':None,'fallbackFailure':None,'precisionFailures':0,'cycles':[{}, {'finish':n}],'drains':[{'id':'A-shooter','number':1},{'id':'B-route','number':1},{'id':'B-route','number':2}],'stepTicks':[100]*n,'frequency':1000000,'readyUs':[x+1000 for x in sim],'readySimUs':sim,'requestCount':60,'cpu':[{'cpuBefore':1,'cpuAfter':2}]*60,'variant':'Z2','shownUs':shown,'shownSimUs':target,'held':[False]*len(target),'buildUs':[800]*len(target),'rasterUs':[800]*len(target),'vsyncUs':[100+i*5000 for i in range(len(target))],'shownFrameNumbers':list(range(len(target))),'timingFrameNumbers':list(range(len(target)))}
 def test_B4_late_terminal_excluded(self):
  x=self.fixture();end=x['readySimUs'][-2];x['readyUs'][-1]+=100000
  x['held']=[t>end for t in x['shownSimUs']]
  for i,t in enumerate(x['shownSimUs']):
   if t>end:x['buildUs'][i]=30000
  r=evaluate_run(x,1000);self.assertEqual(r['held'],0);self.assertEqual(r['late'],0);self.assertEqual(r['route_end']['held'],1);self.assertEqual(r['route_end']['late'],1)
  self.assertEqual(r['alternate_50000'],0)
 def test_B5_late_middle_counted(self):
  x=self.fixture();x['held'][100]=True;x['buildUs'][100]=30000
  x['readyUs'][30]+=50000
  for i in range(31,60):x['readyUs'][i]=max(x['readyUs'][i],x['readyUs'][i-1])
  r=evaluate_run(x,1000);self.assertGreater(r['held'],0);self.assertGreater(r['late'],0);self.assertGreater(r['alternate_16700'],0)
 def test_B6_missing_six_percent(self):
  x=self.fixture();meas=[i for i,t in enumerate(x['shownSimUs']) if x['readySimUs'][4]<=t<=x['readySimUs'][-2]]
  remove=set(meas[:int(len(meas)*.06)+1])
  for k in ('buildUs','rasterUs','vsyncUs','timingFrameNumbers'):x[k]=[v for i,v in enumerate(x[k]) if i not in remove]
  with self.assertRaisesRegex(Hold,'coverage.*below 95%'):evaluate_run(x,1000)
 def test_omissions_not_scored(self):
  x=self.fixture();x['vsyncUs']=[v+(5000 if i>=100 else 0) for i,v in enumerate(x['vsyncUs'])]
  r=evaluate_run(x,1000);self.assertEqual(r['omitted_frame_gaps'],1);self.assertEqual(r['fluidity'],'fluid')
 def test_B7_precedence(self):
  ref=['hash'];good={'status':'PASS_P4','variant':'CHECK','deviceEquivalent':True,'digests':ref}
  def assess(rows,obs=None):return evaluate({'appVersion':'0.10.1+5','buildFlags':FLAGS,'results':rows},ref,observations=obs)['status']
  for s in ('STOP_CANCELLED_MANUAL','STOP_CANCELLED_LIFECYCLE'):
   c={'status':s};self.assertEqual(assess([good,c]),'DISCARD_CANCELLED')
   self.assertEqual(assess([good,{'status':'STOP_P4'},c]),'STOP')
   self.assertEqual(assess([dict(good,digests=['wrong']),c]),'STOP')
   self.assertEqual(assess([good,c],{'crash':True}),'STOP')
  self.assertEqual(assess([good],{'seriesDisturbed':True}),'DISCARD_DISTURBED')
  self.assertEqual(assess([{'status':'STOP_P4'}],{'seriesDisturbed':True}),'STOP')
if __name__=='__main__':unittest.main()
