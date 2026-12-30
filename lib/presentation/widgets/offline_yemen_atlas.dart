import 'package:flutter/material.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_typography.dart';
import '../../domain/entities/historical_site.dart';

/// 100% Offline Schematic Archaeological Atlas of Yemen & Socotra.
/// Renders WGS84 graticule meridians, a clean stylized Yemen/Socotra shoreline,
/// and interactive pins placed strictly from documented SQLite lat/lng values.
/// Zero remote tiles, zero internet calls, zero network error states.
class OfflineYemenAtlas extends StatefulWidget {
  const OfflineYemenAtlas({
    super.key,
    required this.sites,
    required this.locale,
    this.selectedSite,
    this.onSiteSelected,
    this.height = 310,
    this.interactive = true,
    this.focusSite,
  });

  final List<HistoricalSite> sites;
  final String locale;
  final HistoricalSite? selectedSite;
  final ValueChanged<HistoricalSite>? onSiteSelected;
  final double height;
  final bool interactive;
  final HistoricalSite? focusSite;

  @override
  State<OfflineYemenAtlas> createState() => _OfflineYemenAtlasState();
}

class _OfflineYemenAtlasState extends State<OfflineYemenAtlas> {
  // Geographic viewport covering Yemen mainland + Socotra archipelago
  static const double _minLon = 42.1;
  static const double _maxLon = 54.9;
  static const double _minLat = 12.0;
  static const double _maxLat = 19.3;

  static Offset _project(double lat, double lon, Size size) {
    final x = ((lon - _minLon) / (_maxLon - _minLon)) * size.width;
    final y = ((_maxLat - lat) / (_maxLat - _minLat)) * size.height;
    return Offset(x, y);
  }

