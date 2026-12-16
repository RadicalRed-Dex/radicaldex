import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/widgets/measure_size.dart';
import 'package:radicaldex/widgets/theme.dart';

/// Draggable bottom sheet with a title header, used by every detail sheet of
/// the app.
class CustomModal extends StatefulWidget {
  /// Creates a sheet with a single scrollable [child].
  const CustomModal({
    required Widget this.child,
    required this.title,
    this.subtitle,
    this.leading,
    this.less = false,
    this.contentKey,
    this.contentAnchorIndex,
    super.key,
  }) : slivers = null;

  /// Same sheet and header, with lazy scrollable content for Pokemon lists.
  const CustomModal.slivers({
    required List<Widget> this.slivers,
    required this.title,
    this.subtitle,
    this.leading,
    this.less = false,
    this.contentKey,
    this.contentAnchorIndex,
    super.key,
  }) : child = null;

  /// Content of the sheet, for the default constructor.
  final Widget? child;

  /// Lazy content of the sheet, for [CustomModal.slivers].
  final List<Widget>? slivers;

  /// Title of the sheet.
  final String title;

  /// Text shown under the title.
  final String? subtitle;

  /// Widget shown before the title, such as a sprite.
  final Widget? leading;

  /// Whether to use the smaller header (18 instead of 24 pixels).
  final bool less;

  /// Changes when the sheet switches to a different section of content.
  final Object? contentKey;

  /// Optional pinned section in [slivers] to preserve when switching tabs.
  final int? contentAnchorIndex;

  @override
  State<CustomModal> createState() => _CustomModalState();
}

class _CustomModalState extends State<CustomModal> {
  final controller = DraggableScrollableController();
  double _maxSize = 1;
  double _availableHeight = 1;
  ScrollController? _bodyController;
  int _contentRevision = 0;
  bool _resetContent = false;
  double _headerHeight = 0;
  double _contentAnchorOffset = 0;
  double _contentAnchorExtent = 0;
  double? _preservedScrollOffset;
  double? _preservedSheetSize;
  double? _targetSheetSize;
  double? _pendingMeasuredSize;
  Duration? _pendingMeasuredFrame;
  Duration? _lastAppliedFrame;

