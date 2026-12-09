import 'dart:typed_data';
import 'package:nfc_manager/src/nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/src/nfc_manager_ohos/ohos_channel.dart';

/// Provides access to MIFARE Ultralight operations on OpenHarmony.
final class MifareUltralightOhos {
  const MifareUltralightOhos._(
    this._handle, {
    required this.identifier,
    required this.type,
    required this.maxTransceiveLength,
  });

  final String _handle;
  final Uint8List identifier;
  final int type;
  final int maxTransceiveLength;

  static MifareUltralightOhos? from(NfcTag tag) {
    final map = extractOhosTagMap(tag);
    final handle = map?['handle'] as String?;
    final tech = map?['mifareUltralight'];
    if (handle == null || tech is! Map) return null;
    final techMap = Map<String, dynamic>.from(tech);
    return MifareUltralightOhos._(
      handle,
      identifier: toUint8List(map?['uid']),
      type: (techMap['type'] as num?)?.toInt() ?? 0,
      maxTransceiveLength: (techMap['maxTransceiveLength'] as num?)?.toInt() ?? 0,
    );
  }

  Future<Uint8List> readPages({required int pageOffset}) async {
    final res = await nfcOhosChannel.invokeMethod<dynamic>(
      'mifareUltralightReadPages',
      <String, dynamic>{'handle': _handle, 'pageOffset': pageOffset},
    );
    return toUint8List(res);
  }

  Future<void> writePage({required int pageOffset, required Uint8List data}) {
    return nfcOhosChannel.invokeMethod<void>(
      'mifareUltralightWritePage',
      <String, dynamic>{
        'handle': _handle,
        'pageOffset': pageOffset,
        'data': data,
      },
    );
  }
}
