import 'dart:convert';
import 'dart:io';

import 'package:family_app/pages/order_tracking_page.dart';
import 'package:family_app/pages/shipment_form_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

// ติดตามพัสดุ: หน้าลูกค้า (ข้อมูลจริงเท่านั้น คัดลอก/เปิดเว็บขนส่ง/สำรองเมื่อเปิดไม่ได้) + ฟอร์มข้อมูลการจัดส่งของร้าน
// เซิร์ฟเวอร์ปลอม (MockClient) — ไม่ต่อเน็ตจริง ไม่เปิดเว็บจริง

Map<String, dynamic> trackingJson({
  String? number = 'TH0123456789A',
  Map<String, dynamic>? link,
}) => {
  'status': true,
  'tracking': {
    'order_id': 7,
    'code': 'OR261122ABCDEF',
    'order_status': 'shipped',
    'items_summary': 'มะม่วง และอีก 1 รายการ',
    'shop': {'id': 3, 'name': 'สวนป้าแดง'},
    'carrier': number == null ? null : 'flash',
    'carrier_label': number == null ? null : 'Flash Express',
    'tracking_number': number,
    'shipped_on': null,
    'note': null,
    'latest': {
      'type': 'shipped',
      'title': 'ผู้ขายแจ้งว่าส่งสินค้าแล้ว',
      'source': 'seller',
      'source_label': 'ร้านค้า',
      'at': '2026-11-22T03:00:00Z',
    },
    'updated_at': '2026-11-22T03:00:00Z',
    'events': [
      {
        'type': 'shipped',
        'title': 'ผู้ขายแจ้งว่าส่งสินค้าแล้ว',
        'carrier_label': 'Flash Express',
        'tracking_number': number,
        'changed': [],
        'source': 'seller',
        'source_label': 'ร้านค้า',
        'at': '2026-11-22T03:00:00Z',
      },
      {
        'type': 'preparing',
        'title': 'ร้านค้ากำลังเตรียมสินค้า',
        'changed': [],
        'source': 'system',
        'source_label': 'ระบบคำสั่งซื้อ',
        'at': '2026-11-21T03:00:00Z',
      },
    ],
    'link':
        link ??
        (number == null
            ? null
            : {
                'url': 'https://www.flashexpress.co.th/fle/tracking?se=$number',
                'prefilled': true,
                'hint': null,
              }),
    'can_contact_shop': true,
    'notice': 'ข้อมูลหน้านี้อัปเดตจากร้านค้าและการดำเนินการในแอป ตรวจสถานะการขนส่งล่าสุดได้ที่เว็บไซต์ขนส่ง',
  },
};

Map<String, dynamic> sellerOrder({
  String? carrier = 'flash',
  String? tracking,
  int version = 0,
}) => {
  'id': 7,
  'code': 'OR261122ABCDEF',
  'status': 'preparing',
  'role': 'seller',
  'created_at': '2026-11-20T03:00:00Z',
  'carrier': carrier,
  'carrier_name': null,
  'tracking_number': tracking,
  'shipped_on': null,
  'seller_note': null,
  'shipping_version': version,
  'can_edit_shipment': true,
  'shipment_carriers': [
    {'key': 'flash', 'label': 'Flash Express', 'tracking': true},
    {'key': 'other', 'label': 'ขนส่งอื่น ๆ', 'tracking': false},
  ],
};

