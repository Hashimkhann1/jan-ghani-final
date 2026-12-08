import 'package:flutter_test/flutter_test.dart';
import 'package:jan_ghani_final/features/branch/permissions/domain/permission_catalog.dart';

void main() {
  test('default cashier hold kar sakta hai, sale return nahi', () {
    final keys = PermissionCatalog.defaultsForRole('cashier');
    expect(keys, containsAll(['held_invoice.view', 'held_invoice.edit']));
    expect(keys.where((k) => k.startsWith('sale_return.')), isEmpty);
  });
}
