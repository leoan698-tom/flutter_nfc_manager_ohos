import 'package:flutter/foundation.dart';
import 'package:nfc_manager/src/nfc_manager/platform_check_stub.dart'
    if (dart.library.io) 'package:nfc_manager/src/nfc_manager/platform_check_io.dart';
import 'package:nfc_manager/src/nfc_manager_ohos/nfc_manager_ohos_platform.dart';

/// Provides access to the NFC session.
abstract class NfcManager {
  static NfcManager? _instance;

  /// The default instance of [NfcManager] to use.
  static NfcManager get instance {
    if (!kIsWeb && isOhosPlatform) {
      return _instance ??= NfcManagerOhosPlatform();
    }
    throw UnsupportedError(
      '${defaultTargetPlatform.name} is not supported by this OHOS-focused drop-in build. Use upstream nfc_manager or merge platform implementations.',
    );
  }

  /// Whether the NFC session is available.
  @Deprecated('Use `checkAvailability` instead')
  Future<bool> isAvailable();

  /// Checks the availability of NFC on the current device.
  Future<NfcAvailability> checkAvailability();

  /// Starts the NFC session and registers tag discovery callbacks.
  Future<void> startSession({
    required Set<NfcPollingOption> pollingOptions,
    required void Function(NfcTag tag) onDiscovered,
    String? alertMessageIos,
    bool invalidateAfterFirstReadIos = true,
    void Function(Object error)? onSessionErrorIos,
    bool noPlatformSoundsAndroid = false,
  });

  /// Stops the NFC session and unregisters callbacks.
  Future<void> stopSession({String? alertMessageIos, String? errorMessageIos});
}

/// Represents the tag discovered by the NFC session.
final class NfcTag {
  const NfcTag({required this.data});

  /// Raw tag payload returned from the native platform.
  @protected
  final Object data;
}

/// Represents the availability of NFC on the current device.
enum NfcAvailability {
  enabled,
  disabled,
  unsupported,
}

/// Represents the tag types which the NFC session will discover.
enum NfcPollingOption {
  iso14443,
  iso15693,
  iso18092,
}
