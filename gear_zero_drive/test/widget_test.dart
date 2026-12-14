import 'package:flutter_test/flutter_test.dart';
import 'package:gear_zero_drive/main.dart';

void main() {
  testWidgets('GearZeroDriveApp boots without errors', (tester) async {
    await tester.pumpWidget(const GearZeroDriveApp());
    expect(find.text('GearZero Drive'), findsOneWidget);
  });
}