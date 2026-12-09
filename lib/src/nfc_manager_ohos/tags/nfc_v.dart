import 'dart:typed_data';
import 'package:nfc_manager/src/nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/src/nfc_manager_ohos/ohos_channel.dart';

/// Provides access to NFC-V (ISO 15693) operations on OpenHarmony.
final class NfcVOhos {
  const NfcVOhos._(
    this._handle, {
    required this.identifier,
    required this.dsfId,
    required this.responseFlags,
    required this.maxTransceiveLength,
  });

  final String _handle;
  final Uint8List identifier;
  final int dsfId;
  final int responseFlags;
  final int maxTransceiveLength;

  static NfcVOhos? from(NfcTag tag) {
    final map = extractOhosTagMap(tag);
    final handle = map?['handle'] as String?;
    final tech = map?['nfcV'];
    if (handle == null || tech is! Map) return null;
    final techMap = Map<String, dynamic>.from(tech);
    return NfcVOhos._(
      handle,
      identifier: toUint8List(map?['uid']),
      dsfId: (techMap['dsfId'] as num?)?.toInt() ?? 0,
      responseFlags: (techMap['responseFlags'] as num?)?.toInt() ?? 0,
      maxTransceiveLength: (techMap['maxTransceiveLength'] as num?)?.toInt() ?? 0,
    );
  }

  Future<Uint8List> transceive({required Uint8List data}) async {
    final res = await nfcOhosChannel.invokeMethod<dynamic>(
      'nfcVTransceive',
      <String, dynamic>{'handle': _handle, 'data': data},
    );
    return toUint8List(res);
  }
}
