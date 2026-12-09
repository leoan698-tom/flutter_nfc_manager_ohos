import {
  AbilityAware,
  AbilityPluginBinding,
  FlutterPlugin,
  FlutterPluginBinding,
  MethodCall,
  MethodCallHandler,
  MethodChannel,
  MethodResult
} from '@ohos/flutter_ohos';
import { AbilityLifecycleCallback, common } from '@kit.AbilityKit';
import UIAbility from '@ohos.app.ability.UIAbility';
import {
  NdefRecordPayload,
  NfcCoreSession,
  TagSnapshot
} from '@leoan/ohos-nfc-core';

const CHANNEL_NAME = 'dev.flutter.plugins.nfc_manager/ohos';

export default class NfcManagerOhosPlugin implements FlutterPlugin, MethodCallHandler, AbilityAware {
  private channel: MethodChannel | null = null;
  private abilityBinding: AbilityPluginBinding | null = null;
  private coreSession: NfcCoreSession = new NfcCoreSession();
  private lifecycleId: number = -1;
  private applicationContext: common.ApplicationContext | null = null;

  getUniqueClassName(): string {
    return 'NfcManagerOhosPlugin';
  }

  onAttachedToEngine(binding: FlutterPluginBinding): void {
    this.channel = new MethodChannel(binding.getBinaryMessenger(), CHANNEL_NAME);
    this.channel.setMethodCallHandler(this);
  }

  onDetachedFromEngine(_binding: FlutterPluginBinding): void {
    this.unregisterLifecycle();
    this.coreSession.stopReaderMode(this.getAbilityContext() ?? undefined);
    this.channel?.setMethodCallHandler(null);
    this.channel = null;
  }

  onAttachedToAbility(binding: AbilityPluginBinding): void {
    this.abilityBinding = binding;
    this.registerLifecycle(binding);
  }

  onDetachedFromAbility(): void {
    this.unregisterLifecycle();
    const ctx = this.getAbilityContext();
    this.coreSession.stopReaderMode(ctx ?? undefined);
    this.abilityBinding = null;
  }

  private getAbilityContext(): common.UIAbilityContext | null {
    return this.abilityBinding?.getAbility()?.context ?? null;
  }

  private registerLifecycle(binding: AbilityPluginBinding): void {
    this.unregisterLifecycle();
    const ctx = binding.getAbility()?.context;
    if (!ctx) {
      return;
    }
    const appCtx = ctx.getApplicationContext();
    this.applicationContext = appCtx;
    const callback: AbilityLifecycleCallback = {
      onAbilityForeground: (ability: UIAbility) => {
        if (ability === binding.getAbility()) {
          this.coreSession.handleForeground(ability.context);
        }
      },
      onAbilityBackground: (ability: UIAbility) => {
        if (ability === binding.getAbility()) {
          this.coreSession.handleBackground(ability.context);
        }
      },
      onAbilityCreate: () => {},
      onWindowStageCreate: () => {},
      onWindowStageActive: () => {},
      onWindowStageInactive: () => {},
      onWindowStageDestroy: () => {},
      onAbilityDestroy: () => {},
      onAbilityContinue: () => {}
    };
    try {
      this.lifecycleId = appCtx.on('abilityLifecycle', callback);
    } catch (_err) {
      this.lifecycleId = -1;
    }
  }

  private unregisterLifecycle(): void {
    if (this.applicationContext !== null && this.lifecycleId >= 0) {
      try {
        this.applicationContext.off('abilityLifecycle', this.lifecycleId);
      } catch (_err) {
        // ignore
      }
      this.lifecycleId = -1;
      this.applicationContext = null;
    }
  }

  onMethodCall(call: MethodCall, result: MethodResult): void {
    switch (call.method) {
      case 'checkAvailability':
        result.success(this.coreSession.checkAvailability());
        break;
      case 'startSession':
        this.handleStartSession(call, result);
        break;
      case 'stopSession':
        this.coreSession.stopReaderMode(this.getAbilityContext() ?? undefined);
        result.success(null);
        break;
      case 'ndefRead':
        this.handleNdefRead(call, result);
        break;
      case 'ndefWrite':
        this.handleNdefWrite(call, result);
        break;
      case 'ndefWriteLock':
        this.handleNdefWriteLock(call, result);
        break;
      case 'isoDepTransceive':
        this.handleTransceive('isoDep', call, result);
        break;
      case 'nfcATransceive':
        this.handleTransceive('nfcA', call, result);
        break;
      case 'nfcBTransceive':
        this.handleTransceive('nfcB', call, result);
        break;
      case 'nfcFTransceive':
        this.handleTransceive('nfcF', call, result);
        break;
      case 'nfcVTransceive':
        this.handleTransceive('nfcV', call, result);
        break;
      case 'mifareUltralightReadPages':
        this.handleMifareUltralightRead(call, result);
        break;
      case 'mifareUltralightWritePage':
        this.handleMifareUltralightWrite(call, result);
        break;
      case 'mifareClassicAuthenticateSector':
        this.handleMifareClassicAuth(call, result);
        break;
      case 'mifareClassicReadBlock':
        this.handleMifareClassicRead(call, result);
        break;
      case 'mifareClassicWriteBlock':
        this.handleMifareClassicWrite(call, result);
        break;
      default:
        result.notImplemented();
    }
  }

