import 'package:file_manager/src/app.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the home screen placeholder', (tester) async {
    await tester.pumpWidget(const FileManagerApp());

    expect(find.text('File Manager'), findsOneWidget);
    expect(find.text('No files yet'), findsOneWidget);
  });
}
