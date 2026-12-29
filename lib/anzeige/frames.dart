import 'dart:typed_data';

/// The worker sends a copy of the last committed sample; wall time and simulated
/// time use the same per-route Stopwatch, not Flutter's frame timestamp clock.
class Sample {
  final int simUs, readyUs;
  final Float64List values;
  Sample(this.simUs,this.readyUs,this.values);
}
class RouteFrames {
  final samples=<Sample>[];
  final readyUs=<int>[], readySimUs=<int>[];
  final shownUs=<int>[], shownSimUs=<int>[];
  final held=<bool>[];
  Float64List? displayed;
  int _cursor=0;
  void add(int tick,int ready,Float64List state) {
    final t=tick*1000;
    if(state.length!=52||samples.isNotEmpty&&(t<=samples.last.simUs||ready<samples.last.readyUs))throw StateError('invalid display sample order');
    samples.add(Sample(t,ready,state));readyUs.add(ready);readySimUs.add(t);
  }
  Float64List? frame(int now,{int lagUs=33300,bool record=true}) {
    final target=now-lagUs;
    bool missing=true;
    while(_cursor+1<samples.length&&samples[_cursor+1].simUs<target)_cursor++;
    if(samples.isNotEmpty) {
      final a=samples[_cursor];
      if(a.simUs==target){displayed=Float64List.fromList(a.values);missing=false;}
      else if(_cursor+1<samples.length) {
        final b=samples[_cursor+1];
        if(a.simUs<=target&&target<=b.simUs){
          final f=(target-a.simUs)/(b.simUs-a.simUs);
          displayed=Float64List.fromList(List.generate(52,(i)=>a.values[i]+(b.values[i]-a.values[i])*f));
          missing=false;
        }
      }
    }
    if(record){shownUs.add(now);shownSimUs.add(target);held.add(missing);}
    return displayed;
  }
}
