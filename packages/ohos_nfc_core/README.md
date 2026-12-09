# @leoan/ohos-nfc-core

Pure ArkTS HarmonyOS NEXT (`@kit.ConnectivityKit`) NFC foreground `readerMode` core library. Zero Flutter engine dependency so it can be published cleanly to `ohpm.openharmony.cn` and reused in pure ArkTS apps or Flutter plugins.

## Installation

```bash
ohpm install @leoan/ohos-nfc-core
```

## Required `module.json5`

```json
{
  "module": {
    "requestPermissions": [
      {
        "name": "ohos.permission.NFC_TAG",
        "reason": "$string:nfc_permission_reason",
        "usedScene": { "abilities": ["EntryAbility"], "when": "inuse" }
      }
    ],
    "abilities": [
      {
        "name": "EntryAbility",
        "skills": [
          {
            "actions": [
              "action.system.home",
              "ohos.nfc.tag.action.TAG_FOUND"
            ]
          }
        ]
      }
    ]
  }
}
```

## Usage

```ts
import { NfcCoreSession } from '@leoan/ohos-nfc-core';

const session = new NfcCoreSession();
const state = session.checkAvailability(); // 'enabled' | 'disabled' | 'unsupported'

session.startReaderMode(uiAbilityContext, ['iso14443', 'iso15693'], async (tag) => {
  if (tag.isoDep) {
    const resp = await session.isoDepTransceive(
      tag.handle,
      new Uint8Array([0x00, 0xa4, 0x04, 0x00, 0x00])
    );
  }
});
```
