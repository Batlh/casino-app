import 'multi_epoch_r189.dart';
import 'rule_events.dart';
import 'spatial.dart';
const p1=('P1',1,1),p2=('P2',1,2),bad=('X',1,1);
int checks=0;
void check(bool v,String label){if(!v)throw StateError(label);checks++;}
void reject(void Function() f,String label){try{f();}on StateError{checks++;return;}throw StateError('accepted $label');}
PhysicsEvent e(String id,int t,int us,[int ordinal=0])=>PhysicsEvent(id,t,ordinal,us/1000000,const V(0,0,0));
final p0=e('plunger:0',2012,2011471),d1=e('drain',23800,23799385),r1=e('plunger:0',30109,30108471),d2=e('drain',37130,37129500),r2=e('plunger:0',43685,43684471),d3=e('drain',48430,48429989);
MultiEpochPolicy pending(){final a=MultiEpochPolicy(21787914);a.initialContact(p1,p0,[p0],2012,qualified:true);a.drain(p1,d1,[d1],[d1],23800);return a;}
void main(){
 final a=MultiEpochPolicy(21787914);int permits=0,launches=0,arms=0;
 void permit(){permits++;}void launch(){launches++;}void arm(){arms++;}
 void reserve(MultiEpochPolicy x,Owner owner,int tick,{bool seat=true,bool cap=true,bool explicit=true,void Function()? pp,void Function()? ll})=>x.reserve(owner,tick,currentSeat:seat,capacity:cap,explicitCommand:explicit,permit:pp??permit,launch:ll??launch);
 reject(()=>a.initialContact(bad,p0,[p0],2012,qualified:true),'wrong initial owner');
 reject(()=>a.initialContact(p1,p0,[p0],2012,qualified:false),'no seat');
 reject(()=>a.initialContact(p1,p0,[],2012,qualified:true),'not committed');
 a.initialContact(p1,p0,[p0],2012,qualified:true);check(a.state==TurnState.playing,'initial');
 reject(()=>a.initialContact(p1,p0,[p0],2012,qualified:true),'duplicate initial');
 reject(()=>a.drain(bad,d1,[d1],[d1],23800),'wrong drain owner');
 reject(()=>a.drain(p1,d1,[d1],[d1],23801),'wrong tick');
 reject(()=>a.drain(p1,d1,[d1],[e('drain',23800,23799385)],23800),'not identical history');
 reject(()=>a.drain(p1,d1,[d1,d1],[d1],23800),'duplicate frame drain');
 a.drain(p1,d1,[d1],[d1],23800);check(a.state==TurnState.pending&&a.claims==1,'inclusive');
 reject(()=>a.drain(p1,d1,[d1],[d1],23800),'duplicate drain');
 reject(()=>a.advance(p1,p2,currentSeat:true),'claim cannot skip');
 reject(()=>reserve(a,p1,30097,seat:false),'no seat');reject(()=>reserve(a,p1,30097,cap:false),'no capacity');reject(()=>reserve(a,p1,30097,explicit:false),'implicit reserve');reject(()=>reserve(a,bad,30097),'wrong reserve owner');check(permits==0&&launches==0,'no native side effects on rejects');
 reserve(a,p1,30097);check(a.state==TurnState.reservedRetry&&permits==1&&launches==1,'reserved');
 reject(()=>reserve(a,p1,30097),'duplicate reserve');
 reject(()=>a.contact(p1,r1,[r1],30097,arm:arm),'too early');
 reject(()=>a.contact(p1,r1,[r1,d1],30109,arm:arm),'drain same frame');
 reject(()=>a.contact(p1,r1,[r1,r1],30109,arm:arm),'duplicate contact frame');
 reject(()=>a.contact(bad,r1,[r1],30109,arm:arm),'wrong contact owner');check(arms==0,'no arm before valid contact');
 a.contact(p1,r1,[r1],30109,arm:arm);check(a.retries==1&&a.spent&&a.startUs==2011471&&arms==1,'retry consumed after arm');
 reject(()=>a.contact(p1,r1,[r1],30109,arm:arm),'duplicate contact');
 a.drain(p1,d2,[d2],[d1,d2],37130);check(a.state==TurnState.ended&&a.drainCount==2,'second unprotected');
 reject(()=>reserve(a,p1,43673),'no implicit advance');reject(()=>a.advance(p1,p2,currentSeat:false),'no current seat for advance');reject(()=>a.advance(p1,('P2',1,3),currentSeat:true),'skipped epoch');reject(()=>a.advance(p1,('P1',1,2),currentSeat:true),'identical logical owner');
 a.advance(p1,p2,currentSeat:true);check(a.state==TurnState.ready&&a.advances==1&&permits==1&&launches==1,'advance alone no serve');
 reject(()=>a.advance(p1,p2,currentSeat:true),'duplicate advance');reject(()=>reserve(a,p1,43673),'old token');reject(()=>reserve(a,p2,43673,seat:false),'revalidate current seat');reject(()=>reserve(a,p2,43673,explicit:false),'separate explicit launch');
 reserve(a,p2,43673);check(a.state==TurnState.reservedFresh&&permits==2&&launches==2,'fresh reserve');reject(()=>a.contact(p1,r2,[r2],43685,arm:arm),'stale token');
 a.contact(p2,r2,[r2],43685,arm:arm);check(a.freshLaunches==1&&a.startUs==43684471&&!a.spent&&a.retries==1,'fresh time');
 reject(()=>a.drain(p2,d1,[d1],[d1,d2,d1],23800),'stale drain duplicate');a.drain(p2,d3,[d3],[d1,d2,d3],48430);check(a.state==TurnState.pending&&a.claims==2&&d3.micros-a.startUs! ==4745518,'third fresh claim');reject(()=>reserve(a,p2,55245,cap:false),'no fourth input');check(a.state==TurnState.pending&&permits==2&&launches==2&&arms==2,'final pending');
 final b=pending();reject(()=>reserve(b,p1,30097,pp:()=>throw StateError('native permit failed')),'permit failure');check(b.state==TurnState.fault&&b.retries==0&&b.permitTick==null,'fail closed permit');reject(()=>reserve(b,p1,30097),'no uncertain retry');
 final c=pending();reject(()=>reserve(c,p1,30097,ll:()=>throw StateError('native launch failed')),'launch failure');check(c.state==TurnState.fault&&c.retries==0,'fail closed launch');
 final f=pending();reserve(f,p1,30097);reject(()=>f.contact(p1,r1,[r1],30109,arm:()=>throw StateError('native arm failed')),'arm failure');check(f.state==TurnState.fault&&!f.spent&&f.retries==0,'native arm before consumption');reject(()=>f.contact(p1,r1,[r1],30109,arm:arm),'no retry failed arm');
 for(final limit in [21787913,null]){final x=MultiEpochPolicy(limit);x.initialContact(p1,p0,[p0],2012,qualified:true);x.drain(p1,d1,[d1],[d1],23800);check(x.state==TurnState.ended&&x.claims==0,'boundary control');}
 print('PASS $checks policy assertions; synthetic fixture only');
}
