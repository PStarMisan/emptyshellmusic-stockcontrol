import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/app_scope.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/states.dart';
import '../../widgets/ui.dart';
import '../catalog/product_page.dart';

/// Сканирование штрихкода камерой (Android / Web). На Windows — ручной ввод
/// или USB-сканер (работает как клавиатура: вводит код и Enter).
class ScannerPage extends StatefulWidget {
  const ScannerPage({super.key, this.standalone = false, this.pickMode = false});
  final bool standalone;

  /// true — вернуть найденный товар вызывающему экрану (Navigator.pop)
  final bool pickMode;
  @override
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage> {
  static bool get cameraSupported =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

  MobileScannerController? _controller;
  final _manual = TextEditingController();
  final _focus = FocusNode();
  bool _cameraOn = cameraSupported;
  bool _busy = false;
  String? _lastCode;
  String? _notFound;
  Product? _found;

  @override
  void initState() {
    super.initState();
    if (_cameraOn) _startCamera();
  }

  void _startCamera() {
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      formats: const [BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.code128, BarcodeFormat.qrCode],
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    _manual.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _lookup(String raw) async {
    final code = raw.trim();
    if (code.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _lastCode = code;
      _notFound = null;
      _found = null;
    });
    try {
      final p = await context.repo.productByCode(code);
      if (!mounted) return;
      if (p == null) {
        setState(() => _notFound = code);
      } else if (widget.pickMode) {
        Navigator.pop(context, p);
        return;
      } else {
        setState(() => _found = p);
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.pickMode ? 'Выбор товара сканером' : 'Сканирование штрихкода'),
        actions: [
          if (cameraSupported)
            IconButton(
              tooltip: _cameraOn ? 'Выключить камеру' : 'Включить камеру',
              icon: Icon(_cameraOn ? Icons.videocam_off_outlined : Icons.videocam_outlined),
              onPressed: () => setState(() {
                _cameraOn = !_cameraOn;
                if (_cameraOn) {
                  _startCamera();
                } else {
                  _controller?.dispose();
                  _controller = null;
                }
              }),
            ),
          if (_cameraOn && _controller != null)
            IconButton(
              tooltip: 'Фонарик',
              icon: const Icon(Icons.flashlight_on_outlined),
              onPressed: () => _controller?.toggleTorch(),
            ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(AppSpacing.lg), children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (_cameraOn && _controller != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  child: AspectRatio(
                    aspectRatio: 4 / 3,
                    child: Stack(fit: StackFit.expand, children: [
                      MobileScanner(
                        controller: _controller!,
                        onDetect: (capture) {
                          final codes = capture.barcodes.map((b) => b.rawValue).whereType<String>().toList();
                          if (codes.isNotEmpty && codes.first != _lastCode) _lookup(codes.first);
                        },
                      ),
                      const _ScanFrame(),
                    ]),
                  ),
                )
              else
                AppCard(
                  child: Column(children: [
                    const MusicIllustration(kind: Illustration.search, size: 110),
                    const SizedBox(height: AppSpacing.sm),
                    Text(cameraSupported ? 'Камера выключена' : 'Камера недоступна на этой платформе', style: t.titleMedium),
                    const SizedBox(height: 4),
                    Text('Введите штрихкод/артикул вручную или используйте USB-сканер — он вводит код автоматически.',
                        textAlign: TextAlign.center, style: t.bodySmall),
                  ]),
                ),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: _manual,
                focusNode: _focus,
                autofocus: !_cameraOn,
                textInputAction: TextInputAction.search,
                onSubmitted: (v) {
                  _lookup(v);
                  _manual.clear();
                  _focus.requestFocus();
                },
                decoration: InputDecoration(
                  labelText: 'Штрихкод или артикул',
                  hintText: 'например 2000010000006 или ESM-ACC-001',
                  prefixIcon: const Icon(Icons.keyboard_alt_outlined),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.arrow_forward_rounded),
                    onPressed: () {
                      _lookup(_manual.text);
                      _manual.clear();
                    },
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AnimatedSwitcher(duration: const Duration(milliseconds: 250), child: _result(context)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _result(BuildContext context) {
    if (_busy) return const Center(key: ValueKey('busy'), child: CircularProgressIndicator());
    if (_notFound != null) {
      return AppCard(
        key: ValueKey('nf-$_notFound'),
        child: Row(children: [
          const Icon(Icons.search_off_rounded, color: AppColors.warning, size: 36),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Код не найден', style: Theme.of(context).textTheme.titleMedium),
              Text('Товара со штрихкодом или артикулом «$_notFound» нет в каталоге. '
                  'Проверьте код или добавьте товар (руководитель/снабженец).'),
            ]),
          ),
        ]),
      );
    }
    final p = _found;
    if (p == null) {
      return Text('Наведите камеру на штрихкод товара',
          key: const ValueKey('hint'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall);
    }
    return AppCard(
      key: ValueKey(p.id),
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProductPage(productId: p.id))),
      child: Row(children: [
        ProductThumb(imagePath: p.imagePath, categoryId: p.categoryId, size: 64),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.displayName, style: Theme.of(context).textTheme.titleMedium),
            Text('${p.sku} · ${p.barcode}'),
            const SizedBox(height: 4),
            Text('Остаток: ${Fmt.qtyUnit(p.totalStock, p.unit)}', style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ),
        const Icon(Icons.chevron_right),
      ]),
    );
  }
}

class _ScanFrame extends StatefulWidget {
  const _ScanFrame();
  @override
  State<_ScanFrame> createState() => _ScanFrameState();
}

/// Рамка сканера с бегающим «лазером»
class _ScanFrameState extends State<_ScanFrame> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Center(
          child: Container(
            width: 260,
            height: 140,
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.primaryLight, width: 3),
              borderRadius: BorderRadius.circular(16),
            ),
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, _) => Align(
                alignment: Alignment(0, -0.9 + 1.8 * Curves.easeInOut.transform(_c.value)),
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: AppColors.danger,
                    boxShadow: [BoxShadow(color: AppColors.danger.withValues(alpha: 0.8), blurRadius: 10, spreadRadius: 1)],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
