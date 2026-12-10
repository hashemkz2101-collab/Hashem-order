// بوم تعاملی یک بخش: انتخاب، جابه‌جایی، بزرگ‌نمایی
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'asset_library.dart';
import 'design_models.dart';
import 'part_painter.dart';

class PartCanvas extends StatefulWidget {
  const PartCanvas({
    super.key,
    required this.part,
    required this.assets,
    required this.selected,
    required this.onSelect,
    required this.onChanged,
    this.zoom = 1,
  });

  final PartDesign part;
  final AssetLibrary assets;
  final Set<String> selected;
  final void Function(Set<String> ids) onSelect;
  final VoidCallback onChanged;
  final double zoom;

  @override
  State<PartCanvas> createState() => _PartCanvasState();
}

class _PartCanvasState extends State<PartCanvas> {
  final _focus = FocusNode();
  double _scale = 4; // پیکسل در هر سانتی‌متر، در build محاسبه می‌شود
  Offset? _dragStart;
  bool _moved = false;

  PartDesign get part => widget.part;

  PlacedItem? _hit(Offset local) {
    final cmX = local.dx / _scale;
    final cmY = local.dy / _scale;
    for (final item in part.items.reversed) {
      final s = itemSizeCm(item, widget.assets);
      // چرخش معکوس نقطه حول مرکز ابزار
      final a = -item.rotation * math.pi / 180;
      final dx = cmX - item.x, dy = cmY - item.y;
      final rx = dx * math.cos(a) - dy * math.sin(a);
      final ry = dx * math.sin(a) + dy * math.cos(a);
      if (rx.abs() <= s.width / 2 && ry.abs() <= s.height / 2) return item;
    }
    return null;
  }

  void _tapDown(TapDownDetails d) {
    _focus.requestFocus();
    final hit = _hit(d.localPosition);
    final shift = HardwareKeyboard.instance.isShiftPressed || HardwareKeyboard.instance.isControlPressed;
    if (hit == null) {
      if (!shift) widget.onSelect({});
      return;
    }
    final next = Set<String>.of(widget.selected);
    if (shift) {
      next.contains(hit.id) ? next.remove(hit.id) : next.add(hit.id);
    } else if (!next.contains(hit.id)) {
      next
        ..clear()
        ..add(hit.id);
    }
    widget.onSelect(next);
  }

  void _panStart(DragStartDetails d) {
    _focus.requestFocus();
    final hit = _hit(d.localPosition);
    if (hit != null && !widget.selected.contains(hit.id)) widget.onSelect({hit.id});
    _dragStart = hit == null ? null : d.localPosition;
    _moved = false;
  }

  void _panUpdate(DragUpdateDetails d) {
    if (_dragStart == null) return;
    final dx = d.delta.dx / _scale, dy = d.delta.dy / _scale;
    for (final item in part.items.where((e) => widget.selected.contains(e.id))) {
      item.x += dx;
      item.y += dy;
    }
    _moved = true;
    setState(() {});
  }

  void _panEnd(DragEndDetails d) {
    if (_moved) {
      // گرد کردن به یک میلی‌متر
      for (final item in part.items.where((e) => widget.selected.contains(e.id))) {
        item.x = (item.x * 10).roundToDouble() / 10;
        item.y = (item.y * 10).roundToDouble() / 10;
      }
      widget.onChanged();
    }
    _dragStart = null;
  }

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    if (widget.selected.isEmpty) return KeyEventResult.ignored;
    final step = HardwareKeyboard.instance.isShiftPressed ? 1.0 : 0.1;
    double dx = 0, dy = 0;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowLeft) {
      dx = -step;
    } else if (k == LogicalKeyboardKey.arrowRight) {
      dx = step;
    } else if (k == LogicalKeyboardKey.arrowUp) {
      dy = -step;
    } else if (k == LogicalKeyboardKey.arrowDown) {
      dy = step;
    } else if (k == LogicalKeyboardKey.delete || k == LogicalKeyboardKey.backspace) {
      part.items.removeWhere((x) => widget.selected.contains(x.id));
      widget.onSelect({});
      widget.onChanged();
      return KeyEventResult.handled;
    } else {
      return KeyEventResult.ignored;
    }
    for (final item in part.items.where((x) => widget.selected.contains(x.id))) {
      item.x = ((item.x + dx) * 10).roundToDouble() / 10;
      item.y = ((item.y + dy) * 10).roundToDouble() / 10;
    }
    widget.onChanged();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      const pad = 24.0;
      final fit = math.min((box.maxWidth - pad * 2) / part.width, (box.maxHeight - pad * 2) / part.height);
      _scale = math.max(0.5, fit * widget.zoom);
      final size = Size(part.width * _scale, part.height * _scale);
      final canvas = Focus(
        focusNode: _focus,
        onKeyEvent: _key,
        child: GestureDetector(
          onTapDown: _tapDown,
          onPanStart: _panStart,
          onPanUpdate: _panUpdate,
          onPanEnd: _panEnd,
          child: CustomPaint(
            size: size,
            painter: _Painter(part, widget.assets, _scale, widget.selected, part.items.length),
          ),
        ),
      );
      // بوم چپ‌به‌راست است تا محور x مثل خروجی چاپ باشد
      return Directionality(
        textDirection: TextDirection.ltr,
        child: Scrollbar(
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Padding(
                padding: const EdgeInsets.all(pad),
                child: Material(elevation: 2, child: canvas),
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _Painter extends CustomPainter {
  _Painter(this.part, this.assets, this.scale, this.selected, this.count);
  final PartDesign part;
  final AssetLibrary assets;
  final double scale;
  final Set<String> selected;
  final int count;

  @override
  void paint(Canvas canvas, Size size) => paintPart(canvas, part, assets, scale, selected: selected);

  // اشیای بخش در جا تغییر می‌کنند، پس همیشه دوباره رسم می‌شود
  @override
  bool shouldRepaint(covariant _Painter old) => true;
}
