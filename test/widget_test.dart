import 'package:flutter_test/flutter_test.dart';
import 'package:sargam_star/main.dart';

void main() {
  testWidgets('SargamStar app starts and shows the Sing home', (tester) async {
    await tester.pumpWidget(const SargamStarApp());
    expect(find.text('SargamStar'), findsOneWidget);
    expect(find.text('Sing'), findsOneWidget);
  });
}
