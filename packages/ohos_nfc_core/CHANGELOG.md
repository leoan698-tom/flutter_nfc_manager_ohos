# Changelog

## 1.0.0

- Initial release of `@leoan/ohos-nfc-core` for HarmonyOS NEXT (API 12+).
- Added `NfcCoreSession` with foreground `readerMode`, automatic background suspend/resume lifecycle hooks, and LRU tag handle registry.
- Added full NDEF binary codec (`serializeNdefRecords`, `parseNdefMessageBytes`), unsigned APDU transceive (`IsoDep`, `NfcA`, `NfcB`, `NfcF`, `NfcV`), Mifare Classic/Ultralight, and `BusinessError` normalization (`201`, `401`, `801`, `3100101`, `3100201`, `3100202`, `3100203`, `3100204`).
