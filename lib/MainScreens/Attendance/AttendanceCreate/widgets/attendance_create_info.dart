import '../../../../CommonWidgets/shared/widgets/mobo_calendar_icon.dart';
import 'package:mobo_attendance/CommonWidgets/shared/utils/app_theme.dart';
import 'package:mobo_attendance/CommonWidgets/shared/widgets/mobo_dropdown_style.dart';
import 'package:dropdown_search/dropdown_search.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hugeicons/hugeicons.dart';
import '../../../../../../CommonWidgets/globals.dart';
import '../../../../CommonWidgets/core/providers/language_provider.dart';

/// A versatile attendance form field widget for Flutter.
///
/// This widget adapts based on the provided parameters:
/// - **Read-only text**: Shown when `isEditing` is false.
/// - **Dropdown selection**: Shown when `dropdownItems` is provided. Supports search and selection callbacks.
/// - **Date-time picker**: Shown when `isDateInput` is true. Returns a formatted date-time string via `onDateChanged`.
/// - **Text or number input**: Shown as default editable field.
///
/// The widget also supports:
/// - Dark/light theme adaptation.
/// - Optional prefix icons.
/// - Custom callbacks for tap events and dropdown/date selection.
class AttendanceCreateInfo extends StatelessWidget {
  final String label;
  final String value;
  final bool isEditing;
  final List<Map<String, dynamic>>? dropdownItems;
  final int? selectedId;
  final Function(Map<String, dynamic>?)? onDropdownChanged;
  final IconData? prefixIcon;
  final VoidCallback? onTapEditing;
  final bool isNumberInput;
  final bool isDateInput;
  final Function(String)? onDateChanged;

  /// The chosen date and time the picker opens on; [value] is display text.
  final DateTime? initialDateTime;

  /// Constructor for [AttendanceCreateInfo].
  /// Requires `label`, `value`, and `isEditing`. Other parameters are optional.
  const AttendanceCreateInfo({
    super.key,
    required this.label,
    required this.value,
    required this.isEditing,
    this.dropdownItems,
    this.selectedId,
    this.onDropdownChanged,
    this.prefixIcon,
    this.onTapEditing,
    this.isNumberInput = false,
    this.isDateInput = false,
    this.onDateChanged,
    this.initialDateTime,
  });

  /// Builds the appropriate widget based on provided parameters:
  /// - Read-only text
  /// - Dropdown search
  /// - Date-time picker
  /// - Editable text/number input
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final translationService = context.read<LanguageProvider>();