http.Response json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  final List<String> clipboard = [];

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'token': 'test'});
    clipboard.clear();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard.add((call.arguments as Map)['text'] as String);
          }

          return null;
        });
  });

  tearDown(() {
    OrderTrackingPage.launchOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> pumpTracking(
    WidgetTester tester,
    Future<http.Response> Function(http.Request request) handler,
  ) async {
    tester.view.physicalSize = const Size(1080, 4200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await http.runWithClient(() async {
      await tester.pumpWidget(
        const MaterialApp(home: OrderTrackingPage(orderId: 7)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }, () => MockClient(handler));
  }

  testWidgets('shows only real events, newest first, with time and source', (
    tester,
  ) async {
    await pumpTracking(tester, (request) async {
      expect(request.url.path, endsWith('/orders/7/tracking'));

      return json(trackingJson());
    });

    expect(find.text('ผู้ขายแจ้งว่าส่งสินค้าแล้ว'), findsNWidgets(2));
    expect(find.text('TH0123456789A'), findsOneWidget);
    expect(find.text('ตรวจสถานะกับขนส่ง'), findsOneWidget);
    expect(find.text('ติดต่อร้านค้า'), findsOneWidget);
    expect(
      find.textContaining('ข้อมูลหน้านี้อัปเดตจากร้านค้าและการดำเนินการในแอป'),
      findsOneWidget,
    );
    expect(find.textContaining('ข้อมูลจากร้านค้า'), findsWidgets);

    // ใหม่สุดอยู่บน
    final double shipped = tester
        .getTopLeft(find.text('ผู้ขายแจ้งว่าส่งสินค้าแล้ว').last)
        .dy;
    final double preparing = tester
        .getTopLeft(find.text('ร้านค้ากำลังเตรียมสินค้า'))
        .dy;
    expect(shipped, lessThan(preparing));

    // ไม่มีสถานะขนส่ง/แผนที่/วันที่คาดว่าจะได้รับที่แต่งขึ้น
    for (final String made in ['กำลังนำส่ง', 'ศูนย์คัดแยก', 'คาดว่าจะได้รับ']) {
      expect(find.textContaining(made), findsNothing, reason: made);
    }
  });

  testWidgets('without a tracking number it says so instead of sample data', (
    tester,
  ) async {
    await pumpTracking(
      tester,
      (request) async => json(trackingJson(number: null)),
    );

    expect(find.text('ร้านค้ายังไม่ได้เพิ่มเลขพัสดุ'), findsOneWidget);
    expect(find.text('ตรวจสถานะกับขนส่ง'), findsNothing);
  });

  testWidgets(
    'copies the number and falls back when the carrier site will not open',
    (tester) async {
      final List<Uri> opened = [];

      OrderTrackingPage.launchOverride = (uri) async {
        opened.add(uri);

        return false;
      };

      await pumpTracking(tester, (request) async => json(trackingJson()));

      await tester.tap(find.text('คัดลอก'));
      await tester.pump();
      expect(clipboard.last, 'TH0123456789A');

      await tester.tap(find.text('ตรวจสถานะกับขนส่ง'));
      await tester.pump();

      expect(
        opened.single.toString(),
        'https://www.flashexpress.co.th/fle/tracking?se=TH0123456789A',
      );
      expect(find.textContaining('เปิดเว็บไซต์ขนส่งไม่สำเร็จ'), findsOneWidget);
      expect(clipboard.last, 'TH0123456789A');
    },
  );

  testWidgets('never opens a link outside the official carrier sites', (
    tester,
  ) async {
    final List<Uri> opened = [];

    OrderTrackingPage.launchOverride = (uri) async {
      opened.add(uri);

      return true;
    };

    await pumpTracking(
      tester,
      (request) async => json(
        trackingJson(
          link: {
            'url': 'https://evil.example/track?se=TH0123456789A',
            'prefilled': true,
          },
        ),
      ),
    );

    await tester.tap(find.text('ตรวจสถานะกับขนส่ง'));
    await tester.pump();

    expect(opened, isEmpty);
    expect(find.text('เปิดเว็บไซต์ขนส่งไม่ได้'), findsOneWidget);
  });

  testWidgets('failed load shows retry and then the data', (tester) async {
    int calls = 0;

    await pumpTracking(tester, (request) async {
      calls++;

      return calls == 1 ? http.Response('down', 500) : json(trackingJson());
    });

    expect(find.text('ลองใหม่'), findsOneWidget);

    await http.runWithClient(() async {
      await tester.tap(find.text('ลองใหม่'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }, () => MockClient((request) async => json(trackingJson())));

    expect(find.text('TH0123456789A'), findsOneWidget);
  });

  // =====================================================
  // ฟอร์มข้อมูลการจัดส่ง (ร้าน)
  // =====================================================

  Future<Object?> openForm(
    WidgetTester tester,
    Map<String, dynamic> order,
    Future<http.Response> Function(http.Request request) handler,
    Future<void> Function() steps,
  ) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    Object? result;

    await http.runWithClient(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ShipmentFormPage(order: order),
                    ),
                  );
                },
                child: const Text('เปิดฟอร์ม'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('เปิดฟอร์ม'));
      await tester.pumpAndSettle();

      await steps();
    }, () => MockClient(handler));

    return result;
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.tap(find.text('ตรวจข้อมูลก่อนบันทึก'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'form checks the format and requires a number for tracked carriers',
    (tester) async {
      int requests = 0;

      await openForm(
        tester,
        sellerOrder(),
        (request) async {
          requests++;

          return json({'status': true});
        },
        () async {
          await submit(tester);
          expect(find.text('กรุณากรอกเลขพัสดุ'), findsOneWidget);

          await tester.enterText(find.byType(TextFormField).first, 'TH01<>');
          await submit(tester);
          expect(
            find.text('ใช้ได้เฉพาะตัวอักษรอังกฤษ ตัวเลข และขีด 6–40 ตัว'),
            findsOneWidget,
          );
        },
      );

      expect(requests, 0);
    },
  );

  testWidgets('preview first, then a network failure is never shown as saved', (
    tester,
  ) async {
    final Object? result = await openForm(
      tester,
      sellerOrder(),
      (request) async => throw const SocketException('offline'),
      () async {
        await tester.enterText(
          find.byType(TextFormField).first,
          ' th 0123 4567 89a ',
        );
        await submit(tester);

        // ตัวอย่างก่อนยืนยัน: เลขที่จัดรูปแบบแล้ว + บอกว่ายังไม่ได้ตรวจกับขนส่ง
        expect(find.text('ตรวจข้อมูลก่อนบันทึก'), findsWidgets);
        expect(find.text('TH0123456789A'), findsWidgets);
        expect(
          find.textContaining('ยังไม่ได้ตรวจกับบริษัทขนส่ง'),
          findsWidgets,
        );

        await tester.tap(find.text('ยืนยันบันทึก'));
        await tester.pumpAndSettle();

        expect(find.textContaining('บันทึกไม่สำเร็จ'), findsOneWidget);
        // ยังอยู่หน้าฟอร์ม ข้อมูลไม่หาย
        expect(find.byType(ShipmentFormPage), findsOneWidget);
        expect(find.text('TH0123456789A'), findsOneWidget);
      },
    );

    expect(result, isNull);
  });

  testWidgets('a stale edit loads the latest values instead of overwriting', (
    tester,
  ) async {
    final Map<String, dynamic> sent = {};

    await openForm(
      tester,
      sellerOrder(tracking: 'TH0123456789A', version: 1),
      (request) async {
        sent.addAll(jsonDecode(request.body) as Map<String, dynamic>);

        return json({
          'status': false,
          'code': 'shipment_conflict',
          'message': 'ข้อมูลการจัดส่งถูกแก้ไขจากที่อื่นแล้ว',
          'order': sellerOrder(tracking: 'TH9999999999Z', version: 2),
        }, 409);
      },
      () async {
        await tester.enterText(
          find.byType(TextFormField).first,
          'TH0123456789B',
        );
        await submit(tester);
        await tester.tap(find.text('ยืนยันบันทึก'));
        await tester.pumpAndSettle();

        expect(find.text('TH9999999999Z'), findsOneWidget);
        expect(find.byType(ShipmentFormPage), findsOneWidget);
      },
    );

    expect(sent['version'], 1);
    expect(sent['tracking_number'], 'TH0123456789B');
  });

  testWidgets('saved info returns the latest order to the order page', (
    tester,
  ) async {
    final Object? result = await openForm(
      tester,
      sellerOrder(),
      (request) async {
        expect(request.method, 'PUT');
        expect(request.url.path, endsWith('/orders/7/shipment'));

        return json({
          'status': true,
          'changed': true,
          'message': 'บันทึกข้อมูลการจัดส่งแล้ว',
          'order': sellerOrder(tracking: 'TH0123456789A', version: 1),
        });
      },
      () async {
        await tester.enterText(
          find.byType(TextFormField).first,
          'TH0123456789A',
        );
        await submit(tester);
        await tester.tap(find.text('ยืนยันบันทึก'));
        await tester.pumpAndSettle();
      },
    );

    expect(result, isA<Map>());
    expect(
      ((result as Map)['order'] as Map)['tracking_number'],
      'TH0123456789A',
    );
  });
}
