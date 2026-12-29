import 'package:dropdown_search/dropdown_search.dart';
import 'package:flutter/material.dart';

import '../../globals.dart';

/// Shared look for every `DropdownSearch` popup, matching the Mobo Events
/// dropdown panel: rounded surface with a hairline border, filled search box,
/// and option rows where the selected value is brand-red with a faint wash and
/// a trailing check.
class MoboDropdownStyle {
  MoboDropdownStyle._();

  static const Color _darkPopupSurface = Color(0xFF2C2C2E);

  static PopupProps<T> popupProps<T>({
    required bool isDark,
    required String? searchHint,
    required String Function(T item) itemLabel,
    bool showSearchBox = true,
  }) {
    final border = isDark ? Colors.grey[800]! : const Color(0xFFE0E0E0);
    final fill = isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF2F4F6);

    return PopupProps<T>.menu(
      showSearchBox: showSearchBox,
      showSelectedItems: true,
      fit: FlexFit.loose,
      constraints: const BoxConstraints(maxHeight: 320),
      menuProps: MenuProps(
        backgroundColor: isDark ? _darkPopupSurface : Colors.white,
        elevation: 4,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: border),
        ),
      ),
      searchFieldProps: TextFieldProps(
        style: TextStyle(
          fontSize: 15,
          color: isDark ? Colors.white : const Color(0xFF101010),
        ),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: fill,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
          hintText: searchHint ?? "Search",
          hintStyle: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w400,
            color: isDark ? Colors.grey[400] : Colors.grey[600],
          ),
          prefixIcon: Icon(
            Icons.search,
            size: 20,
            color: isDark ? Colors.grey[400] : Colors.grey[600],
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(
              color: AppStyle.primaryColor,
              width: 1.5,
            ),
          ),
        ),
      ),
      itemBuilder: (context, item, isSelected) {
        return Container(
          color: isSelected
              ? AppStyle.primaryColor.withValues(alpha: isDark ? 0.18 : 0.10)
              : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  itemLabel(item),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    color: isSelected
                        ? AppStyle.primaryColor
                        : (isDark ? Colors.white : const Color(0xFF101010)),
                  ),
                ),
              ),
              if (isSelected) ...[
                const SizedBox(width: 8),
                const Icon(
                  Icons.check_circle,
                  size: 22,
                  color: AppStyle.primaryColor,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