    // Read-only display
    if (!isEditing) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: "${translationService.getCached("$label")}: ",
                style: TextStyle(
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              TextSpan(
                text: value,
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black87,
                  fontWeight: FontWeight.normal,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Dropdown field
    if (dropdownItems != null) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: isDark ? Colors.grey[850] : const Color(0xFFF2F4F6),
          border: Border.all(
            color: isDark ? Colors.grey[700]! : Colors.transparent,
          ),
        ),
        child: DropdownSearch<Map<String, dynamic>>(
          dropdownBuilder: (context, selectedItem) {
            final String text = selectedItem?['name'] ?? '';

            final bool isHint = text.startsWith("Select");

            return Text(
              selectedItem?['name'] ?? '',
              style: isHint
                  ? TextStyle(
                      fontWeight: FontWeight.w400,
                      color: isDark ? Colors.white54 : Colors.grey[600],
                      fontStyle: FontStyle.italic,
                    )
                  : TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : const Color(0xFF101010),
                    ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            );
          },
          key: ValueKey(selectedId),
          compareFn: (a, b) => a['id'] == b['id'],
          popupProps: MoboDropdownStyle.popupProps(
            isDark: isDark,
            searchHint:
                "${translationService.getCached("Search")} ${translationService.getCached('$label')}",
            itemLabel: (item) => item['name'] ?? '',
          ),
          items: dropdownItems!,
          itemAsString: (item) => item['name'] ?? '',
          selectedItem: dropdownItems!.firstWhere(
            (e) => e['id'] == selectedId,
            orElse: () => {
              'id': null,
              'name':
                  "${translationService.getCached("Select")} ${translationService.getCached('$label')}",
            },
          ),
          onChanged: onDropdownChanged,
          dropdownButtonProps: DropdownButtonProps(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            icon: HugeIcon(
              icon: HugeIcons.strokeRoundedArrowDown01,
              size: 22,
              color: isDark ? Colors.white : Colors.grey[700]!,
            ),
          ),
          dropdownDecoratorProps: DropDownDecoratorProps(
            dropdownSearchDecoration: InputDecoration(
              errorBorder: InputBorder.none,
              focusedErrorBorder: InputBorder.none,
              hintText:
                  "${translationService.getCached("Select")} ${translationService.getCached('$label')}",
              hintStyle: TextStyle(
                fontWeight: FontWeight.w400,
                color: isDark ? Colors.white54 : Colors.grey[600],
                fontStyle: FontStyle.italic,
              ),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 14,
                horizontal: 12,
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 34,
                minHeight: 22,
              ),
              prefixIcon: prefixIcon != null
                  ? Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: HugeIcon(
                        icon: prefixIcon!,
                        size: 22,
                        color: isDark ? Colors.white : Colors.grey[700]!,
                      ),
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(
                  color: Colors.transparent,
                  width: 1.5,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: AppStyle.primaryColor, width: 2),
              ),
            ),
          ),
          validator: (value) => value == null
              ? '${translationService.getCached('Please select')} $label'
              : null,
        ),
      );
    }

    // Date-time input field — laid out exactly like the Mobo Events date
    // field: filled box, 12px corners, 13×11 inset inside a 1px border, a 20px
    // calendar icon, 10px gap, 15px text (w600 once chosen, w400 hint).
    if (isDateInput) {
      final isEmpty = value == 'N/A';
      return InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          final DateTime initialDate = initialDateTime ?? DateTime.now();

          final DateTime? pickedDate = await showDatePicker(
            context: context,
            builder: AppTheme.pickerBuilder,
            initialDate: initialDate,
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
          );

          if (pickedDate == null) return;

          final TimeOfDay? pickedTime = await showTimePicker(
            context: context,
            builder: AppTheme.pickerBuilder,
            initialTime: TimeOfDay.fromDateTime(initialDate),
          );

          if (pickedTime == null) return;

          final DateTime combined = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          );

          final String formatted =
              "${combined.year}-${combined.month.toString().padLeft(2, '0')}-${combined.day.toString().padLeft(2, '0')} "
              "${combined.hour.toString().padLeft(2, '0')}:${combined.minute.toString().padLeft(2, '0')}";

          onDateChanged?.call(formatted);
        },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 11),
          decoration: BoxDecoration(
            color: isDark ? Colors.grey[850] : const Color(0xFFF2F4F6),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isDark ? Colors.grey[700]! : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              MoboCalendarIcon(
                size: 20,
                color: isDark ? Colors.white : Colors.grey[700]!,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isEmpty
                      ? (translationService.getCached("Choose Checkout Time") ??
                            "Choose Checkout Time")
                      : value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: isEmpty
                      ? TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w400,
                          color: isDark ? Colors.white54 : Colors.grey[600],
                        )
                      : TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF101010),
                        ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Default text/number input
    final String? safeValue = (value == "N/A" || value.isEmpty) ? null : value;
    return TextFormField(
      key: ValueKey(safeValue),
      initialValue: safeValue,
      readOnly: onTapEditing != null,
      onTap: onTapEditing,
      keyboardType: isNumberInput ? TextInputType.number : TextInputType.text,
      decoration: InputDecoration(
        hintText: translationService.getCached(label),
        hintStyle: TextStyle(
          fontWeight: FontWeight.w400,
          color: isDark ? Colors.white54 : Colors.grey[600],
          fontStyle: FontStyle.italic,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        prefixIcon: prefixIcon != null
            ? Icon(
                prefixIcon,
                color: isDark ? Colors.grey[400] : Colors.grey[500],
              )
            : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(
            color: AppStyle.primaryColor.withOpacity(0.2),
            width: 1.5,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: AppStyle.primaryColor, width: 2),
        ),
      ),
    );
  }
}
