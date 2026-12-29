"""Non-device unit tests for REV2 classification; no rows used in A7 proof."""
import unittest
from analyze_visual import alternate,evaluate_run
class AnalyzerTest(unittest.TestCase):
 def test_alternate_uses_actual_receipt(self):
  r={'readyUs':[17000,35000,90000],'readySimUs':[16000,33000,50000],'shownUs':[70000,90000]}
  self.assertEqual(alternate(r,33300,0),1.0)
  self.assertEqual(alternate(r,25000,0),1.0)
 def fixture(self):
  n=100
  return {'status':'PASS_P4','valid':True,'evaluated':True,'deviceEquivalent':True,'committed':n,'stateValueCount':n*52,'fault':None,'constraintFault':None,'fallbackFailure':None,'precisionFailures':0,'cycles':[{}, {'finish':n}],'drains':[{'id':'A-shooter','number':1},{'id':'B-route','number':1},{'id':'B-route','number':2}],'stepTicks':[100]*n,'frequency':1000000,'readyUs':[17000,34000,51000,67000,84000,101000],'readySimUs':[16000,33000,50000,66000,83000,100000],'requestCount':6,'cpu':[{'cpuBefore':1,'cpuAfter':2}]*6,'variant':'Z2','shownUs':[100000,120000,140000],'shownSimUs':[66700,86700,106700],'held':[True,False,False],'buildUs':[30000,800,800],'rasterUs':[30000,800,800],'vsyncUs':[100,20100,40100],'shownFrameNumbers':[4,5,6],'timingFrameNumbers':[4,5,6]}
 def test_warmup_and_separate_frame_clock(self):
  r=evaluate_run(self.fixture(),100)
  self.assertEqual(r['held'],0);self.assertEqual(r['late'],0);self.assertEqual(r['warmup_held'],1);self.assertEqual(r['warmup_late'],1);self.assertEqual(r['fluidity'],'fluid')
 def test_each_bad_metric_dominates(self):
  x=self.fixture();x['held'][-1]=True
  self.assertEqual(evaluate_run(x,100)['fluidity'],'stutter')
  x=self.fixture();x['buildUs'][-1]=21000
  self.assertEqual(evaluate_run(x,100)['fluidity'],'stutter')
 def test_missing_frame_timing_is_not_device_success(self):
  x=self.fixture()
  x['buildUs']=x['rasterUs']=x['vsyncUs']=[]
  with self.assertRaises(ValueError):evaluate_run(x,100)
  self.assertEqual(evaluate_run(x,100,True)['fluidity'],'UNMEASURED_SYNTHETIC_CLOCK')
if __name__=='__main__':unittest.main()
