import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/index.dart';

/// A button that must be held down to count: a ring fills while the finger
/// stays, and letting go early starts over. Making a promise (a plan, a
/// goal) should take a moment, not a tap.
class HoldToCommitButton extends StatefulWidget {
  const HoldToCommitButton({
    super.key,
    required this.onCommitted,
    this.label,
    this.hold = const Duration(milliseconds: 1400),
    this.enabled = true,
  });

  final VoidCallback onCommitted;

  /// Text under the button; the default asks to hold.
  final String? label;
  final Duration hold;
  final bool enabled;

  @override
  State<HoldToCommitButton> createState() => _HoldToCommitButtonState();
}

class _HoldToCommitButtonState extends State<HoldToCommitButton> with SingleTickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(vsync: this, duration: widget.hold)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _done();
    });
  var _committed = false;

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  void _done() {
    if (_committed) return;
    _committed = true;
    HapticFeedback.heavyImpact();
    widget.onCommitted();
  }

  void _down() {
    if (!widget.enabled || _committed) return;
    HapticFeedback.selectionClick();
    _progress.forward();
  }

  void _up() {
    if (_committed) return;
    // Letting go before the end drains the ring.
    _progress.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = widget.enabled ? colorScheme.primary : colorScheme.pageNumber;
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.label ?? tr('اضغط باستمرار للتعاهد', 'Press and hold to commit'),
      // A screen reader cannot hold: it commits at once.
      onTap: widget.enabled ? _done : null,
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Listener(
              onPointerDown: (_) => _down(),
              onPointerUp: (_) => _up(),
              onPointerCancel: (_) => _up(),
              child: AnimatedBuilder(
                animation: _progress,
                builder: (context, _) => SizedBox(
                  width: 132,
                  height: 132,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 96 + 16 * _progress.value,
                        height: 96 + 16 * _progress.value,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color.withValues(alpha: 0.12 + 0.28 * _progress.value),
                          boxShadow: [
                            if (widget.enabled)
                              BoxShadow(color: color.withValues(alpha: 0.45 * _progress.value), blurRadius: 30),
                          ],
                        ),
                        child: Icon(Icons.fingerprint_rounded, size: 56, color: color),
                      ),
                      SizedBox(
                        width: 124,
                        height: 124,
                        child: CircularProgressIndicator(
                          value: _progress.value,
                          strokeWidth: 5,
                          strokeCap: StrokeCap.round,
                          color: colorScheme.gold,
                          backgroundColor: colorScheme.div.withValues(alpha: 0.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.label ?? tr('اضغط باستمرار للتعاهد', 'Press and hold to commit'),
              style: TextStyle(color: colorScheme.pageNumber),
            ),
          ],
        ),
      ),
    );
  }
}
