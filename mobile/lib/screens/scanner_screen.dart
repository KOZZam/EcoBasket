import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../services/basket_store.dart';
import '../services/links.dart';
import '../services/open_food_facts_service.dart';
import '../services/scan_messages.dart';
import '../services/visit_counter.dart';
import '../theme/app_theme.dart';
import '../widgets/basket_counter.dart';
import 'product_detail_screen.dart';

/// Looks up [barcode], remembers it in the scan history and opens the
/// product page. Shows a short message when that fails. Used by Search.
Future<void> openProduct(
    BuildContext context, OpenFoodFactsService service, String barcode) async {
  try {
    final product = await service.lookUp(barcode);
    if (!context.mounted) return;
    await context.read<BasketStore>().recordScan(product);
    if (!context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProductDetailScreen(product: product)),
    );
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(lookupErrorMessage(e)),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ));
  }
}

/// Opens the camera with a name, so "Scan more" can find its way back.
Route<void> scannerRoute() => MaterialPageRoute(
      // Marked with arguments, not a name: on the web a route name would
      // show in the address bar.
      settings: const RouteSettings(arguments: ScannerScreen.routeName),
      builder: (_) => const ScannerScreen(),
    );

Future<void> openScannerRoute(BuildContext context) =>
    Navigator.push(context, scannerRoute());

/// Full-screen camera (Figma 4 and 5.1). Scanning is automatic, so there is
/// no shutter button (plan 3.3).
class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key, this.service});

  /// For tests; the screen makes its own otherwise.
  final OpenFoodFactsService? service;

  static const routeName = 'scanner';

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

/// What the bubble at the top says.
sealed class _Bubble {
  const _Bubble();
}

class _Hint extends _Bubble {
  const _Hint();
}

class _NotFound extends _Bubble {
  const _NotFound(this.barcode);
  final String barcode;
}

class _Problem extends _Bubble {
  const _Problem(this.message);
  final String message;
}

