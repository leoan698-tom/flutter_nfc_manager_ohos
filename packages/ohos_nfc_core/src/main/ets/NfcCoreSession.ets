import { nfcController, tag } from '@kit.ConnectivityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { bundleManager, common } from '@kit.AbilityKit';
import {
  NdefRecordPayload,
  decodeNumberArrayToUint8,
  encodeUint8ToNumberArray,
  parseNdefMessageBytes,
  serializeNdefRecords
} from './codec/NdefCodec';
import { NfcNormalizedError, mapOhosNfcError } from './error/NfcErrorMapper';

export type NfcAvailabilityState = 'enabled' | 'disabled' | 'unsupported';

export interface NdefSnapshot {
  type: string;
  maxSize: number;
  isWritable: boolean;
  canMakeReadOnly: boolean;
  cachedMessage: NdefRecordPayload[] | null;
}

export interface IsoDepSnapshot {
  historicalBytes: number[];
  hiLayerResponse: number[];
  maxTransceiveLength: number;
  extendedLengthApduSupported: boolean;
}

export interface NfcASnapshot {
  atqa: number[];
  sak: number;
  maxTransceiveLength: number;
}

export interface NfcBSnapshot {
  applicationData: number[];
  protocolInfo: number[];
  maxTransceiveLength: number;
}

export interface NfcFSnapshot {
  systemCode: number[];
  manufacturer: number[];
  maxTransceiveLength: number;
}

export interface NfcVSnapshot {
  dsfId: number;
  responseFlags: number;
  maxTransceiveLength: number;
}

export interface MifareUltralightSnapshot {
  type: number;
  maxTransceiveLength: number;
}

export interface MifareClassicSnapshot {
  type: number;
  blockCount: number;
  sectorCount: number;
  size: number;
  maxTransceiveLength: number;
}

export interface TagSnapshot {
  handle: string;
  uid: number[];
  technologies: number[];
  ndef?: NdefSnapshot;
  isoDep?: IsoDepSnapshot;
  nfcA?: NfcASnapshot;
  nfcB?: NfcBSnapshot;
  nfcF?: NfcFSnapshot;
  nfcV?: NfcVSnapshot;
  mifareUltralight?: MifareUltralightSnapshot;
  mifareClassic?: MifareClassicSnapshot;
}

const MAX_ACTIVE_HANDLES = 16;

export class NfcCoreSession {
  private tagHandles: Map<string, tag.TagInfo> = new Map();
  private handleOrder: string[] = [];
  private handleSeq: number = 0;
  private isSessionActive: boolean = false;
  private isReaderArmed: boolean = false;
  private activePollingOptions: string[] = ['iso14443'];
  private activeCallback: ((snapshot: TagSnapshot) => void) | null = null;
  private currentContext: common.UIAbilityContext | null = null;

  public checkAvailability(): NfcAvailabilityState {
    try {
      if (!canIUse('SystemCapability.Communication.NFC.Tag')) {
        return 'unsupported';
      }
      return nfcController.isNfcOpen() ? 'enabled' : 'disabled';
    } catch (_err) {
      return 'unsupported';
    }
  }

  public startReaderMode(
    context: common.UIAbilityContext,
    pollingOptions: string[],
    onDiscovered: (snapshot: TagSnapshot) => void
  ): void {
    this.currentContext = context;
    this.activePollingOptions = pollingOptions.length > 0 ? [...pollingOptions] : ['iso14443'];
    this.activeCallback = onDiscovered;
    this.isSessionActive = true;
    this.armReaderMode(context);
  }

  public stopReaderMode(context?: common.UIAbilityContext): void {
    const targetCtx = context ?? this.currentContext;
    this.isSessionActive = false;
    this.activeCallback = null;
    if (targetCtx !== null) {
      this.disarmReaderMode(targetCtx);
    }
    this.clearHandles();
  }

  public handleForeground(context: common.UIAbilityContext): void {
    this.currentContext = context;
    if (this.isSessionActive && !this.isReaderArmed) {
      try {
        this.armReaderMode(context);
      } catch (_err) {
        // Re-arm best-effort on resume; caller receives explicit errors on startReaderMode
      }
    }
  }

