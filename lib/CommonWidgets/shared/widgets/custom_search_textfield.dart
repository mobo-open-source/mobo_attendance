import 'package:flutter/material.dart';

import '../../globals.dart';

/// Reusable search bar with an attached filter button.
///
/// Renders a rounded, elevated search field (with a clear button once text
/// is entered) alongside a separate square filter-icon button when
/// [onFilterTap] is provided. If no [controller] is supplied, the widget
/// manages its own internally so text is preserved across parent rebuilds.
class CustomSearchTextField extends StatefulWidget {
  final TextEditingController? controller;
  final String? hintText;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onFilterTap;
  final String? filterTooltip;

  /// Externally owned query (e.g. from a bloc). When provided, the field
  /// shows this text initially and follows later changes to it.
  final String? text;

  const CustomSearchTextField({
    super.key,
    this.controller,
    this.hintText,
    this.onChanged,
    this.onFilterTap,
    this.filterTooltip,
    this.text,
  });

  @override
  State<CustomSearchTextField> createState() => _CustomSearchTextFieldState();
}

class _CustomSearchTextFieldState extends State<CustomSearchTextField> {
  late final TextEditingController _controller;
  bool _ownsController = false;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _controller = widget.controller!;
    } else {
      _controller = TextEditingController();
      _ownsController = true;
    }
    if (widget.text != null && _controller.text != widget.text) {
      _controller.text = widget.text!;
    }
    _controller.addListener(_onControllerChange);
    _focusNode.addListener(_onControllerChange);
  }

  @override
  void didUpdateWidget(covariant CustomSearchTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final text = widget.text;
    if (text != null && text != oldWidget.text && _controller.text != text) {
      _controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  void _onControllerChange() => setState(() {});

  @override
  void dispose() {
    _controller.removeListener(_onControllerChange);
    _focusNode.dispose();
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasText = _controller.text.isNotEmpty;
    final hasFilter = widget.onFilterTap != null;

    // Mirrors mobo_rental's MoboSearchFilterBar tokens.
    final surface = isDark ? Colors.grey[850]! : Colors.white;
    const shadow = [
      BoxShadow(
        color: Color(0x0A000000),
        offset: Offset(3, 11),
        blurRadius: 8.5,
        spreadRadius: -3,
      ),
    ];
    final radius = BorderRadius.circular(12);
    final hintColor = isDark ? Colors.grey[400]! : Colors.grey[600]!;

    return Row(
      children: [
        Expanded(
          // Layout mirrors the events app's MoboSearchField: the shadow sits
          // on an outer unclipped box, the fill + focus ring on a bare
          // DecoratedBox, and the icon and input are laid out by a Row so they
          // share one centre line. The hint is a normal InputDecoration hint,
          // so it stays visible while the field is focused and empty.
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              boxShadow: shadow,
            ),
            child: SizedBox(
              height: 48,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _focusNode.hasFocus
                        ? AppStyle.primaryColor
                        : (isDark ? Colors.grey[700]! : Colors.transparent),
                    width: _focusNode.hasFocus ? 2 : 1,
                  ),
                ),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _focusNode.requestFocus,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const SizedBox(width: 14),
                      Icon(Icons.search, size: 22, color: hintColor),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          focusNode: _focusNode,
                          onChanged: widget.onChanged,
                          onTapOutside: (_) => FocusScope.of(context).unfocus(),
                          textInputAction: TextInputAction.search,
                          cursorColor: AppStyle.primaryColor,
                          style: TextStyle(
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF1E1E1E),
                            fontWeight: FontWeight.w400,
                            fontSize: 15,
                            letterSpacing: 0,
                          ),
                          decoration: InputDecoration(
                            hintText: widget.hintText ?? 'Search',
                            hintStyle: TextStyle(
                              color: hintColor,
                              fontWeight: FontWeight.w400,
                              fontSize: 15,
                              letterSpacing: 0,
                            ),
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            isDense: true,
                            isCollapsed: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      if (hasText)
                        IconButton(
                          icon: Icon(
                            Icons.clear_rounded,
                            color: hintColor,
                            size: 18,
                          ),
                          tooltip: 'Clear search',
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 40,
                            minHeight: 40,
                          ),
                          padding: EdgeInsets.zero,
                          onPressed: () {
                            _controller.clear();
                            widget.onChanged?.call('');
                          },
                        ),
                      const SizedBox(width: 12),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (hasFilter) ...[
          const SizedBox(width: 10),
          Tooltip(
            message: widget.filterTooltip ?? 'Filter & Group By',
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: surface,
                borderRadius: radius,
                boxShadow: shadow,
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: widget.onFilterTap,
                  borderRadius: radius,
                  splashColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                  child: Center(
                    child: Icon(
                      Icons.filter_alt_outlined,
                      size: 22,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white70
                          : const Color(0xFF5F5F5F),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