  @override
  void didUpdateWidget(covariant CustomModal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.contentKey != widget.contentKey) {
      final body = _bodyController;
      final preserve =
          widget.contentAnchorIndex != null && controller.isAttached;
      _preservedSheetSize = preserve ? controller.size : null;
      // Preserve the current height before the selector is pinned as well.
      // Only a content-limited short sheet should grow back to the opening stop.
      _targetSheetSize = _preservedSheetSize;
      if (preserve &&
          _maxSize < 0.6 &&
          (_preservedSheetSize! - _maxSize).abs() < 0.001) {
        _targetSheetSize = 0.6;
      }
      _preservedScrollOffset = preserve && body != null && body.hasClients
          ? max(0.0, min(body.offset, _contentAnchorOffset))
          : null;
      if (widget.contentAnchorIndex == null) _contentAnchorExtent = 0;
      _pendingMeasuredSize = null;
      _pendingMeasuredFrame = null;
      _contentRevision++;
      _resetContent = true;
    }
  }

  bool _validMeasurement(double extent, double availableHeight) =>
      extent.isFinite &&
      availableHeight.isFinite &&
      extent > 0 &&
      availableHeight > 0 &&
      extent + 0.5 >= max(_headerHeight, _contentAnchorExtent);

  void _setMaxSize(
    double extent,
    double availableHeight,
    int revision,
    Duration frame,
  ) {
    if (!mounted ||
        revision != _contentRevision ||
        (_lastAppliedFrame != null &&
            frame.compareTo(_lastAppliedFrame!) < 0) ||
        (availableHeight - _availableHeight).abs() > 0.5 ||
        !_validMeasurement(extent, availableHeight)) {
      return;
    }
    final size = min(
      1.0,
      max(extent / availableHeight, _preservedSheetSize ?? 0.0),
    );
    final reset = _resetContent;
    if (reset) {
      // A replaced lazy sliver can report a provisional extent. Keep the old
      // sheet size until two different frames agree on the new valid bounds.
      if (_pendingMeasuredSize == null ||
          (size - _pendingMeasuredSize!).abs() >= 0.001) {
        _pendingMeasuredSize = size;
        _pendingMeasuredFrame = frame;
        setState(() {});
        return;
      }
      if (_pendingMeasuredFrame == frame) return;
    }
    if ((size - _maxSize).abs() < 0.001 && !reset) return;
    final target = min(_targetSheetSize ?? 0.6, size);
    setState(() {
      _maxSize = size;
      if (reset && _preservedSheetSize != null) {
        _preservedSheetSize = max(_preservedSheetSize!, target);
      }
      _lastAppliedFrame = frame;
      _resetContent = false;
      _pendingMeasuredSize = null;
      _pendingMeasuredFrame = null;
    });
    if (reset) {
      // Wait for the new min/max bounds to reach the sheet before resizing it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            revision != _contentRevision ||
            !controller.isAttached) {
          return;
        }
        final body = _bodyController;
        if (body != null && body.hasClients) {
          final offset = (_preservedScrollOffset ?? 0.0)
              .clamp(
                body.position.minScrollExtent,
                body.position.maxScrollExtent,
              )
              .toDouble();
          if ((offset - body.offset).abs() > 0.5) body.jumpTo(offset);
        }
        // Avoid a no-op jump: it also resets the sheet's drag/snap state.
        if ((target - controller.size).abs() >= 0.001) {
          unawaited(
            controller.animateTo(
              target,
              duration: const Duration(milliseconds: 100),
              curve: Curves.easeOut,
            ),
          );
        }
      });
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _availableHeight = constraints.maxHeight;
        return DraggableScrollableSheet(
          controller: controller,
          // No snapping: a fling that opens the sheet keeps its momentum and
          // scrolls the content, and a swipe down from the top of the content
          // closes the sheet without stopping halfway.
          minChildSize: min(_maxSize, 0.5),
          initialChildSize: min(_maxSize, 0.6),
          maxChildSize: _maxSize,
          expand: false,
          builder: (_, c) {
            _bodyController = c;
            return ScrollConfiguration(
              behavior: ScrollConfiguration.of(context)
                  .copyWith(overscroll: false),
              child: ClipRRect(
                borderRadius: widget.less
                    ? BorderRadius.zero
                    : const BorderRadius.vertical(top: Radius.circular(24)),
                child: CustomScrollView(
                  physics: const ClampingScrollPhysics(),
                  controller: c,
                  slivers: [
                    PinnedHeaderSliver(
                      child: ColoredBox(
                        color:
                            Theme.of(context)
                                .bottomSheetTheme
                                .backgroundColor ??
                            Theme.of(context).colorScheme.surface,
                        child: MeasureSize(
                          onChange: (size) {
                            if (mounted &&
                                (size.height - _headerHeight).abs() > 0.001) {
                              setState(() => _headerHeight = size.height);
                            }
                          },
                          child: _buildHeader(),
                        ),
                      ),
                    ),
                    if (widget.slivers != null)
                      for (var i = 0; i < widget.slivers!.length; i++) ...[
                        if (i == widget.contentAnchorIndex)
                          SliverLayoutBuilder(
                            builder: (context, constraints) {
                              if (constraints.precedingScrollExtent > 0) {
                                _contentAnchorExtent =
                                    constraints.precedingScrollExtent;
                              }
                              _contentAnchorOffset = max(
                                0.0,
                                constraints.precedingScrollExtent -
                                    _headerHeight,
                              );
                              return const SliverToBoxAdapter(
                                child: SizedBox.shrink(),
                              );
                            },
                          ),
                        widget.slivers![i],
                      ]
                    else
                      SliverToBoxAdapter(child: widget.child!),
                    SliverLayoutBuilder(
                      key: ValueKey((
                        'modal-content-measurement',
                        _contentRevision,
                      )),
                      builder: (context, constraints) {
                        // A long list estimates its extent without eagerly
                        // building every tile; short lists have an exact size.
                        final extent = constraints.precedingScrollExtent;
                        final height = _availableHeight;
                        final valid = _validMeasurement(extent, height);
                        final measured = valid
                            ? min(
                                1.0,
                                max(
                                  extent / height,
                                  _preservedSheetSize ?? 0.0,
                                ),
                              )
                            : _maxSize;
                        if (valid &&
                            (_resetContent ||
                                (measured - _maxSize).abs() >= 0.001)) {
                          final revision = _contentRevision;
                          final frame =
                              WidgetsBinding.instance.currentFrameTimeStamp;
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            _setMaxSize(extent, height, revision, frame);
                          });
                        }
                        // Keep the same visible content at the opening height,
                        // and keep pinned buttons below the title when expanded.
                        final spacer = _preservedScrollOffset == null
                            ? 0.0
                            : max(
                                0.0,
                                _preservedScrollOffset! +
                                    constraints.viewportMainAxisExtent -
                                    constraints.precedingScrollExtent,
                              );
                        return SliverToBoxAdapter(
                          child: SizedBox(height: spacer),
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: widget.less
          ? null
          : BoxDecoration(
              color: CustomThemeData.blackColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              children: [
                Text(
                  widget.title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: CustomThemeData.whiteColor,
                    fontSize: widget.less ? 18 : 24,
                  ),
                ),
                if (widget.subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      widget.subtitle!,
                      style: TextStyle(
                        color: CustomThemeData.whiteColor,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (widget.leading != null) widget.leading!,
        ],
      ),
    );
  }
}