  public handleBackground(context: common.UIAbilityContext): void {
    if (this.isReaderArmed) {
      this.disarmReaderMode(context);
    }
  }

  private armReaderMode(context: common.UIAbilityContext): void {
    if (this.isReaderArmed) {
      this.disarmReaderMode(context);
    }
    const elementName = this.buildElementName(context);
    const techList = this.buildTechList(this.activePollingOptions);
    try {
      tag.on('readerMode', elementName, techList, (err, tagInfo) => {
        if (err) {
          return;
        }
        if (tagInfo) {
          const snapshot = this.registerTagInfo(tagInfo);
          if (this.activeCallback !== null) {
            this.activeCallback(snapshot);
          }
        }
      });
      this.isReaderArmed = true;
    } catch (err) {
      const normalized = this.normalizeCaughtError(err);
      throw new Error(`[${normalized.code}] ${normalized.message}`);
    }
  }

  private normalizeCaughtError(err: Object): NfcNormalizedError {
    const be = err as BusinessError;
    return mapOhosNfcError({ code: be.code, message: be.message });
  }

  private disarmReaderMode(context: common.UIAbilityContext): void {
    if (!this.isReaderArmed) {
      return;
    }
    try {
      const elementName = this.buildElementName(context);
      tag.off('readerMode', elementName);
    } catch (_err) {
      // Ignore cleanup errors during background or ability teardown
    } finally {
      this.isReaderArmed = false;
    }
  }

  private buildElementName(context: common.UIAbilityContext): bundleManager.ElementName {
    return {
      bundleName: context.abilityInfo.bundleName,
      abilityName: context.abilityInfo.name,
      moduleName: context.abilityInfo.moduleName
    };
  }

  private buildTechList(pollingOptions: string[]): number[] {
    const techs = new Set<number>();
    for (let i = 0; i < pollingOptions.length; i++) {
      const opt = pollingOptions[i];
      if (opt === 'iso14443') {
        techs.add(tag.NFC_A);
        techs.add(tag.NFC_B);
        techs.add(tag.ISO_DEP);
        techs.add(tag.NDEF);
        techs.add(tag.NDEF_FORMATABLE);
        techs.add(tag.MIFARE_CLASSIC);
        techs.add(tag.MIFARE_ULTRALIGHT);
      } else if (opt === 'iso15693') {
        techs.add(tag.NFC_V);
        techs.add(tag.NDEF);
      } else if (opt === 'iso18092') {
        techs.add(tag.NFC_F);
        techs.add(tag.NDEF);
      }
    }
    if (techs.size === 0) {
      techs.add(tag.NFC_A);
      techs.add(tag.ISO_DEP);
      techs.add(tag.NDEF);
    }
    return Array.from(techs);
  }

  private registerTagInfo(tagInfo: tag.TagInfo): TagSnapshot {
    this.handleSeq += 1;
    const handle = `ohos_tag_${this.handleSeq}`;
    this.tagHandles.set(handle, tagInfo);
    this.handleOrder.push(handle);

    while (this.handleOrder.length > MAX_ACTIVE_HANDLES) {
      const oldest = this.handleOrder.shift();
      if (oldest !== undefined) {
        this.tagHandles.delete(oldest);
      }
    }

    const technologies: number[] = tagInfo.technology ? [...tagInfo.technology] : [];
    const uid: number[] = tagInfo.uid ? tagInfo.uid.map((b) => b & 0xff) : [];
    const snapshot: TagSnapshot = {
      handle,
      uid,
      technologies
    };

    if (technologies.includes(tag.NDEF)) {
      snapshot.ndef = this.inspectNdef(tagInfo);
    }
    if (technologies.includes(tag.ISO_DEP)) {
      snapshot.isoDep = this.inspectIsoDep(tagInfo);
    }
    if (technologies.includes(tag.NFC_A)) {
      snapshot.nfcA = this.inspectNfcA(tagInfo);
    }
    if (technologies.includes(tag.NFC_B)) {
      snapshot.nfcB = this.inspectNfcB(tagInfo);
    }
    if (technologies.includes(tag.NFC_F)) {
      snapshot.nfcF = this.inspectNfcF(tagInfo);
    }
    if (technologies.includes(tag.NFC_V)) {
      snapshot.nfcV = this.inspectNfcV(tagInfo);
    }
    if (technologies.includes(tag.MIFARE_ULTRALIGHT)) {
      snapshot.mifareUltralight = this.inspectMifareUltralight(tagInfo);
    }
    if (technologies.includes(tag.MIFARE_CLASSIC)) {
      snapshot.mifareClassic = this.inspectMifareClassic(tagInfo);
    }

    return snapshot;
  }

