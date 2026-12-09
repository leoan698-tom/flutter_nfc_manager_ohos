import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_ohos.dart';

void main() => runApp(const MaterialApp(home: NfcDemoPage()));

class NfcDemoPage extends StatefulWidget {
  const NfcDemoPage({super.key});

  @override
  State<NfcDemoPage> createState() => _NfcDemoPageState();
}

class _NfcDemoPageState extends State<NfcDemoPage> {
  String _log = 'Ready';

  Future<void> _startScan() async {
    final availability = await NfcManager.instance.checkAvailability();
    if (availability != NfcAvailability.enabled) {
      setState(() => _log = 'NFC unavailable: $availability');
      return;
    }

    setState(() => _log = 'Polling ISO14443 / ISO15693 / ISO18092...');
    await NfcManager.instance.startSession(
      pollingOptions: {
        NfcPollingOption.iso14443,
        NfcPollingOption.iso15693,
        NfcPollingOption.iso18092,
      },
      onDiscovered: (NfcTag tag) async {
        final ndef = NdefOhos.from(tag);
        final isoDep = IsoDepOhos.from(tag);
        if (isoDep != null) {
          final resp = await isoDep.transceive(
            data: Uint8List.fromList([0x00, 0xa4, 0x04, 0x00, 0x00]),
          );
          setState(() => _log = 'IsoDep response: $resp');
        } else if (ndef != null) {
          final msg = await ndef.read();
          setState(() => _log = 'NDEF records: ${msg?.records.length ?? 0}');
        } else {
          setState(() => _log = 'Discovered non-NDEF/IsoDep tag');
        }
        await NfcManager.instance.stopSession();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('OHOS NFC Manager Demo')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ElevatedButton(onPressed: _startScan, child: const Text('Start NFC Scan')),
            const SizedBox(height: 16),
            SelectableText(_log),
          ],
        ),
      ),
    );
  }
}
