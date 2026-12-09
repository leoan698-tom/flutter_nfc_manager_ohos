import 'dart:typed_data';
import 'package:nfc_manager/src/nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/src/nfc_manager_ohos/ohos_channel.dart';

/// Provides access to MIFARE Classic operations on OpenHarmony.
final class MifareClassicOhos {
  const MifareClassicOhos._(
    this._handle, {
    required this.identifier,
    required this.type,
    required this.blockCount,
    required this.sectorCount,
    required this.size,
    required this.maxTransceiveLength,
  });

  final String _handle;
  final Uint8List identifier;
  final int type;
  final int blockCount;
  final int sectorCount;
  final int size;
  final int maxTransceiveLength;

  static MifareClassicOhos? from(NfcTag tag) {
    final map = extractOhosTagMap(tag);
    final handle = map?['handle'] as String?;
    final tech = map?['mifareClassic'];
    if (handle == null || tech is! Map) return null;
    final techMap = Map<String, dynamic>.from(tech);
    return MifareClassicOhos._(
      handle,
      identifier: toUint8List(map?['uid']),
      type: (techMap['type'] as num?)?.toInt() ?? 0,
      blockCount: (techMap['blockCount'] as num?)?.toInt() ?? 0,
      sectorCount: (techMap['sectorCount'] as num?)?.toInt() ?? 0,
      size: (techMap['size'] as num?)?.toInt() ?? 0,
      maxTransceiveLength: (techMap['maxTransceiveLength'] as num?)?.toInt() ?? 0,
    );
  }

  Future<bool> authenticateSectorWithKeyA({
    required int sectorIndex,
    required Uint8List key,
  }) async {
    final ok = await nfcOhosChannel.invokeMethod<bool>(
      'mifareClassicAuthenticateSector',
      <String, dynamic>{
        'handle': _handle,
        'sectorIndex': sectorIndex,
        'key': key,
        'isKeyA': true,
      },
    );
    return ok ?? false;
  }

  Future<bool> authenticateSectorWithKeyB({
    required int sectorIndex,
    required Uint8List key,
  }) async {
    final ok = await nfcOhosChannel.invokeMethod<bool>(
      'mifareClassicAuthenticateSector',
      <String, dynamic>{
        'handle': _handle,
        'sectorIndex': sectorIndex,
        'key': key,
        'isKeyA': false,
      },
    );
    return ok ?? false;
  }

  Future<Uint8List> readBlock({required int blockIndex}) async {
    final res = await nfcOhosChannel.invokeMethod<dynamic>(
      'mifareClassicReadBlock',
      <String, dynamic>{'handle': _handle, 'blockIndex': blockIndex},
    );
    return toUint8List(res);
  }

  Future<void> writeBlock({
    required int blockIndex,
    required Uint8List data,
  }) {
    return nfcOhosChannel.invokeMethod<void>(
      'mifareClassicWriteBlock',
      <String, dynamic>{
        'handle': _handle,
        'blockIndex': blockIndex,
        'data': data,
      },
    );
  }
}
