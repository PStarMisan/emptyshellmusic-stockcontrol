import 'package:flutter/material.dart';

import '../core/app_scope.dart';
import '../core/theme.dart';
import 'fx.dart';
import 'ui.dart';

/// Галерея товара: листаемые фото с параллаксом, точки-индикаторы, миниатюры
/// и полноэкранный просмотр с зумом.
class ProductGallery extends StatefulWidget {
  const ProductGallery({
    super.key,
    required this.paths,
    required this.heroTag,
    this.captions = const [],
    this.categoryId,
    this.height = 320,
  });
  final List<String> paths;
  final List<String?> captions;
  final String heroTag;
  final String? categoryId;
  final double height;

  @override
  State<ProductGallery> createState() => _ProductGalleryState();
}

class _ProductGalleryState extends State<ProductGallery> {
  final _pc = PageController(viewportFraction: 0.92);
  int _page = 0;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _go(int i) => _pc.animateToPage(i, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) {
    final repo = context.appRead.repo;
    if (widget.paths.isEmpty) {
      return Center(
        child: Hero(
          tag: widget.heroTag,
          child: ProductThumb(categoryId: widget.categoryId, size: 220, radius: 24),
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return Column(children: [
      SizedBox(
        height: widget.height,
        child: PageView.builder(
          controller: _pc,
          itemCount: widget.paths.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (context, i) => AnimatedBuilder(
            animation: _pc,
            builder: (context, child) {
              var delta = 0.0;
              if (_pc.position.haveDimensions) delta = (_pc.page ?? 0) - i;
              final scale = 1 - (delta.abs() * 0.08).clamp(0.0, 0.08);
              return Transform.scale(scale: scale, child: child);
            },
            child: GestureDetector(
              onTap: () => _openFull(context, i),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  child: Stack(fit: StackFit.expand, children: [
                    _img(repo.productImageUrl(widget.paths[i]), i == 0 ? widget.heroTag : null),
                    // мягкое затемнение снизу для подписи
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.center,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Color(0x99000000)],
                        ),
                      ),
                    ),
                    if (i < widget.captions.length && widget.captions[i] != null)
                      Positioned(
                        left: 14,
                        bottom: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(99)),
                          child: Text(widget.captions[i]!,
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    Positioned(
                      right: 12,
                      bottom: 10,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(color: Colors.black38, shape: BoxShape.circle),
                        child: const Icon(Icons.zoom_out_map_rounded, color: Colors.white, size: 16),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      // точки-индикаторы
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < widget.paths.length; i++)
          GestureDetector(
            onTap: () => _go(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: _page == i ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(99),
                gradient: _page == i ? AppColors.brandGradient : null,
                color: _page == i ? null : scheme.outlineVariant,
              ),
            ),
          ),
      ]),
      const SizedBox(height: AppSpacing.md),
      // миниатюры
      SizedBox(
        height: 58,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          shrinkWrap: true,
          itemCount: widget.paths.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) => GestureDetector(
            onTap: () => _go(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: _page == i ? AppColors.brandGradient : null,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Opacity(
                  opacity: _page == i ? 1 : 0.55,
                  child: Image.network(repo.productImageUrl(widget.paths[i]), width: 54, height: 54, fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox(width: 54, height: 54)),
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _img(String url, String? hero) {
    final img = Image.network(
      url,
      fit: BoxFit.cover,
      frameBuilder: (_, child, frame, sync) => sync
          ? child
          : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: const Duration(milliseconds: 400), child: child),
      loadingBuilder: (_, child, p) => p == null ? child : const Center(child: EqualizerLoader()),
      errorBuilder: (_, _, _) => Center(child: ProductThumb(categoryId: widget.categoryId, size: 120)),
    );
    return hero == null ? img : Hero(tag: hero, child: img);
  }

  void _openFull(BuildContext context, int start) {
    final repo = context.appRead.repo;
    Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black87,
      pageBuilder: (_, a, _) => FadeTransition(
        opacity: a,
        child: _FullscreenGallery(
          urls: [for (final p in widget.paths) repo.productImageUrl(p)],
          captions: widget.captions,
          start: start,
        ),
      ),
    ));
  }
}

class _FullscreenGallery extends StatefulWidget {
  const _FullscreenGallery({required this.urls, required this.captions, required this.start});
  final List<String> urls;
  final List<String?> captions;
  final int start;
  @override
  State<_FullscreenGallery> createState() => _FullscreenGalleryState();
}

class _FullscreenGalleryState extends State<_FullscreenGallery> {
  late final _pc = PageController(initialPage: widget.start);
  late int _page = widget.start;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          foregroundColor: Colors.white,
          title: Text(
            '${_page + 1} / ${widget.urls.length}'
            '${_page < widget.captions.length && widget.captions[_page] != null ? ' · ${widget.captions[_page]}' : ''}',
            style: const TextStyle(color: Colors.white),
          ),
        ),
        body: PageView.builder(
          controller: _pc,
          itemCount: widget.urls.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (_, i) => InteractiveViewer(
            minScale: 1,
            maxScale: 4,
            child: Center(child: Image.network(widget.urls[i], fit: BoxFit.contain)),
          ),
        ),
      );
}
