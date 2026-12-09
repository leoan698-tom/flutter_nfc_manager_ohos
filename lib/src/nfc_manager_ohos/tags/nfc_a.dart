import 'dart:typed_data';
import 'package:nfc_manager/src/nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/src/nfc_manager_ohos/ohos_channel.dart';

/// Provides access to NFC-A (ISO 14443-3A) operations on OpenHarmony.
final class NfcAOhos {
  const NfcAOhos._(
    this._handle, {
    required this.identifier,
    required this.atqa,
    required this.sak,
    required this.maxTransceiveLength,
  });

  final String _handle;
  final Uint8List identifier;
  final Uint8List atqa;
  final int sak;
  final int maxTransceiveLength;

  static NfcAOhos? from(NfcTag tag) {
    final map = extractOhosTagMap(tag);
    final handle = map?['handle'] as String?;
    final tech = map?['nfcA'];
    if (handle == null || tech is! Map) return null;
    final techMap = Map<String, dynamic>.from(tech);
    return NfcAOhos._(
      handle,
      identifier: toUint8List(map?['uid']),
      atqa: toUint8List(techMap['atqa']),
      sak: (techMap['sak'] as num?)?.toInt() ?? 0,
      maxTransceiveLength: (techMap['maxTransceiveLength'] as num?)?.toInt() ?? 0,
    );
  }

  Future<Uint8List> transceive({required Uint8List data, int? timeoutMs}) async {
    final res = await nfcOhosChannel.invokeMethod<dynamic>(
      'nfcATransceive',
      <String, dynamic>{
        'handle': _handle,
        'data': data,
        if (timeoutMs != null) 'timeoutMs': timeoutMs,
      },
    );
    return toUint8List(res);
  }
}
