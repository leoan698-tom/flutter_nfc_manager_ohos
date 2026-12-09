import 'dart:typed_data';
import 'package:nfc_manager/src/nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/src/nfc_manager_ohos/ohos_channel.dart';

/// Provides access to ISO-DEP (ISO 14443-4 / APDU) operations on OpenHarmony.
final class IsoDepOhos {
  const IsoDepOhos._(
    this._handle, {
    required this.identifier,
    required this.historicalBytes,
    required this.hiLayerResponse,
    required this.maxTransceiveLength,
    required this.extendedLengthApduSupported,
  });

  final String _handle;
  final Uint8List identifier;
  final Uint8List historicalBytes;
  final Uint8List hiLayerResponse;
  final int maxTransceiveLength;
  final bool extendedLengthApduSupported;

  static IsoDepOhos? from(NfcTag tag) {
    final map = extractOhosTagMap(tag);
    final handle = map?['handle'] as String?;
    final tech = map?['isoDep'];
    if (handle == null || tech is! Map) return null;
    final techMap = Map<String, dynamic>.from(tech);
    return IsoDepOhos._(
      handle,
      identifier: toUint8List(map?['uid']),
      historicalBytes: toUint8List(techMap['historicalBytes']),
      hiLayerResponse: toUint8List(techMap['hiLayerResponse']),
      maxTransceiveLength: (techMap['maxTransceiveLength'] as num?)?.toInt() ?? 0,
      extendedLengthApduSupported:
          techMap['extendedLengthApduSupported'] as bool? ?? false,
    );
  }

  Future<Uint8List> transceive({
    required Uint8List data,
    int? timeoutMs,
  }) async {
    final res = await nfcOhosChannel.invokeMethod<dynamic>(
      'isoDepTransceive',
      <String, dynamic>{
        'handle': _handle,
        'data': data,
        if (timeoutMs != null) 'timeoutMs': timeoutMs,
      },
    );
    return toUint8List(res);
  }
}
