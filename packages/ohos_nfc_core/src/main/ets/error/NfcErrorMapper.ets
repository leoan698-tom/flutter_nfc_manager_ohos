export interface NfcNormalizedError {
  code: string;
  nativeCode: number;
  message: string;
}

export interface BusinessErrorInput {
  code?: number | string;
  message?: string;
}

export function mapOhosNfcError(err: BusinessErrorInput | Error | string | null | undefined): NfcNormalizedError {
  let nativeCode = -1;
  let rawMessage = '';

  if (typeof err === 'string') {
    rawMessage = err;
  } else if (err instanceof Error) {
    rawMessage = err.message;
  } else if (err !== null && err !== undefined) {
    const rawCode = err.code;
    if (typeof rawCode === 'number' && Number.isFinite(rawCode)) {
      nativeCode = rawCode;
    } else if (typeof rawCode === 'string' && rawCode.trim().length > 0) {
      const parsed = Number(rawCode);
      if (Number.isFinite(parsed)) {
        nativeCode = parsed;
      }
    }
    rawMessage = typeof err.message === 'string' && err.message.length > 0
      ? err.message
      : String(err);
  }

  switch (nativeCode) {
    case 201:
      return {
        code: 'PERMISSION_DENIED',
        nativeCode,
        message: 'Missing ohos.permission.NFC_TAG in module.json5 or user denied NFC permission.'
      };
    case 401:
      return {
        code: 'INVALID_ARGUMENT',
        nativeCode,
        message: `Invalid NFC argument: ${rawMessage}`
      };
    case 801:
      return {
        code: 'CAPABILITY_NOT_SUPPORTED',
        nativeCode,
        message: 'Device lacks SystemCapability.Communication.NFC.Tag.'
      };
    case 3100101:
      return {
        code: 'NFC_STATE_ABNORMAL',
        nativeCode,
        message: 'NFC controller is disabled or in an abnormal state.'
      };
    case 3100201:
      return {
        code: 'TAG_STATE_ABNORMAL',
        nativeCode,
        message: 'NFC tag moved out of RF field or session expired (3100201).'
      };
    case 3100202:
      return {
        code: 'NOT_FOREGROUND_ABILITY',
        nativeCode,
        message: 'tag.on(readerMode) requires the UIAbility to be in the foreground (3100202).'
      };
    case 3100203:
    case 3100204:
      return {
        code: 'TAG_IO_ERROR',
        nativeCode,
        message: `NFC tag I/O or APDU transceive failure (${nativeCode}): ${rawMessage}`
      };
    default:
      return {
        code: 'NFC_ERROR',
        nativeCode,
        message: rawMessage
      };
  }
}
