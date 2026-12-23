import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../globals.dart';

/// Form-card + inline searchable dropdown, ported 1:1 from Mobo Billing's
/// "Create Invoice" form (`MoboFormCard` / `MoboInlineDropdown`).

const Color _error = Color(0xFFEF4444);

Color _surface(bool d) => d ? Colors.grey[850]! : Colors.white;
Color _iconColor(bool d) => d ? Colors.white : Colors.grey[700]!;
Color _valueColor(bool d) => d ? Colors.white : const Color(0xFF101010);
Color _secondaryLabel(bool d) => d ? Colors.white70 : const Color(0xFF7F7F7F);
BorderSide _restingBorder(bool d) =>
    d ? BorderSide(color: Colors.grey[700]!) : BorderSide.none;

const List<BoxShadow> _cardShadow = <BoxShadow>[
  BoxShadow(
    color: Color(0x0D000000),
    offset: Offset(0, 6),
    blurRadius: 16,
    spreadRadius: 2,
  ),
];

/// Card that groups a set of form fields under a heading.
class MoboFormCard extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final double? dividerHeight;

  const MoboFormCard({
    required this.title,
    required this.children,
    this.dividerHeight,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: _surface(isDark),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Colors.grey[850]! : Colors.grey[200]!,
          width: 0.5,
        ),
        boxShadow: _cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
          ),
          Divider(
            height: dividerHeight,
            color: isDark ? Colors.grey[700] : Colors.grey.shade200,
            indent: 10,
            endIndent: 10,
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

class MoboDropdownOptionTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? leading;
  final bool isSelected;
  final VoidCallback onTap;

  const MoboDropdownOptionTile({
    required this.title,
    required this.onTap,
    this.subtitle,
    this.leading,
    this.isSelected = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      child: Container(
        color: isSelected
            ? AppStyle.primaryColor.withOpacity(0.06)
            : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: isSelected
                          ? AppStyle.primaryColor
                          : _valueColor(isDark),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: _secondaryLabel(isDark),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 8),
              Icon(Icons.check, size: 18, color: AppStyle.primaryColor),
            ],
          ],
        ),
      ),
    );
  }
}

/// Searchable selector whose result list expands inline beneath the field
/// rather than in an overlay or a bottom sheet.
class MoboInlineDropdown<T> extends StatefulWidget {
  final String label;
  final String hintText;
  final bool isRequired;
  final IconData? leadingIcon;
  final String? selectedLabel;
  final List<T> items;
  final String Function(T item) titleBuilder;
  final String? Function(T item)? subtitleBuilder;
  final Widget Function(T item)? leadingBuilder;
  final bool Function(T item)? isItemSelected;
  final ValueChanged<T> onItemTap;
  final VoidCallback? onClear;
  final ValueChanged<bool>? onOpenChanged;
  final String emptyText;
  final bool enabled;

  const MoboInlineDropdown({
    required this.label,
    required this.hintText,
    required this.titleBuilder,
    required this.onItemTap,
    this.items = const [],
    this.selectedLabel,
    this.subtitleBuilder,
    this.leadingBuilder,
    this.isItemSelected,
    this.onClear,
    this.onOpenChanged,
    this.leadingIcon,
    this.isRequired = false,
    this.emptyText = 'No records found',
    this.enabled = true,
    super.key,
  });

  @override
  State<MoboInlineDropdown<T>> createState() => _MoboInlineDropdownState<T>();
}

