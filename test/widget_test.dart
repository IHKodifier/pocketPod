import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pocket_pod/app.dart';

void main() {
  testWidgets('PocketPod placeholder renders app title', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: PocketPodApp()));
    await tester.pumpAndSettle();

    expect(find.text('PocketPod'), findsOneWidget);
  });
}
