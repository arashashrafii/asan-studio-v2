import 'package:flutter/material.dart';

/// Adds local records in groups of ten while keeping filtering/sorting upstream.
class PagedLocalList<T> extends StatefulWidget {
  final List<T> items;
  final Widget Function(BuildContext, T) itemBuilder;
  final Widget Function()? emptyBuilder;
  const PagedLocalList({super.key, required this.items, required this.itemBuilder, this.emptyBuilder});

  @override
  State<PagedLocalList<T>> createState() => _PagedLocalListState<T>();
}

class _PagedLocalListState<T> extends State<PagedLocalList<T>> {
  final ScrollController _scroll = ScrollController();
  int _shown = 10;
  bool _loading = false;
  List<T>? _previousItems;
  final List<T> _rendered = [];

  @override
  void didUpdateWidget(covariant PagedLocalList<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.items, widget.items)) { _shown = 10; _rendered.clear(); _rendered.addAll(widget.items.take(10)); _previousItems = widget.items; }
  }

  void _maybeLoad() {
    if (_loading || _shown >= widget.items.length || !_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 180) {
      setState(() { _loading = true; final next = (_shown + 10).clamp(0, widget.items.length); _rendered.addAll(widget.items.skip(_shown).take(next - _shown)); _shown = next; });
      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) setState(() => _loading = false); });
    }
  }

  void _appendNext() {
    if (_loading || _shown >= widget.items.length) return;
    setState(() { _loading = true; final next = (_shown + 10).clamp(0, widget.items.length); _rendered.addAll(widget.items.skip(_shown).take(next - _shown)); _shown = next; });
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) setState(() => _loading = false); });
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis == Axis.vertical && notification.metrics.extentAfter < 180 && _shown < widget.items.length && !_loading) {
      _appendNext();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (!identical(_previousItems, widget.items)) { _previousItems = widget.items; _rendered..clear()..addAll(widget.items.take(10)); _shown = _rendered.length; }
    if (widget.items.isEmpty) return widget.emptyBuilder?.call() ?? const SizedBox.shrink();
    final list = ListView.builder(controller: _scroll, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: _rendered.length, itemBuilder: (context, index) => widget.itemBuilder(context, _rendered[index]));
    return NotificationListener<ScrollNotification>(onNotification: _onScroll, child: Column(children: [list, if (_shown < widget.items.length) Align(alignment: AlignmentDirectional.centerEnd, child: TextButton(onPressed: _appendNext, child: const Text('نمایش ۱۰ مورد دیگر')))]));
  }

  @override
  void dispose() { _scroll.dispose(); super.dispose(); }
}
