import 'dart:typed_data';
import 'package:ndef_record/ndef_record.dart';
import 'package:nfc_manager/src/nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/src/nfc_manager_ohos/ohos_channel.dart';

/// Provides access to NDEF operations on OpenHarmony (HarmonyOS NEXT).
final class NdefOhos {
  const NdefOhos._(
    this._handle, {
    required this.type,
    required this.maxSize,
    required this.isWritable,
    required this.canMakeReadOnly,
    required this.cachedNdefMessage,
  });

  final String _handle;
  final String type;
  final int maxSize;
  final bool isWritable;
  final bool canMakeReadOnly;
  final NdefMessage? cachedNdefMessage;

  static NdefOhos? from(NfcTag tag) {
    final map = extractOhosTagMap(tag);
    final handle = map?['handle'] as String?;
    final tech = map?['ndef'];
    if (handle == null || tech is! Map) return null;
    final techMap = Map<String, dynamic>.from(tech);
    return NdefOhos._(
      handle,
      type: (techMap['type'] ?? '').toString(),
      maxSize: (techMap['maxSize'] as num?)?.toInt() ?? 0,
      isWritable: techMap['isWritable'] as bool? ?? false,
      canMakeReadOnly: techMap['canMakeReadOnly'] as bool? ?? false,
      cachedNdefMessage: _decodeMessage(techMap['cachedMessage']),
    );
  }

  Future<NdefMessage?> read() async {
    final res = await nfcOhosChannel.invokeMethod<List<dynamic>>(
      'ndefRead',
      <String, dynamic>{'handle': _handle},
    );
    return _decodeMessage(res);
  }

  Future<void> write(NdefMessage message) {
    return nfcOhosChannel.invokeMethod<void>('ndefWrite', <String, dynamic>{
      'handle': _handle,
      'records': message.records.map(_encodeRecord).toList(),
    });
  }

  Future<void> writeLock() {
    return nfcOhosChannel.invokeMethod<void>('ndefWriteLock', <String, dynamic>{
      'handle': _handle,
    });
  }

  static NdefMessage? _decodeMessage(Object? raw) {
    if (raw is! List) return null;
    final records = <NdefRecord>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final r = Map<String, dynamic>.from(item);
      final tnfIndex = (r['typeNameFormat'] as num?)?.toInt() ?? 0;
      final tnf = tnfIndex >= 0 && tnfIndex < TypeNameFormat.values.length
          ? TypeNameFormat.values[tnfIndex]
          : TypeNameFormat.unknown;
      records.add(
        NdefRecord(
          typeNameFormat: tnf,
          type: toUint8List(r['type']),
          identifier: toUint8List(r['identifier']),
          payload: toUint8List(r['payload']),
        ),
      );
    }
    return NdefMessage(records: records);
  }

  static Map<String, dynamic> _encodeRecord(NdefRecord record) {
    return <String, dynamic>{
      'typeNameFormat': record.typeNameFormat.index,
      'type': Uint8List.fromList(record.type).toList(),
      'identifier': Uint8List.fromList(record.identifier).toList(),
      'payload': Uint8List.fromList(record.payload).toList(),
    };
  }
}

/// Cross-platform convenience wrapper preserving `Ndef.from(tag)` ergonomics.
final class Ndef {
  const Ndef._(this._ohos);

  final NdefOhos _ohos;

  bool get isWritable => _ohos.isWritable;
  int get maxSize => _ohos.maxSize;
  NdefMessage? get cachedMessage => _ohos.cachedNdefMessage;

  static Ndef? from(NfcTag tag) {
    final ohos = NdefOhos.from(tag);
    return ohos == null ? null : Ndef._(ohos);
  }

  Future<NdefMessage?> read() => _ohos.read();
  Future<void> write(NdefMessage message) => _ohos.write(message);
  Future<void> writeLock() => _ohos.writeLock();
}
