import 'package:flutter/services.dart';
import 'package:nfc_manager/src/nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/src/nfc_manager_ohos/ohos_channel.dart';

final class NfcManagerOhosPlatform implements NfcManager {
  void Function(NfcTag tag)? _onDiscovered;
  bool _handlerRegistered = false;

  void _ensureHandler() {
    if (_handlerRegistered) return;
    _handlerRegistered = true;
    nfcOhosChannel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'onTagDiscovered' && call.arguments is Map) {
        final snapshot = Map<String, dynamic>.from(call.arguments as Map);
        _onDiscovered?.call(NfcTag(data: snapshot));
      }
    });
  }

  @override
  Future<bool> isAvailable() async {
    final availability = await checkAvailability();
    return availability == NfcAvailability.enabled;
  }

  @override
  Future<NfcAvailability> checkAvailability() async {
    try {
      final result = await nfcOhosChannel.invokeMethod<String>('checkAvailability');
      return switch (result) {
        'enabled' => NfcAvailability.enabled,
        'disabled' => NfcAvailability.disabled,
        _ => NfcAvailability.unsupported,
      };
    } on PlatformException {
      return NfcAvailability.unsupported;
    }
  }

  @override
  Future<void> startSession({
    required Set<NfcPollingOption> pollingOptions,
    required void Function(NfcTag tag) onDiscovered,
    String? alertMessageIos,
    bool invalidateAfterFirstReadIos = true,
    void Function(Object error)? onSessionErrorIos,
    bool noPlatformSoundsAndroid = false,
  }) async {
    _ensureHandler();
    _onDiscovered = onDiscovered;
    await nfcOhosChannel.invokeMethod<void>('startSession', <String, dynamic>{
      'pollingOptions': pollingOptions.map((e) => e.name).toList(),
    });
  }

  @override
  Future<void> stopSession({
    String? alertMessageIos,
    String? errorMessageIos,
  }) async {
    _onDiscovered = null;
    await nfcOhosChannel.invokeMethod<void>('stopSession');
  }
}
