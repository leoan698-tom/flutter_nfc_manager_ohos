import 'dart:typed_data';
import 'package:nfc_manager/src/nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/src/nfc_manager_ohos/ohos_channel.dart';

/// Provides access to NFC-F (FeliCa / JIS X 6319-4) operations on OpenHarmony.
final class NfcFOhos {
  const NfcFOhos._(
    this._handle, {
    required this.identifier,
    required this.systemCode,
    required this.manufacturer,
    required this.maxTransceiveLength,
  });

  final String _handle;
  final Uint8List identifier;
  final Uint8List systemCode;
  final Uint8List manufacturer;
  final int maxTransceiveLength;

  static NfcFOhos? from(NfcTag tag) {
    final map = extractOhosTagMap(tag);
    final handle = map?['handle'] as String?;
    final tech = map?['nfcF'];
    if (handle == null || tech is! Map) return null;
    final techMap = Map<String, dynamic>.from(tech);
    return NfcFOhos._(
      handle,
      identifier: toUint8List(map?['uid']),
      systemCode: toUint8List(techMap['systemCode']),
      manufacturer: toUint8List(techMap['manufacturer']),
      maxTransceiveLength: (techMap['maxTransceiveLength'] as num?)?.toInt() ?? 0,
    );
  }

  Future<Uint8List> transceive({required Uint8List data}) async {
    final res = await nfcOhosChannel.invokeMethod<dynamic>(
      'nfcFTransceive',
      <String, dynamic>{'handle': _handle, 'data': data},
    );
    return toUint8List(res);
  }
}