  private clearHandles(): void {
    this.tagHandles.clear();
    this.handleOrder = [];
  }

  private requireTagInfo(handle: string): tag.TagInfo {
    const info = this.tagHandles.get(handle);
    if (!info) {
      throw new Error('[TAG_STATE_ABNORMAL] Tag handle expired or not found');
    }
    return info;
  }

  private inspectNdef(tagInfo: tag.TagInfo): NdefSnapshot | undefined {
    try {
      const ndefTag = tag.getNdef(tagInfo);
      const ndefType = ndefTag.getNdefTagType();
      const maxSize = ndefTag.getMaxTransmitSize();
      const isWritable = ndefTag.isNdefWritable();
      const canMakeReadOnly = ndefTag.canSetReadOnly();
      let cachedMessage: NdefRecordPayload[] | null = null;
      try {
        ndefTag.connect();
        const msg = ndefTag.getNdefMessage();
        const rawBytes = tag.ndef.messageToBytes(msg);
        if (rawBytes && rawBytes.length > 0) {
          cachedMessage = parseNdefMessageBytes(decodeNumberArrayToUint8(rawBytes));
        }
      } catch (_readErr) {
        cachedMessage = null;
      } finally {
        try {
          ndefTag.resetConnection();
        } catch (_closeErr) {
          // ignore
        }
      }
      return {
        type: String(ndefType),
        maxSize,
        isWritable,
        canMakeReadOnly,
        cachedMessage
      };
    } catch (_err) {
      return undefined;
    }
  }

  private inspectIsoDep(tagInfo: tag.TagInfo): IsoDepSnapshot | undefined {
    try {
      const isoDep = tag.getIsoDep(tagInfo);
      return {
        historicalBytes: (isoDep.getHistoricalBytes() ?? []).map((b) => b & 0xff),
        hiLayerResponse: (isoDep.getHiLayerResponse() ?? []).map((b) => b & 0xff),
        maxTransceiveLength: isoDep.getMaxTransmitSize(),
        extendedLengthApduSupported: false
      };
    } catch (_err) {
      return undefined;
    }
  }

  public async isIsoDepExtendedApduSupported(handle: string): Promise<boolean> {
    const isoDep = tag.getIsoDep(this.requireTagInfo(handle));
    try {
      isoDep.connect();
      return await isoDep.isExtendedApduSupported();
    } catch (err) {
      const mapped = this.normalizeCaughtError(err);
      throw new Error(`[${mapped.code}] ${mapped.message}`);
    } finally {
      try {
        isoDep.resetConnection();
      } catch (_e) {
        // ignore
      }
    }
  }

  private inspectNfcA(tagInfo: tag.TagInfo): NfcASnapshot | undefined {
    try {
      const nfcA = tag.getNfcA(tagInfo);
      return {
        atqa: (nfcA.getAtqa() ?? []).map((b) => b & 0xff),
        sak: nfcA.getSak(),
        maxTransceiveLength: nfcA.getMaxTransmitSize()
      };
    } catch (_err) {
      return undefined;
    }
  }

  private inspectNfcB(tagInfo: tag.TagInfo): NfcBSnapshot | undefined {
    try {
      const nfcB = tag.getNfcB(tagInfo);
      return {
        applicationData: (nfcB.getRespAppData() ?? []).map((b) => b & 0xff),
        protocolInfo: (nfcB.getRespProtocol() ?? []).map((b) => b & 0xff),
        maxTransceiveLength: nfcB.getMaxTransmitSize()
      };
    } catch (_err) {
      return undefined;
    }
  }

