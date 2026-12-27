class _Frame {
  final String key;
  final int start;
  int children=0;
  _Frame(this.key,this.start);
}
class R197D {
  static const enabled=bool.fromEnvironment('T1_PROFILE',defaultValue:false);
  static final _clock=Stopwatch()..start();
  static final _stack=<_Frame>[];
  static final calls=<String,int>{},incl=<String,int>{},self=<String,int>{},ops=<String,int>{};
  static final ticks=<int>[];
  static int staticTested=0,staticRetained=0,railTested=0,railRetained=0;
  static int prunedEvents=0,prunedIndependentStops=0,maxRawConstraints=0;
  static int normalMasks=0,impactMasks=0,ordinaryIterations=0,persistentIterations=0,receiverIterations=0,
     impactBinarySearches=0,impactBinaryIterations=0;
  static void enter(String key,{int rows=0}){
    if(!enabled)return;
    calls.update(key,(n)=>n+1,ifAbsent:()=>1);
    ops.update(key,(n)=>n+rows,ifAbsent:()=>rows);
    _stack.add(_Frame(key,_clock.elapsedTicks));
  }
  static void leave(String key){
    if(!enabled)return;
    final end=_clock.elapsedTicks;
    final f=_stack.removeLast();
    if(f.key!=key)throw StateError('profile nesting mismatch');
    final elapsed=end-f.start;
    incl.update(key,(n)=>n+elapsed,ifAbsent:()=>elapsed);
    self.update(key,(n)=>n+elapsed-f.children,ifAbsent:()=>elapsed-f.children);
    if(_stack.isNotEmpty)_stack.last.children+=elapsed;
    if(key=='native_tick' && !const bool.fromEnvironment('PINBALL_R193_LAB'))ticks.add(elapsed);
  }
  static Map<String,Object> snapshot()=>{
    'staticTested':staticTested,'staticRetained':staticRetained,'railTested':railTested,'railRetained':railRetained,'prunedEvents':prunedEvents,'prunedIndependentStops':prunedIndependentStops,'maxRawConstraints':maxRawConstraints,'frequency':_clock.frequency,'calls':calls,'inclusiveTicks':incl,'exclusiveTicks':self,
    'operations':ops,'tickDurations':ticks,'normalMasks':normalMasks,'impactMasks':impactMasks,
    'ordinaryIterations':ordinaryIterations,'persistentIterations':persistentIterations,
    'receiverIterations':receiverIterations,'impactBinarySearches':impactBinarySearches,
    'impactBinaryIterations':impactBinaryIterations,'stackDepth':_stack.length,
  };
}
