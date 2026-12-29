import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/language/translate_widget.dart';
import '../../globals.dart';

/// The Mobo Events pill toggle (56×32, 2px border, 24px thumb), ported 1:1
/// from its `MoboToggle`.
class MoboToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;

  const MoboToggle({super.key, required this.value, this.onChanged});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = AppStyle.primaryColor;

    return Semantics(
      button: true,
      toggled: value,
      child: GestureDetector(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          width: 56,
          height: isDark ? 32 : 30,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(isDark ? 16 : 15),
            // Dark: a see-through track with a grey outline when off, a solid
            // outline when on. Light: white track with a brand outline when
            // off, solid brand fill when on.
            color: value
                ? primary
                : (isDark ? Colors.transparent : Colors.white),
            border: isDark
                ? Border.all(
                    color: value ? primary : Colors.grey[400]!,
                    width: 2,
                  )
                : (value ? null : Border.all(color: primary, width: 1.5)),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              width: 24,
              height: 24,
              margin: EdgeInsets.all(isDark ? 3 : 2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: value ? Colors.white : primary,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Mobo Events' settings `SwitchTile`: icon, title, subtitle and a
/// [MoboToggle], in a ListTile with 16/4 padding.
class MoboSwitchTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const MoboSwitchTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.value,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListTile(
      leading: SizedBox(
        width: 36,
        height: 36,
        child: Center(
          child: HugeIcon(
            icon: icon,
            size: 20,
            color: isDark ? Colors.grey[400]! : Colors.black,
          ),
        ),
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 16,
          color: isDark ? Colors.white : Colors.black87,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 14,
          color: isDark ? Colors.grey[400] : Colors.grey[600],
          height: 1.3,
        ),
      ),
      trailing: MoboToggle(value: value, onChanged: onChanged),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    );
  }
}

/// Mobo Events' settings `SectionCard`: 12px radius, 0.5px border, soft shadow,
/// an 18px/w600 title row (16px padding) with an optional trailing widget,
/// then [children] edge to edge.
class MoboSectionCard extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final Widget? headerTrailing;

  const MoboSectionCard({
    super.key,
    required this.title,
    required this.children,
    this.headerTrailing,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[850] : Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          // Light follows the CRM card; dark a softer, wider shadow.
          isDark
              ? BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 16,
                  spreadRadius: 2,
                  offset: const Offset(0, 6),
                )
              : BoxShadow(
                  color: Colors.black.withOpacity(0.07),
                  blurRadius: 8,
                  spreadRadius: 0,
                  offset: const Offset(0, 2),
                ),
        ],
      ),
      // A transparent Material between the decorated container and the tiles:
      // ListTile paints its ink on the nearest Material, so without this the
      // card's DecoratedBox hides the ripple (and trips a framework assertion).
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: tr(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                  ),
                  if (headerTrailing != null) headerTrailing!,
                ],
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Mobo Events' `ActionTile`: a ListTile with icon, w500 title, 13px grey
/// subtitle and a chevron.
class MoboActionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback? onTap;

  const MoboActionTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListTile(
      leading: HugeIcon(
        icon: icon,
        color: isDark ? Colors.grey[400]! : Colors.grey[600]!,
      ),
      title: tr(
        title,
        style: TextStyle(
          color: isDark ? Colors.white : Colors.black87,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: tr(
        subtitle,
        style: TextStyle(
          fontSize: 13,
          color: isDark ? Colors.grey[400] : Colors.grey[600],
        ),
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    );
  }
}

/// Mobo Events' `OdooDropdownTile`: the picker sits inline, right-aligned
/// beside the title; subtitle (12px) and optional "Last updated" line below.
class MoboDropdownTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final String? value;
  final List<String> options;
  final bool isLoading;
  final ValueChanged<String?> onChanged;

  const MoboDropdownTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.value,
    required this.options,
    required this.isLoading,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final seen = <String>{};
    final unique = <String>[
      if (value != null && value!.isNotEmpty) value!,
      ...options,
    ].where((o) => o.isNotEmpty && seen.add(o)).toList();

    final triggerWidth = (MediaQuery.of(context).size.width * 0.34).clamp(
      110.0,
      160.0,
    );
    final popupWidth = (MediaQuery.of(context).size.width * 0.75).clamp(
      240.0,
      320.0,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HugeIcon(
            icon: icon,
            color: isDark ? Colors.grey[400]! : Colors.black,
            size: 22,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: tr(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    (isLoading && options.isEmpty)
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : SizedBox(
                            width: triggerWidth,
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                isExpanded: true,
                                isDense: true,
                                value: unique.contains(value) ? value : null,
                                onChanged: onChanged,
                                dropdownColor: isDark
                                    ? const Color(0xFF2C2C2C)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                menuMaxHeight: 320,
                                menuWidth: popupWidth,
                                icon: Icon(
                                  Icons.arrow_drop_down,
                                  color: isDark
                                      ? Colors.grey[400]
                                      : Colors.grey[700],
                                ),
                                selectedItemBuilder: (context) => unique
                                    .map(
                                      (o) => Align(
                                        alignment: Alignment.centerRight,
                                        child: Text(
                                          o,
                                          overflow: TextOverflow.ellipsis,
                                          maxLines: 1,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                            color: isDark
                                                ? Colors.white
                                                : Colors.black87,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                                items: unique
                                    .map(
                                      (o) => DropdownMenuItem<String>(
                                        value: o,
                                        child: Text(
                                          o,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: isDark
                                                ? Colors.white
                                                : Colors.black87,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          ),
                  ],
                ),
                const SizedBox(height: 2),
                tr(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.grey[400] : Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
