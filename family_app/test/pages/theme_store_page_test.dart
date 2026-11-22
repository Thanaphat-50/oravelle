import 'dart:convert';
import 'dart:io';

import 'package:family_app/pages/theme_store_page.dart';
import 'package:family_app/services/auth_service.dart';
import 'package:family_app/services/theme_service.dart';
import 'package:family_app/theme/app_theme.dart';
import 'package:family_app/theme/app_theming.dart';
import 'package:family_app/theme/theme_spec.dart';
import 'package:family_app/theme/themed_widgets.dart';
import 'package:family_app/widgets/theme_preview_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

// ร้านธีมรอบ 2: หมวดจากข้อมูลจริง / ค้นหา / ธีมที่เลิกขาย / หน้ารายละเอียด / ลองธีม / ไอคอนมาตรฐาน / ไฟล์ไอคอนหาย
// เซิร์ฟเวอร์ปลอม (MockClient) — ไม่ต่อเน็ตจริง ไม่ซื้อจริง

Map<String, dynamic> listing(
  String slug,
  String name,
  String category, {
  bool free = false,
  bool owned = false,
  bool retired = false,
  bool featured = false,
  String? style,
  String? released,
  int? price,
}) {
  String url(String name) => 'https://files.test/$slug/$name';

  return {
    'slug': slug,
    'name': name,
    'description': 'คำอธิบายของ $name',
    'category': category,
    'is_free': free,
    'owned': owned || free,
    'retired': retired,
    'featured': featured,
    'style': style,
    'released_at': released,
    'supports_light': true,
    'supports_dark': true,
    'changes': ['สีทั้งแอป', 'ไอคอนตามหน้าที่'],
    'swatch': ['#2F4FA8', '#F3F1EA', '#FFFFFF', '#E3E8F7'],
    'version': free ? null : 1,
    'min_app_build': 1,
    'pack_bytes': free ? null : 90000,
    'cover_url': free ? null : url('cover'),
    'screens': {
      'light': [
        for (final String screen in ['feed', 'chat', 'components'])
          {'name': screen, 'url': url(screen)},
      ],
      'dark': [
        for (final String screen in ['feed', 'chat', 'components'])
          {'name': screen, 'url': url('${screen}_dark')},
      ],
    },
    'icon_previews': free
        ? []
        : [
            for (final ThemeSlot slot in ThemeSlot.values)
              {'slot': slot.key, 'url': url('icon_${slot.key}')},
          ],
    'product_id': free ? null : 'test_theme_$slug',
    'test_price': price == null
        ? null
        : {'amount': price, 'currency': 'THB', 'formatted': '฿$price'},
  };
}

Map<String, dynamic> catalogJson({bool catOwned = false}) => {
  'status': true,
  'billing': {'provider': 'test', 'account_ref': 'u7.ref'},
  'offline_grace_days': 14,
  'themes': [
    listing('lavender-original', 'Lavender Original', 'default', free: true),
    listing(
      'magic-sword',
      'Magic Sword',
      'fantasy',
      featured: true,
      style: 'แฟนตาซีผจญภัย ดาบ โล่ คริสตัล',
      released: '2026-11-17',
      price: 79,
    ),
    listing(
      'cat-gang',
      'แก๊งแมวขี้เล่น',
      'cute',
      owned: catOwned,
      style: 'แมวขี้เล่น อุ้งเท้า ปลาทู',
      released: '2026-11-17',
      price: 29,
    ),
    listing(
      'pixel-adventure',
      'Pixel Adventure',
      'game',
      style: 'โลกพิกเซล หีบสมบัติ เหรียญ',
      released: '2026-11-17',
      price: 59,
    ),
    listing('matcha-garden', 'Matcha Garden', 'nature', price: 49),
    // เลิกขายแล้ว แต่บัญชีนี้ซื้อไว้ → อยู่ในธีมของฉันเท่านั้น
    listing('ocean-blue', 'Ocean Blue', 'simple', owned: true, retired: true),
  ],
};

