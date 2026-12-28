import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labor/asset_hashes.dart';
import 'package:labor/main_pinball_v6_labor.dart' as app;
import 'package:labor/worker.dart';
import 'sim_android_cpu.dart';
void main(){
 test('P2 actual Windows worker to actual app exportPayload',()async{
  expect(Platform.isWindows,true);expect(kReleaseMode,true,reason:'P2 export must report actual release define, not patched JSON');
  final inputs=<String,String>{};for(final e in assetHashes.entries){final bytes=File('assets/${e.key}').readAsBytesSync();expect(sha256.convert(bytes).toString(),e.value);inputs[e.key]=utf8.decode(bytes);}
  final port=V6Port(injectedCpuApi:SimAndroidCpu());await port.start();
  try{
   final support=Map<String,bool>.from((await port.send('probe'))['variantSupport'] as Map);
   expect(support,{'A':true,'B':true,'C':true,'D':true});final results=<Map<String,Object?>>[];
   for(final v in ['CHECK','A','B','C','D','UNPACED']){
    final r=await executeRoute(port,assets:inputs,windows:true,correctness:v=='CHECK',paced:v!='CHECK'&&v!='UNPACED',variant:v);
    expect(r['status'],'PASS_P4');expect(r['committed'],17287);expect(r['deviceEquivalent'],true);expect(r['stateValueCount'],898924);expect(r['variantEffective'],v=='B'||v=='C'?true:null);
    if(v=='CHECK')expect(r['digests'],jsonDecode(inputs['reference_digests.json']!));
    results.add(app.acceptedRun(r));print('P2 $v PASS: ${r['committed']} ticks ${r['stateValueCount']} state values');
   }
   final bytes=app.exportPayload(results,[],support);final out=File('../P2-app-export-raw.json');out.writeAsBytesSync(bytes,flush:true);print('P2 APP EXPORT SHA ${sha256.convert(bytes)} ${out.absolute.path}');
  }finally{await port.close();}
 },timeout:const Timeout(Duration(minutes:5)));
}
