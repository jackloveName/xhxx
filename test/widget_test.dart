import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xhxx/core/app_theme.dart';
import 'package:xhxx/widgets/common.dart';

void main() {
  testWidgets('empty state renders', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(
          body: EmptyState(
            icon: Icons.inventory_2_outlined,
            title: '暂无商品',
            message: '请稍后再试',
          ),
        ),
      ),
    );

    expect(find.text('暂无商品'), findsOneWidget);
    expect(find.text('请稍后再试'), findsOneWidget);
  });
}
