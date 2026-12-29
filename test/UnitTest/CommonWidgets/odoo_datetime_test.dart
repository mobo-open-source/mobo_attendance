import 'package:flutter_test/flutter_test.dart';
import 'package:mobo_attendance/CommonWidgets/shared/utils/odoo_datetime.dart';

void main() {
  test('server time survives an edit-screen round trip unchanged', () {
    const server = '2025-01-01 03:30:15';
    final shown = odooToLocalString(server);
    expect(toOdooDateTime(DateTime.parse(shown)), server);
  });

  test('shows the server UTC time as local time', () {
    final local = DateTime.utc(2025, 1, 1, 3, 30).toLocal();
    expect(parseOdooDateTime('2025-01-01 03:30:00'), local);
  });

  test('a local day is sent as the matching UTC instant', () {
    final midnight = DateTime(2025, 1, 1);
    expect(DateTime.parse('${toOdooDateTime(midnight)}Z').toLocal(), midnight);
  });

  test('an empty Odoo field gives an empty string', () {
    expect(odooToLocalString(false), '');
    expect(odooToLocalString(null), '');
  });
}
