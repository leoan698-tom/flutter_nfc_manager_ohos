# flutter_nfc_manager_ohos

> **企业级鸿蒙 NEXT 迁移与硬件外设定制支持**
>
> 遇到金融 POS `IsoDep` APDU 指令超时、门禁/水电卡 `MifareClassic` 扇区密钥兼容、工业设备外设定制或遗留插件紧急鸿蒙化？欢迎直接通过 **[Enterprise Customization Issue 表单](https://github.com/leoan698-tom/flutter_nfc_manager_ohos/issues/new?template=enterprise_customization.yml)** 提交硬件型号与联调周期需求。

基于 OpenHarmony `@kit.ConnectivityKit` (`@ohos.nfc.tag`) 实现的高频 Flutter NFC 插件 **`nfc_manager` (`v4.4.0+ohos.1`)** 鸿蒙原生补齐方案，采用 **“纯原生 ArkTS 核心 HAR（零 Flutter 引擎依赖，可直接发布 ohpm 中心仓）+ Flutter 联邦/兼容桥接层”** 双层架构。

## 为什么需要这个项目？

1. **解决 `pub.dev` 原生缺失**：上游 `nfc_manager`（月下载 13.1 万+）在 HarmonyOS NEXT 上调用会直接抛出 `UnsupportedError: ohos is not supported` 或 `MissingPluginException`。
2. **解决 `ohpm.openharmony.cn` 依赖 `@ohos/flutter_ohos` HTTP 404 问题**：`ohpm` 中心仓并未托管 `@ohos/flutter_ohos`，因此纯核心能力抽离为独立 HAR 包 `@leoan/ohos-nfc-core`（零 Flutter 引擎依赖），同时供纯 ArkTS 原生应用与 Flutter 插件共同复用。
3. **解决 API 12+ 前台读卡生命周期坑**：内置 `UIAbility` 前后台生命周期监听，切后台自动释放 `tag.off('readerMode')`、回前台自动重武装，彻底规避 `3100202`（非前台 Ability 注册读卡模式）与 `3100201` 句柄失效问题。

## 协议与能力矩阵

| 模块 | OpenHarmony 原生 API | 能力说明 |
| :--- | :--- | :--- |
| 可用性检测 | `nfcController.isNfcOpen()` | 区分 `enabled` / `disabled` / `unsupported` |
| 前台读卡 | `tag.on('readerMode', ElementName, techList)` | 自动携带 `bundleName / abilityName / moduleName` |
| NDEF 读写锁 | `tag.getNdef()` + `NdefCodec` | 完整 NFC Forum NDEF 二进制帧编解码与 `setReadOnly` |
| IsoDep (APDU) | `tag.getIsoDep()` | 无符号字节转换（防 `0x80..0xFF` 符号位溢出）、超时设置 |
| NfcA / NfcB / NfcF / NfcV | `tag.getNfcA/B/F/V()` | 全协议底层 `transceive` 与 ATQA/SAK/PMm 元数据提取 |
| Mifare Ultralight / Classic | `tag.getMifareUltralight/Classic()` | 页读写、KeyA/KeyB 扇区认证与块读写 |

## 接入方式

### 1. Flutter 项目零改造成本接入（`dependency_overrides`）

```yaml
dependencies:
  nfc_manager: ^4.4.0

dependency_overrides:
  nfc_manager:
    git:
      url: https://github.com/leoan698-tom/flutter_nfc_manager_ohos.git
      ref: main
```

### 2. 纯 ArkTS / 鸿蒙原生项目直接引用核心 HAR

```bash
ohpm install @leoan/ohos-nfc-core
```

### 3. 必需权限配置（`ohos/entry/src/main/module.json5`）

见 [example/ohos/entry/src/main/module.json5](example/ohos/entry/src/main/module.json5)：必须声明 `ohos.permission.NFC_TAG` 并在 `skills.actions` 中配置 `ohos.nfc.tag.action.TAG_FOUND`。

## 工程结构

- `packages/ohos_nfc_core/`：Layer 1 纯 ArkTS 核心 HAR（零 Flutter 依赖，可直接 `ohpm publish`）
- `lib/` & `ohos/`：Layer 2 Flutter 插件兼容接口与 `NfcManagerOhosPlugin` 桥接
- `example/`：完整权限声明与读写示例