  @override
  Widget build(BuildContext context) {
    final yemenSites = widget.sites
        .where((s) => s.hasCoordinates && !s.isOutsideYemen)
        .toList();
    final externalSites = widget.sites
        .where((s) => s.hasCoordinates && s.isOutsideYemen)
        .toList();

    Widget mapCanvas = LayoutBuilder(
      builder: (ctx, constraints) {
        final size = Size(constraints.maxWidth, widget.height);
        return SizedBox(
          width: size.width,
          height: size.height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _YemenAtlasPainter(
                    project: (lat, lon) => _project(lat, lon, size),
                    minLon: _minLon,
                    maxLon: _maxLon,
                    minLat: _minLat,
                    maxLat: _maxLat,
                    isEn: widget.locale == 'en',
                  ),
                ),
              ),
              ...yemenSites.map((site) {
                final pos = _project(site.latitude!, site.longitude!, size);
                final isSelected = widget.selectedSite?.id == site.id ||
                    widget.focusSite?.id == site.id;
                final dotColor = site.civilizations.isNotEmpty
                    ? MusnadColors.fromHex(site.civilizations.first.accentColor)
                    : MusnadColors.sabaeanRed;

                return Positioned(
                  left: pos.dx - 18,
                  top: pos.dy - 18,
                  child: GestureDetector(
                    onTap: widget.onSiteSelected == null
                        ? null
                        : () => widget.onSiteSelected!(site),
                    child: Tooltip(
                      message: site.localizedName(widget.locale),
                      child: SizedBox(
                        width: 36,
                        height: 36,
                        child: Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: isSelected ? 20 : 13,
                            height: isSelected ? 20 : 13,
                            decoration: BoxDecoration(
                              color: dotColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: MusnadColors.ivory,
                                width: isSelected ? 2.5 : 1.8,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: isSelected ? 0.35 : 0.22,
                                  ),
                                  blurRadius: isSelected ? 8 : 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );

    if (widget.interactive) {
      mapCanvas = InteractiveViewer(
        minScale: 1.0,
        maxScale: 3.2,
        child: mapCanvas,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: widget.height,
          decoration: BoxDecoration(
            color: const Color(0xFFE5DFD2),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: MusnadColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned.fill(child: mapCanvas),
              PositionedDirectional(
                top: 10,
                start: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: MusnadColors.obsidian.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    widget.locale == 'en'
                        ? 'Offline WGS84 Atlas · Yemen'
                        : 'أطلس محلي دون إنترنت · اليمن',
                    style: TextStyle(
                      fontFamily: MusnadTypography.uiFamily(widget.locale),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: MusnadColors.ivory,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (externalSites.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: MusnadColors.surface,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: MusnadColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.museum_outlined,
                  size: 16,
                  color: MusnadColors.info,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.locale == 'en'
                        ? 'Outside Yemen: ${externalSites.map((s) => s.localizedName(widget.locale)).join(', ')}'
                        : 'خارج نطاق الخريطة (مجموعات دولية): ${externalSites.map((s) => s.localizedName(widget.locale)).join('، ')}',
                    style: MusnadTypography.caption(widget.locale, size: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _YemenAtlasPainter extends CustomPainter {
  _YemenAtlasPainter({
    required this.project,
    required this.minLon,
    required this.maxLon,
    required this.minLat,
    required this.maxLat,
    required this.isEn,
  });

  final Offset Function(double lat, double lon) project;
  final double minLon;
  final double maxLon;
  final double minLat;
  final double maxLat;
  final bool isEn;

  // Approximate schematic polygon for Yemen mainland (WGS84 lon, lat)
  static const List<List<double>> _mainland = [
    [42.85, 16.40],
    [43.45, 17.42],
    [44.45, 17.36],
    [45.55, 17.35],
    [47.00, 17.28],
    [48.55, 18.25],
    [52.00, 19.00],
    [52.82, 17.50],
    [53.05, 16.65],
    [52.20, 16.18],
    [51.20, 15.60],
    [50.45, 15.10],
    [49.15, 14.52],
    [48.20, 14.05],
    [47.35, 13.70],
    [46.30, 13.40],
    [45.35, 13.05],
    [45.00, 12.78],
    [44.20, 12.66],
    [43.45, 12.70],
    [43.25, 13.30],
    [43.10, 14.35],
    [42.90, 15.30],
  ];

  // Approximate schematic polygon for Socotra Island
  static const List<List<double>> _socotra = [
    [53.30, 12.56],
    [53.75, 12.68],
    [54.25, 12.60],
    [54.52, 12.52],
    [54.15, 12.35],
    [53.55, 12.36],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // Sea wash
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFDDE3E1),
    );

    // Subtle WGS84 graticule
    final gridPaint = Paint()
      ..color = MusnadColors.info.withValues(alpha: 0.14)
      ..strokeWidth = 0.8;
    for (var lon = 43.0; lon <= 54.0; lon += 2.0) {
      final a = project(minLat, lon);
      final b = project(maxLat, lon);
      canvas.drawLine(a, b, gridPaint);
      _drawLabel(
        canvas,
        '${lon.toInt()}°E',
        Offset(a.dx + 3, size.height - 15),
        MusnadColors.info.withValues(alpha: 0.55),
        9.5,
      );
    }
    for (var lat = 13.0; lat <= 19.0; lat += 2.0) {
      final a = project(lat, minLon);
      final b = project(lat, maxLon);
      canvas.drawLine(a, b, gridPaint);
      _drawLabel(
        canvas,
        '${lat.toInt()}°N',
        Offset(size.width - 30, a.dy - 12),
        MusnadColors.info.withValues(alpha: 0.55),
        9.5,
      );
    }

    // Draw mainland
    final mainPath = _buildPath(_mainland);
    canvas.drawPath(
      mainPath,
      Paint()..color = MusnadColors.ivory,
    );
    canvas.drawPath(
      mainPath,
      Paint()
        ..color = MusnadColors.antiqueGold.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Draw Socotra
    final socPath = _buildPath(_socotra);
    canvas.drawPath(socPath, Paint()..color = MusnadColors.ivory);
    canvas.drawPath(
      socPath,
      Paint()
        ..color = MusnadColors.antiqueGold.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );

    // Sea & regional subtle cartographic labels
    _drawLabel(
      canvas,
      isEn ? 'Red Sea' : 'البحر الأحمر',
      project(14.8, 42.22),
      MusnadColors.info.withValues(alpha: 0.65),
      9.5,
    );
    _drawLabel(
      canvas,
      isEn ? 'Gulf of Aden' : 'خليج عدن',
      project(12.6, 47.0),
      MusnadColors.info.withValues(alpha: 0.65),
      10,
    );
    _drawLabel(
      canvas,
      isEn ? 'Arabian Sea' : 'بحر العرب',
      project(14.1, 51.8),
      MusnadColors.info.withValues(alpha: 0.65),
      10,
    );
    _drawLabel(
      canvas,
      isEn ? 'Socotra' : 'سقطرى',
      project(12.95, 53.55),
      MusnadColors.charcoal.withValues(alpha: 0.68),
      9.5,
    );
  }

  Path _buildPath(List<List<double>> coords) {
    final path = Path();
    for (var i = 0; i < coords.length; i++) {
      final p = project(coords[i][1], coords[i][0]);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    return path;
  }

  void _drawLabel(
    Canvas canvas,
    String text,
    Offset offset,
    Color color,
    double size,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          color: color,
          fontWeight: FontWeight.w500,
        ),
      ),
      textDirection: isEn ? TextDirection.ltr : TextDirection.rtl,
    )..layout();
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _YemenAtlasPainter oldDelegate) =>
      oldDelegate.isEn != isEn;
}
