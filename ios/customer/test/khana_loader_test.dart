import 'package:customer/widget/khana_loader.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Khane wala loader har naap mein bina overflow ke chale — bada panna,
// photo ka chhota placeholder, aur EasyLoading ka 84 wala dabba.
void main() {
  for (final naap in [const Size(400, 800), const Size(60, 60), const Size(84, 84), const Size(300, 120)]) {
    testWidgets('KhanaLoader $naap', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: Center(child: SizedBox(width: naap.width, height: naap.height, child: const KhanaLoader()))),
      ));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('KhanaLoader bina hadd ke (Column mein)', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: Column(children: [KhanaLoader()])))));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
  });
}