  private inspectNfcF(tagInfo: tag.TagInfo): NfcFSnapshot | undefined {
    try {
      const nfcF = tag.getNfcF(tagInfo);
      return {
        systemCode: (nfcF.getSystemCode() ?? []).map((b) => b & 0xff),
        manufacturer: (nfcF.getPmm() ?? []).map((b) => b & 0xff),
        maxTransceiveLength: nfcF.getMaxTransmitSize()
      };
    } catch (_err) {
      return undefined;
    }
  }

  private inspectNfcV(tagInfo: tag.TagInfo): NfcVSnapshot | undefined {
    try {
      const nfcV = tag.getNfcV(tagInfo);
      return {
        dsfId: nfcV.getDsfId(),
        responseFlags: nfcV.getResponseFlags(),
        maxTransceiveLength: nfcV.getMaxTransmitSize()
      };
    } catch (_err) {
      return undefined;
    }
  }

  private inspectMifareUltralight(tagInfo: tag.TagInfo): MifareUltralightSnapshot | undefined {
    try {
      const ul = tag.getMifareUltralight(tagInfo);
      return {
        type: ul.getType(),
        maxTransceiveLength: ul.getMaxTransmitSize()
      };
    } catch (_err) {
      return undefined;
    }
  }

  private inspectMifareClassic(tagInfo: tag.TagInfo): MifareClassicSnapshot | undefined {
    try {
      const mc = tag.getMifareClassic(tagInfo);
      return {
        type: mc.getType(),
        blockCount: mc.getBlockCountInSector(0) * mc.getSectorCount(),
        sectorCount: mc.getSectorCount(),
        size: mc.getTagSize(),
        maxTransceiveLength: mc.getMaxTransmitSize()
      };
    } catch (_err) {
      return undefined;
    }
  }

  public async ndefRead(handle: string): Promise<NdefRecordPayload[] | null> {
    const ndefTag = tag.getNdef(this.requireTagInfo(handle));
    try {
      ndefTag.connect();
      const msg = await ndefTag.readNdef();
      const rawBytes = tag.ndef.messageToBytes(msg);
      if (!rawBytes || rawBytes.length === 0) {
        return null;
      }
      return parseNdefMessageBytes(decodeNumberArrayToUint8(rawBytes));
    } catch (err) {
      const mapped = this.normalizeCaughtError(err);
      throw new Error(`[${mapped.code}] ${mapped.message}`);
    } finally {
      try {
        ndefTag.resetConnection();
      } catch (_e) {
        // ignore
      }
    }
  }

  public async ndefWrite(handle: string, records: NdefRecordPayload[]): Promise<void> {
    const ndefTag = tag.getNdef(this.requireTagInfo(handle));
    const encoded = serializeNdefRecords(records);
    const numArr = encodeUint8ToNumberArray(encoded);
    try {
      ndefTag.connect();
      const ndefMsg = tag.ndef.createNdefMessage(numArr);
      await ndefTag.writeNdef(ndefMsg);
    } catch (err) {
      const mapped = this.normalizeCaughtError(err);
      throw new Error(`[${mapped.code}] ${mapped.message}`);
    } finally {
      try {
        ndefTag.resetConnection();
      } catch (_e) {
        // ignore
      }
    }
  }

  public async ndefWriteLock(handle: string): Promise<void> {
    const ndefTag = tag.getNdef(this.requireTagInfo(handle));
    try {
      ndefTag.connect();
      await ndefTag.setReadOnly();
    } catch (err) {
      const mapped = this.normalizeCaughtError(err);
      throw new Error(`[${mapped.code}] ${mapped.message}`);
    } finally {
      try {
        ndefTag.resetConnection();
      } catch (_e) {
        // ignore
      }
    }
  }

  public async isoDepTransceive(handle: string, data: Uint8Array, timeoutMs?: number): Promise<Uint8Array> {
    const isoDep = tag.getIsoDep(this.requireTagInfo(handle));
    return this.runTransceive(isoDep, data, timeoutMs);
  }

  public async nfcATransceive(handle: string, data: Uint8Array, timeoutMs?: number): Promise<Uint8Array> {
    const nfcA = tag.getNfcA(this.requireTagInfo(handle));
    return this.runTransceive(nfcA, data, timeoutMs);
  }

  public async nfcBTransceive(handle: string, data: Uint8Array, timeoutMs?: number): Promise<Uint8Array> {
    const nfcB = tag.getNfcB(this.requireTagInfo(handle));
    return this.runTransceive(nfcB, data, timeoutMs);
  }