MockClient server({bool catOwned = false}) => MockClient((request) async {
  if (request.url.path.endsWith('/themes')) {
    return http.Response(
      jsonEncode(catalogJson(catOwned: catOwned)),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  return http.Response('', 404);
});

// 1x1 PNG โปร่งใส (ไอคอนจำลองที่ถอดรหัสได้จริง)
final List<int> tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

void main() {
  late Directory root;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({'token': 'test'});
    root = await Directory.systemTemp.createTemp('theme_store_test');
    ThemeService.rootOverride = () async => root;
    ThemeService.appBuildOverride = 5;
    ThemeService.signedOut();
    AuthService.currentUserId = 7;
  });

  tearDown(() async {
    ThemeService.signedOut();
    AuthService.currentUserId = null;
    try {
      if (await root.exists()) await root.delete(recursive: true);
    } on FileSystemException {
      // Windows: ไฟล์ภาพยังถูกเปิดค้างชั่วครู่ → โฟลเดอร์ชั่วคราวให้ระบบล้างภายหลัง
    }
  });

  // จอสูงพอให้เห็นทั้งหน้า (ListView สร้างเฉพาะส่วนที่อยู่บนจอ)
  void tallScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 9000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  Future<void> openStore(WidgetTester tester, {bool catOwned = false}) async {
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: ThemeStorePage()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }, () => server(catOwned: catOwned));
  }

  testWidgets(
    'store shows only categories that have themes, filters and searches real data',
    (tester) async {
      tallScreen(tester);
      await openStore(tester);

      expect(find.text('ร้านธีม'), findsWidgets);
      expect(find.text('ธีมของฉัน'), findsOneWidget);
      expect(find.text('ธีมแนะนำ'), findsOneWidget);
      expect(find.text('ธีมมาใหม่'), findsOneWidget);

      // หมวดที่มีธีมจริงเท่านั้น (ไม่มีธีมการ์ตูน/อนิเมะ → ไม่มีปุ่มหมวดว่าง) / โหมดมืดไม่ใช่หมวดสินค้า
      for (final String label in [
        'ทั้งหมด',
        'เกม',
        'แฟนตาซี',
        'น่ารัก',
        'ธรรมชาติ',
      ]) {
        expect(find.text(label), findsWidgets, reason: label);
      }
      expect(find.text('อนิเมะ'), findsNothing);
      expect(find.text('การ์ตูน'), findsNothing);
      expect(find.text('โหมดมืด'), findsNothing);

      // ธีมที่เลิกขายไม่อยู่ในร้าน
      expect(find.text('Ocean Blue'), findsNothing);

      // ไม่มียอดขาย/คะแนน/ป้ายยอดนิยมที่แต่งขึ้น
      for (final String fake in [
        'ขายดี',
        'ยอดนิยม',
        'คะแนน',
        'รีวิว',
        'ดาวน์โหลดแล้ว',
      ]) {
        expect(find.textContaining(fake), findsNothing, reason: fake);
      }

      // เลือกหมวดเกม → เหลือ Pixel Adventure
      await tester.tap(find.text('เกม'));
      await tester.pump();
      expect(find.text('หมวดเกม'), findsOneWidget);
      expect(find.text('Pixel Adventure'), findsOneWidget);
      expect(find.text('Magic Sword'), findsNothing);
      expect(find.text('ธีมแนะนำ'), findsNothing);

      // ค้นหาจากแนวทางของธีม
      await tester.tap(find.text('ทั้งหมด'));
      await tester.pump();
      await tester.tap(find.byTooltip('ค้นหาธีม'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'ดาบ');
      await tester.pump();

      expect(find.text('ผลการค้นหา "ดาบ"'), findsOneWidget);
      expect(find.text('Magic Sword'), findsOneWidget);
      expect(find.text('แก๊งแมวขี้เล่น'), findsNothing);

      await tester.enterText(find.byType(TextField), 'ไม่มีธีมนี้');
      await tester.pump();
      expect(find.textContaining('ไม่พบธีมที่ตรงกับ'), findsOneWidget);
    },
  );

  testWidgets('my themes keeps a retired purchase and toggles standard icons', (
    tester,
  ) async {
    tallScreen(tester);
    await openStore(tester);

    await tester.tap(find.text('ธีมของฉัน'));
    await tester.pump();

    expect(find.text('Ocean Blue'), findsOneWidget);
    expect(find.text('ซื้อแล้ว • เลิกขายในร้านแล้ว ยังใช้ได้'), findsOneWidget);
    expect(find.text('Magic Sword'), findsNothing);

    expect(AppTheming.useStandardIcons, isFalse);

    await tester.runAsync(() async {
      await tester.tap(find.text('ใช้ไอคอนมาตรฐาน'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(AppTheming.useStandardIcons, isTrue);
    expect(ThemeService.standardIcons, isTrue);
  });

  testWidgets(
    'detail page shows function names, light and dark shots and a simulated price',
    (tester) async {
      tallScreen(tester);
      ThemeService.catalog.value = ThemeCatalog(
        provider: 'test',
        accountRef: 'u7.ref',
        offlineGraceDays: 14,
        themes: [
          for (final dynamic item in catalogJson()['themes'] as List)
            ThemeListing.fromJson(Map<String, dynamic>.from(item as Map)),
        ],
      );

      await tester.pumpWidget(
        const MaterialApp(home: ThemeDetailPage(slug: 'magic-sword')),
      );
      await tester.pump();

      for (final ThemeSlot slot in ThemeSlot.values) {
        expect(find.text(slot.label), findsWidgets, reason: slot.label);
      }

      expect(find.text('โหมดสว่าง'), findsOneWidget);
      expect(find.text('โหมดมืด'), findsOneWidget);
      expect(find.text('ชิ้นส่วนตัวอย่าง'), findsOneWidget);
      expect(find.text('ข้อจำกัด'), findsOneWidget);
      expect(find.textContaining('คีย์บอร์ด'), findsOneWidget);
      expect(find.text('ซื้อ ฿79'), findsOneWidget);
      expect(find.text('ลองธีม'), findsOneWidget);
      expect(
        find.text('โหมดทดสอบ: ซื้อแบบจำลอง ไม่เก็บเงินจริง'),
        findsOneWidget,
      );

      // สลับดูภาพโหมดมืด (ภาพชุดมืดของจริงจากเซิร์ฟเวอร์)
      await tester.tap(find.text('โหมดมืด'));
      await tester.pump();

      final Iterable<String> urls = tester
          .widgetList<Image>(find.byType(Image))
          .map((image) => image.image)
          .whereType<ResizeImage>()
          .map((image) => (image.imageProvider as NetworkImage).url);

      expect(urls.where((url) => url.endsWith('/feed_dark')), isNotEmpty);
    },
  );

  testWidgets('owned theme without files offers download before use', (
    tester,
  ) async {
    ThemeService.catalog.value = ThemeCatalog(
      provider: 'test',
      accountRef: 'u7.ref',
      offlineGraceDays: 14,
      themes: [
        for (final dynamic item
            in catalogJson(catOwned: true)['themes'] as List)
          ThemeListing.fromJson(Map<String, dynamic>.from(item as Map)),
      ],
    );

    await tester.pumpWidget(
      const MaterialApp(home: ThemeDetailPage(slug: 'cat-gang')),
    );

    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pump();

    expect(find.text('ดาวน์โหลด'), findsOneWidget);
    expect(find.textContaining('ซื้อ ฿'), findsNothing);
  });

  testWidgets(
    'trial renders every page and its light/dark switch is temporary',
    (tester) async {
      final ThemeListing lavender = ThemeListing.fromJson(
        Map<String, dynamic>.from(catalogJson()['themes'][0] as Map),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ThemeTrialPage(theme: lavender),
                    ),
                  ),
                  child: const Text('เปิด'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('เปิด'));
      await tester.pumpAndSettle();

      expect(AppTheming.isTrying, isTrue);

      for (final ThemePreviewScreen screen in ThemePreviewScreen.values) {
        final Finder pill = find.text(screen.label).first;

        await tester.ensureVisible(pill);
        await tester.tap(pill);
        await tester.pump();

        expect(tester.takeException(), isNull, reason: screen.name);
        expect(find.byType(ThemePreviewFrame), findsOneWidget);
      }

      await tester.tap(find.byTooltip('ดูโหมดมืด'));
      await tester.pump();
      expect(AppTheming.trialBrightness, Brightness.dark);

      // ออกจากการลอง → กลับธีมเดิม ไม่ค้างโหมดที่เลือกดู
      await tester.tap(find.text('ออกจากการลอง'));
      await tester.pumpAndSettle();

      expect(AppTheming.isTrying, isFalse);
      expect(AppTheming.trialBrightness, isNull);
    },
  );

  testWidgets(
    'pack icons respect the standard icons option and missing files fall back',
    (tester) async {
      final File icon = File('${root.path}/back.png')
        ..writeAsBytesSync(tinyPng);

      AppTheming.startTrial(
        AppThemeSpec(
          id: 'magic-sword',
          version: 1,
          name: 'Magic Sword',
          light: AppPalette.light,
          dark: AppPalette.dark,
          decor: ThemeDecor(
            icons: {
              ThemeSlot.back: icon.path,
              ThemeSlot.send: '${root.path}/missing/send.png',
            },
          ),
        ),
      );
      addTearDown(() {
        AppTheming.endTrial();
        AppTheming.setStandardIcons(false);
      });

      // สร้างหน้าใน runAsync → การอ่านไฟล์ภาพจริงจบได้ (ไฟล์หาย = error จริงจากระบบไฟล์)
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ValueListenableBuilder<int>(
                valueListenable: AppTheming.revision,
                // แอปจริงสั่งทุกหน้าวาดใหม่เมื่อเปลี่ยนธีม (main.dart) → จำลองด้วย key ใหม่
                builder: (context, value, child) => Row(
                  key: ValueKey(value),
                  children: const [
                    ThemedIcon(ThemeSlot.back, semanticLabel: 'ย้อนกลับ'),
                    ThemedIcon(ThemeSlot.send, semanticLabel: 'ส่ง'),
                    ThemedIcon(ThemeSlot.home, semanticLabel: 'หน้าหลัก'),
                  ],
                ),
              ),
            ),
          ),
        );

        for (int i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump();
        }
      });
      await tester.pump();

      // ไฟล์ไอคอนของธีม → ภาพ / ไฟล์หาย → ไอคอนมาตรฐาน (แสดงแทนภาพที่โหลดไม่ได้) / ไม่มีในชุด → ไอคอนมาตรฐาน
      expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
      expect(find.byIcon(Icons.send_rounded), findsOneWidget);
      expect(find.byIcon(Icons.home_outlined), findsOneWidget);
      expect(find.bySemanticsLabel('ย้อนกลับ'), findsOneWidget);

      // ผู้ใช้เลือก "ใช้ไอคอนมาตรฐาน" → ไม่ใช้ภาพของธีมเลย
      AppTheming.setStandardIcons(true);
      await tester.pump();

      expect(find.byType(Image), findsNothing);
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
    },
  );
}
