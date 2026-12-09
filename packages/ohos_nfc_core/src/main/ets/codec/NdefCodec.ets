export interface NdefRecordPayload {
  typeNameFormat: number;
  type: number[];
  identifier: number[];
  payload: number[];
}

export function encodeUint8ToNumberArray(bytes: Uint8Array): number[] {
  const out: number[] = [];
  for (let i = 0; i < bytes.length; i++) {
    out.push(bytes[i] & 0xff);
  }
  return out;
}

export function decodeNumberArrayToUint8(arr: number[]): Uint8Array {
  const out = new Uint8Array(arr.length);
  for (let i = 0; i < arr.length; i++) {
    out[i] = arr[i] & 0xff;
  }
  return out;
}

export function serializeNdefRecords(records: NdefRecordPayload[]): Uint8Array {
  if (records.length === 0) {
    return new Uint8Array([0xd0, 0x00, 0x00]);
  }
  const chunks: number[] = [];
  for (let i = 0; i < records.length; i++) {
    const rec = records[i];
    const mb = i === 0 ? 0x80 : 0x00;
    const me = i === records.length - 1 ? 0x40 : 0x00;
    const sr = rec.payload.length <= 255 ? 0x10 : 0x00;
    const il = rec.identifier.length > 0 ? 0x08 : 0x00;
    const tnf = rec.typeNameFormat & 0x07;
    const headerByte = mb | me | sr | il | tnf;

    chunks.push(headerByte & 0xff);
    chunks.push(rec.type.length & 0xff);

    if (sr !== 0) {
      chunks.push(rec.payload.length & 0xff);
    } else {
      const len = rec.payload.length >>> 0;
      chunks.push((len >>> 24) & 0xff);
      chunks.push((len >>> 16) & 0xff);
      chunks.push((len >>> 8) & 0xff);
      chunks.push(len & 0xff);
    }

    if (il !== 0) {
      chunks.push(rec.identifier.length & 0xff);
    }

    for (let j = 0; j < rec.type.length; j++) {
      chunks.push(rec.type[j] & 0xff);
    }
    for (let j = 0; j < rec.identifier.length; j++) {
      chunks.push(rec.identifier[j] & 0xff);
    }
    for (let j = 0; j < rec.payload.length; j++) {
      chunks.push(rec.payload[j] & 0xff);
    }
  }
  return decodeNumberArrayToUint8(chunks);
}

export function parseNdefMessageBytes(raw: Uint8Array): NdefRecordPayload[] {
  const records: NdefRecordPayload[] = [];
  let offset = 0;
  let sawEnd = false;

  while (offset < raw.length && !sawEnd) {
    if (offset + 3 > raw.length) {
      throw new Error(`Truncated NDEF record header at offset ${offset}`);
    }
    const header = raw[offset++];
    const me = (header & 0x40) !== 0;
    const cf = (header & 0x20) !== 0;
    const sr = (header & 0x10) !== 0;
    const il = (header & 0x08) !== 0;
    const tnf = header & 0x07;

    if (cf) {
      throw new Error('Chunked NDEF records (CF=1) are not supported');
    }

    const typeLen = raw[offset++];
    let payloadLen = 0;
    if (sr) {
      if (offset >= raw.length) {
        throw new Error('Truncated NDEF short record payload length');
      }
      payloadLen = raw[offset++];
    } else {
      if (offset + 4 > raw.length) {
        throw new Error('Truncated NDEF 32-bit payload length');
      }
      payloadLen =
        ((raw[offset] << 24) >>> 0) |
        (raw[offset + 1] << 16) |
        (raw[offset + 2] << 8) |
        raw[offset + 3];
      offset += 4;
    }

    let idLen = 0;
    if (il) {
      if (offset >= raw.length) {
        throw new Error('Truncated NDEF id length');
      }
      idLen = raw[offset++];
    }

    const needed = typeLen + idLen + payloadLen;
    if (offset + needed > raw.length) {
      throw new Error(
        `NDEF record body exceeds buffer: needed ${needed}, remaining ${raw.length - offset}`
      );
    }

    const typeBytes = encodeUint8ToNumberArray(raw.subarray(offset, offset + typeLen));
    offset += typeLen;

    const idBytes = encodeUint8ToNumberArray(raw.subarray(offset, offset + idLen));
    offset += idLen;

    const payloadBytes = encodeUint8ToNumberArray(raw.subarray(offset, offset + payloadLen));
    offset += payloadLen;

    records.push({
      typeNameFormat: tnf,
      type: typeBytes,
      identifier: idBytes,
      payload: payloadBytes
    });

    if (me) {
      sawEnd = true;
    }
  }

  return records;
}