  public async nfcFTransceive(handle: string, data: Uint8Array, timeoutMs?: number): Promise<Uint8Array> {
    const nfcF = tag.getNfcF(this.requireTagInfo(handle));
    return this.runTransceive(nfcF, data, timeoutMs);
  }

  public async nfcVTransceive(handle: string, data: Uint8Array, timeoutMs?: number): Promise<Uint8Array> {
    const nfcV = tag.getNfcV(this.requireTagInfo(handle));
    return this.runTransceive(nfcV, data, timeoutMs);
  }

  public async mifareUltralightReadPages(handle: string, pageOffset: number): Promise<Uint8Array> {
    const ul = tag.getMifareUltralight(this.requireTagInfo(handle));
    try {
      ul.connect();
      const res = await ul.readMultiplePages(pageOffset);
      return decodeNumberArrayToUint8(res);
    } catch (err) {
      const mapped = this.normalizeCaughtError(err);
      throw new Error(`[${mapped.code}] ${mapped.message}`);
    } finally {
      try {
        ul.resetConnection();
      } catch (_e) {
        // ignore
      }
    }
  }

  public async mifareUltralightWritePage(handle: string, pageOffset: number, data: Uint8Array): Promise<void> {
    const ul = tag.getMifareUltralight(this.requireTagInfo(handle));
    try {
      ul.connect();
      await ul.writeSinglePage(pageOffset, encodeUint8ToNumberArray(data));
    } catch (err) {
      const mapped = this.normalizeCaughtError(err);
      throw new Error(`[${mapped.code}] ${mapped.message}`);
    } finally {
      try {
        ul.resetConnection();
      } catch (_e) {
        // ignore
      }
    }
  }

  public async mifareClassicAuthenticateSector(
    handle: string,
    sectorIndex: number,
    key: Uint8Array,
    isKeyA: boolean
  ): Promise<boolean> {
    const mc = tag.getMifareClassic(this.requireTagInfo(handle));
    try {
      mc.connect();
      await mc.authenticateSector(sectorIndex, encodeUint8ToNumberArray(key), isKeyA);
      return true;
    } catch (_err) {
      return false;
    } finally {
      try {
        mc.resetConnection();
      } catch (_e) {
        // ignore
      }
    }
  }

  public async mifareClassicReadBlock(handle: string, blockIndex: number): Promise<Uint8Array> {
    const mc = tag.getMifareClassic(this.requireTagInfo(handle));
    try {
      mc.connect();
      const res = await mc.readSingleBlock(blockIndex);
      return decodeNumberArrayToUint8(res);
    } catch (err) {
      const mapped = this.normalizeCaughtError(err);
      throw new Error(`[${mapped.code}] ${mapped.message}`);
    } finally {
      try {
        mc.resetConnection();
      } catch (_e) {
        // ignore
      }
    }
  }

  public async mifareClassicWriteBlock(handle: string, blockIndex: number, data: Uint8Array): Promise<void> {
    const mc = tag.getMifareClassic(this.requireTagInfo(handle));
    try {
      mc.connect();
      await mc.writeSingleBlock(blockIndex, encodeUint8ToNumberArray(data));
    } catch (err) {
      const mapped = this.normalizeCaughtError(err);
      throw new Error(`[${mapped.code}] ${mapped.message}`);
    } finally {
      try {
        mc.resetConnection();
      } catch (_e) {
        // ignore
      }
    }
  }

  private async runTransceive(
    techSession: tag.TagSession,
    data: Uint8Array,
    timeoutMs?: number
  ): Promise<Uint8Array> {
    try {
      techSession.connect();
      if (timeoutMs !== undefined && timeoutMs > 0) {
        techSession.setTimeout(timeoutMs);
      }
      const res = await techSession.transmit(encodeUint8ToNumberArray(data));
      return decodeNumberArrayToUint8(res);
    } catch (err) {
      const mapped = this.normalizeCaughtError(err);
      throw new Error(`[${mapped.code}] ${mapped.message}`);
    } finally {
      try {
        techSession.resetConnection();
      } catch (_e) {
        // ignore
      }
    }
  }
}
