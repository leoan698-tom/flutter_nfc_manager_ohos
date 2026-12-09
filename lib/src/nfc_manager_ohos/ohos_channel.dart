import 'package:flutter/services.dart';
import 'package:nfc_manager/src/nfc_manager/nfc_manager.dart';

const MethodChannel nfcOhosChannel =
    MethodChannel('dev.flutter.plugins.nfc_manager/ohos');

Map<String, dynamic>? extractOhosTagMap(NfcTag tag) {
  // ignore: invalid_use_of_protected_member
  final raw = tag.data;
  if (raw is Map) {
    return Map<String, dynamic>.from(raw);
  }
  return null;
}

Uint8List toUint8List(Object? value) {
  if (value is Uint8List) return value;
  if (value is List) {
    return Uint8List.fromList(value.map((e) => (e as int) & 0xff).toList());
  }
  return Uint8List(0);
}
