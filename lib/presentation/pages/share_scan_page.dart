import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../data/services/http_share_service.dart';
import 'share_receive_page.dart';

class ShareScanPage extends StatefulWidget {
  const ShareScanPage({super.key});

  @override
  State<ShareScanPage> createState() => _ShareScanPageState();
}

class _ShareScanPageState extends State<ShareScanPage> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null) continue;
      final endpoint = ShareEndpoint.tryParse(raw);
      if (endpoint == null) continue;
      _handled = true;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => ShareReceivePage(endpoint: endpoint),
        ),
      );
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('扫码接收')),
      body: Stack(
        children: [
          MobileScanner(controller: _controller, onDetect: _onDetect),
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                '对准对方屏幕上的二维码',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onInverseSurface,
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.inverseSurface.withValues(alpha: 0.8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
