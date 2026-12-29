/// Conversions between device local time and Odoo datetimes.
///
/// Odoo stores and compares datetimes as UTC strings (`yyyy-MM-dd HH:mm:ss`).
library;

/// Formats a local [value] as the UTC string Odoo expects.
String toOdooDateTime(DateTime value) => _format(value.toUtc());

/// Parses an Odoo UTC string into local time, or null when it is not a date.
DateTime? parseOdooDateTime(dynamic value) {
  if (value is! String) return null;
  return DateTime.tryParse('${value}Z')?.toLocal();
}

/// Converts an Odoo UTC string to a local `yyyy-MM-dd HH:mm:ss` string.
///
/// Returns an empty string when there is no value.
String odooToLocalString(dynamic value) {
  final local = parseOdooDateTime(value);
  return local == null ? '' : _format(local);
}

// Built by hand so app languages with their own digits can't leak into RPCs.
String _format(DateTime value) {
  String two(int number) => number.toString().padLeft(2, '0');
  return '${value.year}-${two(value.month)}-${two(value.day)} '
      '${two(value.hour)}:${two(value.minute)}:${two(value.second)}';
}
