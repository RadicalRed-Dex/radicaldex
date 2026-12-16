import 'package:radicaldex/models/game_mode.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_caps.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/widgets/area_tile.dart';

/// Chapter typography matches the encounter category headings in Area.
class AreaChapterHeader extends StatelessWidget {
  /// Creates the header of [chapter].
  const AreaChapterHeader({
    required this.caps,
    required this.chapter,
    required this.mode,
    super.key,
  });

  /// The level caps of the catalog.
  final List<DexCaps> caps;

  /// The chapter shown.
  final AreaChapter chapter;

  /// The game mode, which chooses between the normal and Hardcore caps.
  final GameMode mode;

  int _level(AreaChapterCap cap) {
    final stage = caps.singleWhere((s) => s.id == cap.stageId);
    return mode.isHardcore ? stage.hardcoreCap : stage.normalCap;
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 28, 16, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          chapter.cap.title,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: areaTextColor(context),
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Level cap: Lv. ${_level(chapter.cap)}',
          textAlign: TextAlign.center,
          style: TextStyle(color: areaMutedTextColor(context), fontSize: 12),
        ),
        for (final cap in chapter.additionalCaps) ...[
          const SizedBox(height: 4),
          Text(
            '${cap.title} · Lv. ${_level(cap)}',
            textAlign: TextAlign.center,
            style: TextStyle(color: areaMutedTextColor(context), fontSize: 12),
          ),
        ],
      ],
    ),
  );
}