class _ScannerScreenState extends State<ScannerScreen>
    with WidgetsBindingObserver {
  // Food barcodes only: looking for fewer formats makes each try faster,
  // so the scanner gets more chances at a tilted barcode.
  final MobileScannerController controller = MobileScannerController(
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
    ],
  );
  late final OpenFoodFactsService _openFoodFacts =
      widget.service ?? OpenFoodFactsService();
  bool _isProcessing = false;
  String? _lastScannedCode;
  _Bubble _bubble = const _Hint();
  Timer? _bubbleTimer;

  // The camera and its barcode reader use more power than anything else in
  // the app, so they run only while the person sees the scanner: not under
  // the product page, and not while the app is in the background.
  bool _covered = false;
  bool _away = false;
  Future<void> _camera = Future.value();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Not on "inactive": on the web that also comes with the camera
    // permission prompt.
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _away = true;
      case AppLifecycleState.resumed:
        _away = false;
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        return;
    }
    _updateCamera();
  }

  /// Starts or stops the camera to match [_covered] and [_away], one change
  /// at a time. Before the camera has started once, the scanner starts it
  /// itself.
  void _updateCamera() {
    _camera = _camera.then((_) async {
      if (!mounted || !controller.value.isInitialized) return;
      try {
        if (_covered || _away) {
          await controller.stop();
        } else {
          await controller.start();
        }
      } catch (_) {
        // The camera's own error message shows on the screen.
      }
    });
  }

  /// Opens [route] over the scanner, with the camera off until it closes.
  Future<void> _cover(Route<void> route) async {
    _covered = true;
    _updateCamera();
    await Navigator.push(context, route);
    _covered = false;
    if (mounted) _updateCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bubbleTimer?.cancel();
    controller.dispose();
    if (widget.service == null) _openFoodFacts.close();
    super.dispose();
  }

  /// Shows [bubble], then goes back to the hint after a few seconds.
  void _show(_Bubble bubble) {
    _bubbleTimer?.cancel();
    setState(() => _bubble = bubble);
    _bubbleTimer = Timer(Duration(seconds: bubble is _NotFound ? 5 : 3), () {
      if (mounted) setState(() => _bubble = const _Hint());
    });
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
    VisitCounter.count(VisitEvent.scan);

    try {
      final product = await _openFoodFacts.lookUp(code);
      VisitCounter.count(VisitEvent.productFound);
      if (!mounted) return;
      await context.read<BasketStore>().recordScan(product);
      if (!mounted) return;
      _bubbleTimer?.cancel();
      setState(() => _bubble = const _Hint());
      unawaited(_cover(MaterialPageRoute(
          builder: (context) => ProductDetailScreen(product: product))));
    } catch (e) {
      if (e is ProductNotFound) VisitCounter.count(VisitEvent.productNotFound);
      if (!mounted) return;
      _show(e is ProductNotFound
          ? _NotFound(code)
          : _Problem(lookupErrorMessage(e)));
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
        // The camera keeps seeing the same code while it's in view. Ignore
        // it for a while so the same message doesn't pop up again and again.
        final scanned = _lastScannedCode;
        Future.delayed(const Duration(seconds: 8), () {
          if (mounted && _lastScannedCode == scanned) {
            setState(() => _lastScannedCode = null);
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.camera,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: controller,
            onDetect: _handleBarcode,
            errorBuilder: (context, error, child) => Container(
              color: AppColors.navy,
              padding: const EdgeInsets.symmetric(horizontal: 32),
              // Below the frame, above the buttons.
              alignment: const Alignment(0, 0.6),
              child: Text(
                cameraErrorMessage(error.errorCode),
                textAlign: TextAlign.center,
                style: AppText.label.copyWith(color: AppColors.white),
              ),
            ),
          ),
          const IgnorePointer(child: CustomPaint(painter: ScannerFrame())),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 12, 0),
              child: Column(
                children: [
                  Row(
                    children: [
                      _RoundButton(
                        tooltip: 'Back',
                        icon: Icons.arrow_back,
                        onPressed: () => Navigator.pop(context),
                      ),
                      const Spacer(),
                      const BasketCounter(),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: _BubbleView(
                      key: ValueKey(_bubble),
                      bubble: _bubble,
                      processing: _isProcessing,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _RoundButton(
                    tooltip: 'Type barcode',
                    icon: Icons.keyboard,
                    onPressed: _typeBarcode,
                    large: true,
                  ),
                  const SizedBox(width: 24),
                  _RoundButton(
                    tooltip: 'Light',
                    icon: Icons.flashlight_on,
                    onPressed: () => controller.toggleTorch(),
                    large: true,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BubbleView extends StatelessWidget {
  const _BubbleView(
      {super.key, required this.bubble, required this.processing});

  final _Bubble bubble;
  final bool processing;

  @override
  Widget build(BuildContext context) {
    final card = BoxDecoration(
        color: AppColors.white, borderRadius: BorderRadius.circular(16));
    switch (bubble) {
      case _Hint():
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          decoration: BoxDecoration(
              color: AppColors.orangeMist,
              borderRadius: BorderRadius.circular(16)),
          child: Text(
            processing ? 'Looking it up…' : 'Let\'s find that bar code',
            style: AppText.section,
          ),
        );
      case _NotFound(:final barcode):
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: 12),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          decoration: card,
          child: Column(
            children: [
              const Text('Oops, we don\'t know this one yet',
                  style: AppText.section, textAlign: TextAlign.center),
              const SizedBox(height: 6),
              const Text(
                'You found a rare one! It isn\'t in Open Food Facts yet. '
                'Anyone can add it there.',
                style: AppText.label,
                textAlign: TextAlign.center,
              ),
              TextButton(
                onPressed: () => openLink(context, Links.addProduct(barcode)),
                child: Text('Add it to Open Food Facts',
                    style: AppText.strong.copyWith(color: AppColors.orange)),
              ),
            ],
          ),
        );
      case _Problem(:final message):
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: 12),
          padding: const EdgeInsets.all(16),
          decoration: card,
          child:
              Text(message, style: AppText.label, textAlign: TextAlign.center),
        );
    }
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.large = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: large ? AppColors.lime : AppColors.navyGlass,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        iconSize: large ? 28 : 24,
        padding: EdgeInsets.all(large ? 14 : 8),
        color: large ? AppColors.navy : AppColors.white,
        icon: Icon(icon),
        onPressed: onPressed,
      ),
    );
  }
}

/// The white rounded corner brackets of Figma 4.
class ScannerFrame extends CustomPainter {
  const ScannerFrame();

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.width * 0.62;
    final rect = Rect.fromCenter(
        center: Offset(size.width / 2, size.height * 0.5),
        width: side,
        height: side * 1.25);
    const radius = 36.0;
    const arm = 26.0;
    final paint = Paint()
      ..color = AppColors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;

    void corner(Offset c, double dx, double dy) {
      // From the end of one arm, round the corner, to the end of the other.
      final path = Path()
        ..moveTo(c.dx, c.dy + dy * (radius + arm))
        ..lineTo(c.dx, c.dy + dy * radius)
        ..arcToPoint(Offset(c.dx + dx * radius, c.dy),
            radius: const Radius.circular(radius), clockwise: dx * dy > 0)
        ..lineTo(c.dx + dx * (radius + arm), c.dy);
      canvas.drawPath(path, paint);
    }

    corner(rect.topLeft, 1, 1);
    corner(rect.topRight, -1, 1);
    corner(rect.bottomLeft, 1, -1);
    corner(rect.bottomRight, -1, -1);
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
