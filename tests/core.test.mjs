import test from 'node:test';
import assert from 'node:assert/strict';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { auditOhpmHarPackage, loadPureEtsModule } from '../../scripts/verify_all.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..');

test('OHPM HAR audit gate passes with zero @ohos/flutter_ohos dependency', () => {
  const pkg = auditOhpmHarPackage(repoRoot, 'ohos_nfc_core', 'NfcManagerOhosPlugin');
  assert.equal(pkg.name, '@leoan/ohos-nfc-core');
});

test('NdefCodec encodes unsigned APDU bytes without signed overflow', () => {
  const codec = loadPureEtsModule(
    path.join(repoRoot, 'packages/ohos_nfc_core/src/main/ets/codec/NdefCodec.ets')
  );
  const apdu = new Uint8Array([0x00, 0xa4, 0x04, 0x00, 0xff, 0x80]);
  const arr = codec.encodeUint8ToNumberArray(apdu);
  assert.deepEqual(arr, [0, 164, 4, 0, 255, 128]);
  const roundTrip = codec.decodeNumberArrayToUint8(arr);
  assert.deepEqual(Array.from(roundTrip), Array.from(apdu));
});

test('NdefCodec round-trips short, multi-record, and >255-byte NDEF payloads', () => {
  const codec = loadPureEtsModule(
    path.join(repoRoot, 'packages/ohos_nfc_core/src/main/ets/codec/NdefCodec.ets')
  );
  const longPayload = Array.from({ length: 300 }, (_, i) => i & 0xff);
  const records = [
    {
      typeNameFormat: 0x01, // Well-known URI
      type: [0x55], // 'U'
      identifier: [0x31],
      payload: [0x04, ...Array.from(Buffer.from('harmonyos.com'))]
    },
    {
      typeNameFormat: 0x02, // MIME media
      type: Array.from(Buffer.from('application/octet-stream')),
      identifier: [],
      payload: longPayload
    }
  ];

  const encoded = codec.serializeNdefRecords(records);
  const decoded = codec.parseNdefMessageBytes(encoded);
  assert.equal(decoded.length, 2);
  assert.equal(decoded[0].typeNameFormat, 0x01);
  assert.deepEqual(decoded[0].identifier, [0x31]);
  assert.deepEqual(decoded[0].payload, records[0].payload);
  assert.equal(decoded[1].typeNameFormat, 0x02);
  assert.equal(decoded[1].payload.length, 300);
  assert.deepEqual(decoded[1].payload, longPayload);
});

test('NfcErrorMapper normalizes all OpenHarmony NFC BusinessError codes', () => {
  const mapper = loadPureEtsModule(
    path.join(repoRoot, 'packages/ohos_nfc_core/src/main/ets/error/NfcErrorMapper.ets')
  );
  const expected = new Map([
    [201, 'PERMISSION_DENIED'],
    [401, 'INVALID_ARGUMENT'],
    [801, 'CAPABILITY_NOT_SUPPORTED'],
    [3100101, 'NFC_STATE_ABNORMAL'],
    [3100201, 'TAG_STATE_ABNORMAL'],
    [3100202, 'NOT_FOREGROUND_ABILITY'],
    [3100204, 'TAG_IO_ERROR']
  ]);

  for (const [nativeCode, normalizedCode] of expected.entries()) {
    const res = mapper.mapOhosNfcError({ code: nativeCode, message: 'err' });
    assert.equal(res.code, normalizedCode);
    assert.equal(res.nativeCode, nativeCode);
  }
});
