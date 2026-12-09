# Changelog

## 4.4.0+ohos.1

- Added full OpenHarmony (`ohos`) implementation for `nfc_manager` `4.4.0` via dual-layer architecture (`@leoan/ohos-nfc-core` + `NfcManagerOhosPlugin`).
- Implemented `NdefOhos`, `IsoDepOhos`, `NfcAOhos`, `NfcBOhos`, `NfcFOhos`, `NfcVOhos`, `MifareUltralightOhos`, and `MifareClassicOhos`.
- Added automatic `AbilityLifecycleCallback` foreground/background `readerMode` guard.
