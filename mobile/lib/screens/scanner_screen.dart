import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../services/basket_store.dart';
import '../services/links.dart';
import '../services/open_food_facts_service.dart';
import '../services/scan_messages.dart';
import 'product_detail_screen.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final MobileScannerController controller = MobileScannerController();
  final OpenFoodFactsService _openFoodFacts = OpenFoodFactsService();
  bool _isProcessing = false;
  String? _lastScannedCode;

  @override
  void dispose() {
    controller.dispose();
    _openFoodFacts.close();
    super.dispose();
  }

  Future<void> _handleBarcode(BarcodeCapture barcodeCapture) async {
    final List<Barcode> barcodes = barcodeCapture.barcodes;
    if (barcodes.isEmpty) return;
    final String? code = barcodes.first.rawValue;
    if (code == null || code == _lastScannedCode) return;
    await _lookUp(code);
  }

  /// For when the camera can't read a code, or there is no camera.
  Future<void> _typeBarcode() async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _BarcodeDialog(),
    );
    if (code != null && code.trim().isNotEmpty) await _lookUp(code.trim());
  }

  Future<void> _lookUp(String code) async {
    if (_isProcessing) return;

    setState(() {
      _isProcessing = true;
      _lastScannedCode = code;
    });

    try {
      final product = await _openFoodFacts.lookUp(code);

      if (!mounted) return;
      await context.read<BasketStore>().recordScan(product);
      if (!mounted) return;

      // Navigate to product detail screen
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ProductDetailScreen(product: product),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      // One short message at a time; it closes by itself after 3 seconds,
      // even with the "Add it" button (Flutter keeps those open by default).
      final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(lookupErrorMessage(e)),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          duration: const Duration(seconds: 3),
          persist: false,
          // Nobody is notified of missing products; anyone can add them.
          action: e is ProductNotFound
              ? SnackBarAction(
                  label: 'Add it',
                  textColor: Colors.white,
                  onPressed: () => openLink(context, Links.addProduct(code)),
                )
              : null,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
        // The camera keeps seeing the same code while it's in view. Ignore
        // it for a while so the same message doesn't pop up again and again.
        final scanned = _lastScannedCode;
        Future.delayed(const Duration(seconds: 8), () {
          if (mounted && _lastScannedCode == scanned) {
            setState(() {
              _lastScannedCode = null;
            });
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Product'),
        actions: [
          IconButton(
            tooltip: 'Type barcode',
            icon: const Icon(Icons.keyboard, color: Colors.white),
            onPressed: _typeBarcode,
          ),
          IconButton(
            icon: const Icon(Icons.flash_on, color: Colors.white),
            onPressed: () => controller.toggleTorch(),
          ),
          IconButton(
            icon: const Icon(Icons.camera_rear, color: Colors.white),
            onPressed: () => controller.switchCamera(),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: controller,
            onDetect: _handleBarcode,
            errorBuilder: (context, error, child) => Container(
              color: Colors.black,
              padding: const EdgeInsets.all(32),
              alignment: Alignment.center,
              child: Text(
                cameraErrorMessage(error.errorCode),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
          ),
          if (_isProcessing)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: Colors.white),
                    SizedBox(height: 16),
                    Text(
                      'Processing...',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          // Scanning overlay
          CustomPaint(
            painter: ScannerOverlay(),
            child: Container(),
          ),
          // Instructions
          Positioned(
            bottom: 100,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(16),
              child: const Text(
                'Position the barcode within the frame',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  shadows: [
                    Shadow(
                      color: Colors.black,
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ScannerOverlay extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));

    final cutoutSize = size.width * 0.7;
    final left = (size.width - cutoutSize) / 2;
    final top = (size.height - cutoutSize) / 2;

    final cutoutPath = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, cutoutSize, cutoutSize),
          const Radius.circular(12),
        ),
      );

    final overlayPath = Path.combine(
      PathOperation.difference,
      path,
      cutoutPath,
    );

    canvas.drawPath(overlayPath, Paint()..color = Colors.black54);

    // Draw corner brackets
    const cornerLength = 30.0;
    const cornerWidth = 4.0;
    final cornerPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = cornerWidth;

    // Top-left
    canvas.drawLine(
      Offset(left, top + cornerLength),
      Offset(left, top),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(left, top),
      Offset(left + cornerLength, top),
      cornerPaint,
    );

    // Top-right
    canvas.drawLine(
      Offset(left + cutoutSize - cornerLength, top),
      Offset(left + cutoutSize, top),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(left + cutoutSize, top),
      Offset(left + cutoutSize, top + cornerLength),
      cornerPaint,
    );

    // Bottom-left
    canvas.drawLine(
      Offset(left, top + cutoutSize - cornerLength),
      Offset(left, top + cutoutSize),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(left, top + cutoutSize),
      Offset(left + cornerLength, top + cutoutSize),
      cornerPaint,
    );

    // Bottom-right
    canvas.drawLine(
      Offset(left + cutoutSize - cornerLength, top + cutoutSize),
      Offset(left + cutoutSize, top + cutoutSize),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(left + cutoutSize, top + cutoutSize - cornerLength),
      Offset(left + cutoutSize, top + cutoutSize),
      cornerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BarcodeDialog extends StatefulWidget {
  const _BarcodeDialog();

  @override
  State<_BarcodeDialog> createState() => _BarcodeDialogState();
}

class _BarcodeDialogState extends State<_BarcodeDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Type barcode'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration:
            const InputDecoration(hintText: 'The numbers under the barcode'),
        onSubmitted: (value) => Navigator.pop(context, value),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        TextButton(
            onPressed: () => Navigator.pop(context, _controller.text),
            child: const Text('Look up')),
      ],
    );
  }
}
