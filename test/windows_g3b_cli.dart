import 'dart:io';
import 'dart:convert';
import '../lib/worker.dart';
import '../lib/asset_hashes.dart';
import 'package:crypto/crypto.dart';
Future<void> main()async{
 final inputs=<String,String>{};for(final e in assetHashes.entries){final bytes=File('assets/${e.key}').readAsBytesSync();if(sha256.convert(bytes).toString()!=e.value)throw StateError('asset SHA');inputs[e.key]=utf8.decode(bytes);}
 final port=V6Port();await port.start();try{
  for(final v in ['CHECK','Z0','Z1','Z2']){final r=await executeRoute(port,assets:inputs,windows:true,correctness:v=='CHECK',paced:v!='CHECK',variant:v);if(r['status']!='PASS_P4'||r['committed']!=17287||r['deviceEquivalent']!=true)throw StateError('V2/V3 $v ${r['status']} ${r['committed']}');if(v=='CHECK'&&jsonEncode(r['digests'])!=inputs['reference_digests.json']!.trim())throw StateError('digest mismatch');File('../V2-V3-$v.json').writeAsStringSync(jsonEncode(r));print('V2/V3 $v PASS ${r['committed']} ticks ${r['stateValueCount']} state values');}
 }finally{await port.close();}
}