  private handleStartSession(call: MethodCall, result: MethodResult): void {
    const ctx = this.getAbilityContext();
    if (ctx === null) {
      result.error('NO_ABILITY_CONTEXT', 'NfcManagerOhosPlugin is not attached to a UIAbility.', null);
      return;
    }
    const pollingRaw = call.argument('pollingOptions') as Array<string> | undefined;
    const pollingOptions = pollingRaw ? [...pollingRaw] : ['iso14443'];
    try {
      this.coreSession.startReaderMode(ctx, pollingOptions, (snapshot: TagSnapshot) => {
        this.channel?.invokeMethod('onTagDiscovered', snapshot);
      });
      result.success(null);
    } catch (err) {
      result.error('NFC_START_FAILED', (err as Error).message, null);
    }
  }

  private handleNdefRead(call: MethodCall, result: MethodResult): void {
    const handle = call.argument('handle') as string;
    this.coreSession.ndefRead(handle)
      .then((records) => result.success(records))
      .catch((err: Error) => result.error('NDEF_READ_FAILED', err.message, null));
  }

  private handleNdefWrite(call: MethodCall, result: MethodResult): void {
    const handle = call.argument('handle') as string;
    const records = (call.argument('records') as Array<NdefRecordPayload>) ?? [];
    this.coreSession.ndefWrite(handle, records)
      .then(() => result.success(null))
      .catch((err: Error) => result.error('NDEF_WRITE_FAILED', err.message, null));
  }

  private handleNdefWriteLock(call: MethodCall, result: MethodResult): void {
    const handle = call.argument('handle') as string;
    this.coreSession.ndefWriteLock(handle)
      .then(() => result.success(null))
      .catch((err: Error) => result.error('NDEF_LOCK_FAILED', err.message, null));
  }

  private handleTransceive(tech: string, call: MethodCall, result: MethodResult): void {
    const handle = call.argument('handle') as string;
    const data = call.argument('data') as Uint8Array;
    const timeoutMs = call.argument('timeoutMs') as number | undefined;
    let promise: Promise<Uint8Array>;
    if (tech === 'isoDep') {
      promise = this.coreSession.isoDepTransceive(handle, data, timeoutMs);
    } else if (tech === 'nfcA') {
      promise = this.coreSession.nfcATransceive(handle, data, timeoutMs);
    } else if (tech === 'nfcB') {
      promise = this.coreSession.nfcBTransceive(handle, data);
    } else if (tech === 'nfcF') {
      promise = this.coreSession.nfcFTransceive(handle, data);
    } else {
      promise = this.coreSession.nfcVTransceive(handle, data);
    }
    promise
      .then((resp) => result.success(resp))
      .catch((err: Error) => result.error('TRANSCEIVE_FAILED', err.message, null));
  }

  private handleMifareUltralightRead(call: MethodCall, result: MethodResult): void {
    const handle = call.argument('handle') as string;
    const pageOffset = call.argument('pageOffset') as number;
    this.coreSession.mifareUltralightReadPages(handle, pageOffset)
      .then((bytes) => result.success(bytes))
      .catch((err: Error) => result.error('MIFARE_UL_READ_FAILED', err.message, null));
  }

  private handleMifareUltralightWrite(call: MethodCall, result: MethodResult): void {
    const handle = call.argument('handle') as string;
    const pageOffset = call.argument('pageOffset') as number;
    const data = call.argument('data') as Uint8Array;
    this.coreSession.mifareUltralightWritePage(handle, pageOffset, data)
      .then(() => result.success(null))
      .catch((err: Error) => result.error('MIFARE_UL_WRITE_FAILED', err.message, null));
  }

  private handleMifareClassicAuth(call: MethodCall, result: MethodResult): void {
    const handle = call.argument('handle') as string;
    const sectorIndex = call.argument('sectorIndex') as number;
    const key = call.argument('key') as Uint8Array;
    const isKeyA = call.argument('isKeyA') as boolean;
    this.coreSession.mifareClassicAuthenticateSector(handle, sectorIndex, key, isKeyA)
      .then((ok) => result.success(ok))
      .catch((err: Error) => result.error('MIFARE_AUTH_FAILED', err.message, null));
  }

  private handleMifareClassicRead(call: MethodCall, result: MethodResult): void {
    const handle = call.argument('handle') as string;
    const blockIndex = call.argument('blockIndex') as number;
    this.coreSession.mifareClassicReadBlock(handle, blockIndex)
      .then((bytes) => result.success(bytes))
      .catch((err: Error) => result.error('MIFARE_READ_FAILED', err.message, null));
  }

  private handleMifareClassicWrite(call: MethodCall, result: MethodResult): void {
    const handle = call.argument('handle') as string;
    const blockIndex = call.argument('blockIndex') as number;
    const data = call.argument('data') as Uint8Array;
    this.coreSession.mifareClassicWriteBlock(handle, blockIndex, data)
      .then(() => result.success(null))
      .catch((err: Error) => result.error('MIFARE_WRITE_FAILED', err.message, null));
  }
}
