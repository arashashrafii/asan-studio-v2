import 'package:asan_studio/widgets/paged_local_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('renders local data in groups of ten and resets when data changes', (tester) async {
    var values = List<int>.generate(25, (i) => i);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: StatefulBuilder(
            builder: (context, setState) => Column(children: [
              PagedLocalList<int>(
                items: values,
                itemBuilder: (_, value) => SizedBox(height: 50, child: Text('item-$value')),
              ),
              TextButton(
                onPressed: () => setState(() => values = values.where((v) => v == 24).toList()),
                child: const Text('filter'),
              ),
            ]),
          ),
        ),
      ),
    ));
    expect(find.text('item-9'), findsOneWidget);
    expect(find.text('item-10'), findsNothing);
    await tester.tap(find.text('نمایش ۱۰ مورد دیگر'));
    await tester.pumpAndSettle();
    expect(find.text('item-19'), findsOneWidget);
    await tester.ensureVisible(find.text('filter'));
    await tester.tap(find.text('filter'));
    await tester.pumpAndSettle();
    expect(find.text('item-24'), findsOneWidget);
  });

  testWidgets('search operates on all records beyond the first page', (tester) async {
    final values = List<int>.generate(25, (i) => i);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: PagedLocalList<int>(items: values, itemBuilder: (_, value) => Text('theme-$value')))));
    expect(find.text('theme-24'), findsNothing);
    expect(values.where((value) => 'theme-$value'.contains('theme-24')), [24]);
    await tester.tap(find.text('نمایش ۱۰ مورد دیگر'));
    await tester.pump();
    await tester.tap(find.text('نمایش ۱۰ مورد دیگر'));
    await tester.pump();
    expect(find.text('theme-24'), findsOneWidget);
  });
}