class _MoboInlineDropdownState<T> extends State<MoboInlineDropdown<T>>
    with WidgetsBindingObserver {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  bool _isOpen = false;
  List<T> _results = const [];
  bool _revealScheduled = false;

  @override
  void initState() {
    super.initState();
    _controller.text = widget.selectedLabel ?? '';
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant MoboInlineDropdown<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isOpen && widget.selectedLabel != oldWidget.selectedLabel) {
      _controller.text = widget.selectedLabel ?? '';
    }
  }

  @override
  void dispose() {
    final onOpenChanged = widget.onOpenChanged;
    if (_isOpen && onOpenChanged != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onOpenChanged(false));
    }
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    if (_isOpen) _revealPanel(animate: false);
  }

  void _open() {
    if (!widget.enabled || _isOpen) return;
    setState(() {
      _isOpen = true;
      _controller.clear();
      _results = widget.items;
    });
    widget.onOpenChanged?.call(true);
    _showKeyboard();
    _revealPanel();
  }

  void _revealPanel({bool animate = true}) {
    if (_revealScheduled) return;
    _revealScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealScheduled = false;
      if (!mounted || !_isOpen) return;
      final box = context.findRenderObject() as RenderBox?;
      final position = Scrollable.maybeOf(context)?.position;
      if (box == null ||
          !box.hasSize ||
          position == null ||
          !position.hasViewportDimension) {
        return;
      }
      final fits = box.size.height <= position.viewportDimension;
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: fits
            ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
            : ScrollPositionAlignmentPolicy.explicit,
        duration: animate ? const Duration(milliseconds: 250) : Duration.zero,
        curve: Curves.easeInOut,
      );
    });
  }

  void _showKeyboard() {
    if (_focusNode.hasFocus) {
      SystemChannels.textInput.invokeMethod<void>('TextInput.show');
    } else {
      _focusNode.requestFocus();
    }
  }

  void _close() {
    if (!_isOpen) return;
    setState(() {
      _isOpen = false;
      _controller.text = widget.selectedLabel ?? '';
    });
    _focusNode.unfocus();
    widget.onOpenChanged?.call(false);
  }

  void _onChanged(String query) {
    if (!_isOpen) return;
    final needle = query.trim().toLowerCase();
    setState(() {
      _results = needle.isEmpty
          ? widget.items
          : widget.items
                .where(
                  (item) =>
                      widget.titleBuilder(item).toLowerCase().contains(needle),
                )
                .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasSelection = (widget.selectedLabel ?? '').isNotEmpty;
    final fill = isDark ? Colors.grey[850]! : const Color(0xFFF2F4F6);
    OutlineInputBorder border(BorderSide side) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: side,
    );

    return TapRegion(
      onTapOutside: (_) => _close(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              text: widget.label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: _secondaryLabel(isDark),
              ),
              children: [
                if (widget.isRequired)
                  const TextSpan(
                    text: ' *',
                    style: TextStyle(
                      color: _error,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _controller,
            focusNode: _focusNode,
            enabled: widget.enabled,
            onTap: _open,
            onTapAlwaysCalled: true,
            onChanged: _onChanged,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: _valueColor(isDark),
            ),
            decoration: InputDecoration(
              hintText: widget.hintText,
              hintStyle: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w400,
                color: isDark ? Colors.white54 : Colors.grey[600],
              ),
              prefixIcon: widget.leadingIcon == null
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: HugeIcon(
                        icon: widget.leadingIcon!,
                        color: _iconColor(isDark),
                        size: 22,
                      ),
                    ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 34,
                minHeight: 22,
              ),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasSelection && widget.onClear != null)
                    GestureDetector(
                      onTap: () {
                        _close();
                        _controller.clear();
                        _focusNode.unfocus();
                        widget.onClear!();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Icon(
                          Icons.close,
                          size: 18,
                          color: _iconColor(isDark),
                        ),
                      ),
                    ),
                  GestureDetector(
                    onTap: _isOpen ? _close : _open,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: HugeIcon(
                        icon: _isOpen
                            ? HugeIcons.strokeRoundedArrowUp01
                            : HugeIcons.strokeRoundedArrowDown01,
                        color: _iconColor(isDark),
                        size: 22,
                      ),
                    ),
                  ),
                ],
              ),
              suffixIconConstraints: const BoxConstraints(
                minWidth: 44,
                minHeight: 44,
              ),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 14,
                horizontal: 12,
              ),
              filled: true,
              fillColor: fill,
              border: border(_restingBorder(isDark)),
              enabledBorder: border(_restingBorder(isDark)),
              disabledBorder: border(_restingBorder(isDark)),
              focusedBorder: border(
                BorderSide(color: AppStyle.primaryColor, width: 2),
              ),
            ),
          ),
          if (_isOpen)
            Container(
              margin: const EdgeInsets.only(top: 6),
              constraints: const BoxConstraints(maxHeight: 240),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: _surface(isDark),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark ? Colors.grey[700]! : Colors.grey[200]!,
                ),
                boxShadow: _cardShadow,
              ),
              child: _results.isEmpty
                  ? SizedBox(
                      height: 72,
                      child: Center(
                        child: Text(
                          widget.emptyText,
                          style: TextStyle(
                            fontSize: 14,
                            color: _secondaryLabel(isDark),
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      itemCount: _results.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 5),
                      itemBuilder: (context, index) {
                        final item = _results[index];
                        return MoboDropdownOptionTile(
                          title: widget.titleBuilder(item),
                          subtitle: widget.subtitleBuilder?.call(item),
                          leading: widget.leadingBuilder?.call(item),
                          isSelected:
                              widget.isItemSelected?.call(item) ?? false,
                          onTap: () {
                            widget.onItemTap(item);
                            _close();
                          },
                        );
                      },
                    ),
            ),
        ],
      ),
    );
  }
}
