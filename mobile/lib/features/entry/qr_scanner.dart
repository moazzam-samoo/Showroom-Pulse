import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/theme/sp_colors.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../data/fixtures/sample_fixtures.dart';

/// What came of opening the camera for the PC's pairing QR.
sealed class QrScan {
  const QrScan();
}

/// The text the QR holds (check it with `PairingQr.codeOf`).
class QrRead extends QrScan {
  const QrRead(this.payload);
  final String payload;
}

class QrCancelled extends QrScan {
  const QrCancelled();
}

/// The owner did not allow the camera.
class QrCameraDenied extends QrScan {
  const QrCameraDenied();
}

/// Scans one QR (M12). Injected so tests and previews need no camera.
abstract interface class QrScanner {
  Future<QrScan> scan(BuildContext context);
}

/// Previews and tests: reads the sample code at once.
class SampleQrScanner implements QrScanner {
  const SampleQrScanner([this.result = const QrRead(SampleFixtures.sampleQrPayload)]);
  final QrScan result;
  @override
  Future<QrScan> scan(BuildContext context) async => result;
}

/// The phone's camera. Android asks for the camera only now, when the owner
/// taps Scan QR.
class CameraQrScanner implements QrScanner {
  const CameraQrScanner();

  @override
  Future<QrScan> scan(BuildContext context) async {
    final result = await Navigator.of(context).push<QrScan>(
      MaterialPageRoute(builder: (_) => const _ScanPage()),
    );
    return result ?? const QrCancelled();
  }
}

class _ScanPage extends StatefulWidget {
  const _ScanPage();

  @override
  State<_ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<_ScanPage> {
  bool _done = false;

  void _finish(QrScan result) {
    if (_done || !mounted) return;
    _done = true;
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SpColors.navy,
      appBar: const SpAppBar(title: 'Scan QR', showBack: true),
      body: MobileScanner(
        onDetect: (capture) {
          final value = capture.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
          if (value != null) _finish(QrRead(value));
        },
        errorBuilder: (context, error) {
          if (error.errorCode == MobileScannerErrorCode.permissionDenied) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _finish(const QrCameraDenied()));
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }
}
// Authored by: Moazzam Samoo
