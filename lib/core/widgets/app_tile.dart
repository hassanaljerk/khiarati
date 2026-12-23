import 'package:flutter/material.dart';

import '../../ui/motion/motion_tokens.dart';

/// The full coloured subject/kind tile from the v2 design reference: an icon,
/// a bold title, an information line and a large faded background icon.
class AppTile extends StatefulWidget {
  const AppTile({
    super.key,
    required this.icon,
    required this.title,
    required this.info,
    required this.color,
    this.onTap,
    this.minHeight = 120,
    this.borderRadius = 22,
  });

  final IconData icon;
  final String title;
  final String info;
  final Color color;
  final VoidCallback? onTap;
  final double minHeight;
  final double borderRadius;

  @override
  State<AppTile> createState() => _AppTileState();
}

class _AppTileState extends State<AppTile> {
  bool _down = false;

  void _setDown(bool value) {
    if (_down == value) return;
    setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.onTap != null;
    final bool animate = motionEnabled(context);
    return Semantics(
      button: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: enabled ? (_) => _setDown(true) : null,
        onTapUp: enabled ? (_) => _setDown(false) : null,
        onTapCancel: enabled ? () => _setDown(false) : null,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: animate ? MotionDurations.fast : Duration.zero,
          curve: MotionCurves.entry,
          child: Container(
            constraints: BoxConstraints(minHeight: widget.minHeight),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: widget.color,
              borderRadius: BorderRadius.circular(widget.borderRadius),
            ),
            child: Stack(
              children: <Widget>[
                PositionedDirectional(
                  end: -14,
                  bottom: -14,
                  child: Icon(
                    widget.icon,
                    size: 90,
                    color: Colors.white24,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(widget.icon, color: Colors.white, size: 28),
                      const SizedBox(height: 12),
                      Text(
                        widget.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          height: 1.4,
                        ),
                      ),
                      if (widget.info.isNotEmpty)
                        Text(
                          widget.info,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
