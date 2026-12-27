import 'spatial.dart';
import 'compact_return_r73c.dart';
import 'upper_join_r53.dart';
import 'aperture_r70.dart';
import 'unified_mechanisms.dart';
import 'plunger.dart';
/// Alternative physical moving tray + independently retracting rear gate.
/// Removes persistent tangent slide against a long fixed shaft, while actual
/// walls travel with tray. It is a separate geometry candidate, no solver edit.
class CompactTrayR73C extends CompactReturnR73C {
 CompactTrayR73C(JoinedUpper lab):super(lab);
 @override List<Triangle> route()=>super.route().where((f)=>!f.partId.startsWith('compact:shaft:')).toList();
 List<Triangle> trayFaces(){final fs=[...aperture.plate()];const e=.001;const up=V(0,0,18);for(final y in [-ApertureLayout.half+e,ApertureLayout.half-e]){final a=aperture.mapped(ApertureLayout.u0+e,y), b=aperture.mapped(ApertureLayout.u1-e,y);quad(fs,'compact:tray-side:$y',a,b,b+up,a+up,mu:0);}return fs;}
 List<Triangle> gateFaces(){final fs=<Triangle>[];const e=.001;final a=aperture.mapped(ApertureLayout.u0+e,-ApertureLayout.half+e), b=aperture.mapped(ApertureLayout.u0+e,ApertureLayout.half-e);const up=V(0,0,25);quad(fs,'compact:rear-gate',a,b,b+up,a+up,mu:0);return fs;}
 CoupledMeshRail mechanism(List<Triangle> faces,{bool top=false})=>CoupledMeshRail(Scene(10,faces),PinballPlunger(origin:V(0,0,-stroke),axis:const V(0,0,1),mass:.5,radius:1,min:0,max:stroke,equilibrium:0,spring:0,damping:60,restitution:0,q:top?stroke:0));
 @override CoupledMeshRail lift()=>mechanism(trayFaces());
 CoupledMeshRail gate()=>mechanism(gateFaces());
}
