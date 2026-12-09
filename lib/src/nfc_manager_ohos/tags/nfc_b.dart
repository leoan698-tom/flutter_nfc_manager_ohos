import 'dart:typed_data';
import 'package:nfc_manager/src/nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/src/nfc_manager_ohos/ohos_channel.dart';

/// Provides access to NFC-B (ISO 14443-3B) operations on OpenHarmony.
final class NfcBOhos {
  const NfcBOhos._(
    this._handle, {
    required this.identifier,
    required this.applicationData,
    required this.protocolInfo,
    required this.maxTransceiveLength,
  });

  final String _handle;
  final Uint8List identifier;
  final Uint8List applicationData;
  final Uint8List protocolInfo;
  final int maxTransceiveLength;

  static NfcBOhos? from(NfcTag tag) {
    final map = extractOhosTagMap(tag);
    final handle = map?['handle'] as String?;
    final tech = map?['nfcB'];
    if (handle == null || tech is! Map) return null;
    final techMap = Map<String, dynamic>.from(tech);
    return NfcBOhos._(
      handle,
      identifier: toUint8List(map?['uid']),
      applicationData: toUint8List(techMap['applicationData']),
      protocolInfo: toUint8List(techMap['protocolInfo']),
      maxTransceiveLength: (techMap['maxTransceiveLength'] as num?)?.toInt() ?? 0,
    );
  }

  Future<Uint8List> transceive({required Uint8List data}) async {
    final res = await nfcOhosChannel.invokeMethod<dynamic>(
      'nfcBTransceive',
      <String, dynamic>{'handle': _handle, 'data': data},
    );
    return toUint8List(res);
  }
}
