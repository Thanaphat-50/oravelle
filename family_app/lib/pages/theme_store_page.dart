import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/chat_background_store.dart';
import '../services/theme_billing.dart';
import '../services/theme_service.dart';
import '../theme/app_motion.dart';
import '../theme/app_theme.dart';
import '../theme/app_theming.dart';
import '../theme/theme_spec.dart';
import '../theme/themed_widgets.dart';
import '../widgets/section_switch.dart';
import '../widgets/theme_preview_screens.dart';

// =======================================================
// ตั้งค่า → ธีมและการตกแต่ง (ร้านธีม)
// - ร้านธีม: ค้นหา / ธีมแนะนำ / หมวด / ธีมมาใหม่ / คอลเลกชัน / การ์ดหลายคอลัมน์ (ปรับตามจอและขนาดตัวอักษร)
// - รายละเอียด: ภาพปก ภาพหน้าจอจริงสว่าง/มืด ไอคอนพร้อมชื่อหน้าที่ ชิ้นส่วนตัวอย่าง สิ่งที่ได้รับ ข้อจำกัด
// - ธีมของฉัน: ธีมฟรี + ธีมที่บัญชีนี้มีสิทธิ์ (รวมธีมที่เลิกขายแล้ว) / ไอคอนมาตรฐาน / พื้นหลังแชท / กู้คืนการซื้อ
// ข้อมูลทั้งหมดมาจากแค็ตตาล็อกจริง ไม่มียอดขาย คะแนน หรือป้าย "ยอดนิยม" ที่แต่งขึ้น
// การซื้อเพิ่มแค่การตกแต่ง ทุกฟังก์ชันใช้ได้ครบกับธีมฟรี
// =======================================================

class ThemeStorePage extends StatefulWidget {
  const ThemeStorePage({super.key});

  @override
  State<ThemeStorePage> createState() => _ThemeStorePageState();
}

class _ThemeStorePageState extends State<ThemeStorePage> {
  int tab = 0;

  String category = 'all';

  bool searching = false;

  String query = '';

  final TextEditingController searchController = TextEditingController();

  bool loading = true;

  String? error;

  bool restoring = false;

  @override
  void initState() {
    super.initState();

    ThemePlayBilling.message.addListener(showBillingMessage);

    load();
  }

  @override
  void dispose() {
    ThemePlayBilling.message.removeListener(showBillingMessage);

    searchController.dispose();

    super.dispose();
  }

  void showBillingMessage() {
    final String? message = ThemePlayBilling.message.value;

    if (message == null || !mounted) return;

    ThemePlayBilling.message.value = null;

    showSnack(context, message);
  }

  Future<void> load() async {
    setState(() {
      loading = ThemeService.catalog.value == null;
      error = null;
    });

    try {
      final ThemeCatalog catalog = await ThemeService.refreshCatalog();

      if (catalog.provider == 'google_play') {
        ThemePlayBilling.start();

        await ThemePlayBilling.loadProducts([
          for (final ThemeListing theme in catalog.themes)
            if (theme.productId != null && !theme.isFree) theme.productId!,
        ]);
      }
    } on ThemeException catch (e) {
      error = e.message;
    } catch (e) {
      error = ThemeService.catalog.value == null
          ? 'โหลดร้านธีมไม่สำเร็จ ตรวจอินเทอร์เน็ตแล้วลองใหม่'
          : null;
    }

    if (mounted) setState(() => loading = false);
  }

  Future<void> restorePurchases() async {
    setState(() => restoring = true);

    try {
      if (ThemeService.catalog.value?.provider == 'google_play') {
        await ThemePlayBilling.restore();
      }

      final int count = await ThemeService.restore(const []);

      if (mounted) {
        showSnack(
          context,
          count == 0
              ? 'บัญชีนี้ยังไม่มีธีมที่ซื้อไว้'
              : 'กู้คืนแล้ว บัญชีนี้มีธีมที่ซื้อ $count ธีม',
        );
      }
    } catch (e) {
      if (mounted) showSnack(context, 'กู้คืนการซื้อไม่สำเร็จ ลองใหม่อีกครั้ง');
    } finally {
      if (mounted) setState(() => restoring = false);
    }
  }

  void openSearch() => setState(() {
    searching = true;
    tab = 0;
  });

  void closeSearch() => setState(() {
    searching = false;
    query = '';
    searchController.clear();
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: searching
            ? TextField(
                controller: searchController,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => query = value),
                style: TextStyle(color: AppColors.navy, fontSize: 17),
                decoration: InputDecoration(
                  hintText: 'ค้นหาธีม เช่น แมว เกม ดาบ',
                  hintStyle: TextStyle(color: AppColors.muted),
                  filled: false,
                  isCollapsed: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              )
            : const Text('ร้านธีม'),
        actions: [
          if (searching)
            IconButton(
              tooltip: 'ปิดการค้นหา',
              onPressed: closeSearch,
              icon: const Icon(Icons.close_rounded),
            )
          else
            IconButton(
              tooltip: 'ค้นหาธีม',
              onPressed: openSearch,
              icon: const ThemedIcon(ThemeSlot.search),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          SectionSwitch<int>(
            value: tab,
            underline: true,
            onChanged: (value) => setState(() {
              tab = value;

              // ค้นหาใช้กับร้านธีมเท่านั้น
              if (value == 1) {
                searching = false;
                query = '';
                searchController.clear();
              }
            }),
            options: const [
              SectionOption(
                value: 0,
                icon: Icons.storefront_outlined,
                label: 'ร้านธีม',
              ),
              SectionOption(
                value: 1,
                icon: Icons.palette_outlined,
                label: 'ธีมของฉัน',
              ),
            ],
          ),
          Expanded(
            child: ValueListenableBuilder<ThemeCatalog?>(
              valueListenable: ThemeService.catalog,
              builder: (context, catalog, child) {
                if (catalog == null) {
                  return loading
                      ? const ThemedLoading(label: 'กำลังโหลดร้านธีม')
                      : _ErrorState(
                          message: error ?? 'โหลดร้านธีมไม่สำเร็จ',
                          onRetry: load,
                        );
                }

                return RefreshIndicator(
                  onRefresh: load,
                  child: tab == 0 ? buildStore(catalog) : buildMine(catalog),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // ร้านธีม
  // =====================================================

  Widget buildStore(ThemeCatalog catalog) {
    final Brightness mode = AppColors.isDark
        ? Brightness.dark
        : Brightness.light;

    // ธีมที่เลิกขายไม่อยู่ในร้าน (ผู้ที่มีสิทธิ์ใช้ต่อได้ใน "ธีมของฉัน")
    final List<ThemeListing> forSale = [
      for (final ThemeListing theme in catalog.themes)
        if (!theme.retired) theme,
    ];

    // แสดงเฉพาะหมวดที่มีธีมจริง (หมวดที่ยังไม่มีสินค้า เช่น อนิเมะ จะขึ้นเองเมื่อมีธีม)
    final List<String> categories = [
      for (final String key in ThemeListing.storeCategories)
        if (forSale.any((theme) => theme.category == key)) key,
    ];

    final String selected = categories.contains(category) ? category : 'all';

    final String q = query.trim();

    final List<ThemeListing> shown = [
      for (final ThemeListing theme in forSale)
        if ((selected == 'all' || theme.category == selected) &&
            theme.matches(q))
          theme,
    ];

    final bool browsing = selected == 'all' && q.isEmpty;

    final ThemeListing? featured = browsing ? _featuredOf(forSale) : null;

    final List<ThemeListing> newest = browsing ? _newestOf(forSale) : const [];

    final List<(String, List<ThemeListing>)> collections = browsing
        ? _collectionsOf(forSale)
        : const [];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: [
        _SaleNotice(provider: catalog.provider),
        if (featured != null) ...[
          const SizedBox(height: 14),
          _FeaturedBanner(
            theme: featured,
            catalog: catalog,
            mode: mode,
            onOpen: () => openDetail(featured),
          ),
        ],
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final String key in ['all', ...categories])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _FilterPill(
                    label: key == 'all'
                        ? 'ทั้งหมด'
                        : ThemeListing.categoryLabel(key),
                    selected: selected == key,
                    onTap: () => setState(() => category = key),
                  ),
                ),
            ],
          ),
        ),
        if (newest.isNotEmpty) ...[
          const _SectionTitle('ธีมมาใหม่'),
          _CardRow(
            themes: newest,
            catalog: catalog,
            mode: mode,
            onOpen: openDetail,
          ),
        ],
        for (final (String title, List<ThemeListing> themes)
            in collections) ...[
          _SectionTitle(title),
          _CardRow(
            themes: themes,
            catalog: catalog,
            mode: mode,
            onOpen: openDetail,
          ),
        ],
        _SectionTitle(
          q.isNotEmpty
              ? 'ผลการค้นหา "$q"'
              : selected == 'all'
              ? 'ธีมทั้งหมด'
              : 'หมวด${ThemeListing.categoryLabel(selected)}',
          trailing: '${shown.length} ธีม',
        ),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Text(
              q.isNotEmpty
                  ? 'ไม่พบธีมที่ตรงกับ "$q" ลองคำอื่นหรือดูทุกหมวด'
                  : 'ยังไม่มีธีมในหมวดนี้',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted),
            ),
          )
        else
          _CardGrid(
            themes: shown,
            catalog: catalog,
            mode: mode,
            onOpen: openDetail,
          ),
      ],
    );
  }

  Future<void> openDetail(ThemeListing theme) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ThemeDetailPage(slug: theme.slug)),
    );

    if (mounted) setState(() {});
  }

  // =====================================================
  // ธีมของฉัน
  // =====================================================

  Widget buildMine(ThemeCatalog catalog) {
    final List<ThemeListing> mine = [
      for (final ThemeListing theme in catalog.themes)
        if (theme.isFree || theme.owned) theme,
    ];

    final List<ThemeListing> revoked = [
      for (final ThemeListing theme in catalog.themes)
        if (!theme.isFree && !theme.owned && theme.revokeReason != null) theme,
    ];

    final bool themeChat = AppTheming.active.decor.hasChatBackground;

    return ValueListenableBuilder<Map<String, ThemeDownload>>(
      valueListenable: ThemeService.downloads,
      builder: (context, downloads, child) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.softPrimary,
              borderRadius: AppShapes.circular(18),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, color: AppColors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'ธีมที่ซื้อผูกกับบัญชี ใช้ได้ทุกเครื่องที่เข้าสู่ระบบบัญชีนี้ '
                    '(กด "กู้คืนการซื้อ" ในเครื่องใหม่) ส่วนธีมที่กำลังใช้ตั้งแยกในแต่ละเครื่อง '
                    'โหมดสว่าง/มืดตั้งได้ฟรีในหน้าตั้งค่า',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (final ThemeListing theme in mine) ...[
            _MineRow(
              theme: theme,
              download: downloads[theme.slug],
              onOpen: () => openDetail(theme),
              onUse: () => applyThemeFlow(context, theme),
              onRedownload: theme.builtIn ? null : () => redownload(theme),
            ),
            const SizedBox(height: 10),
          ],
          for (final ThemeListing theme in revoked) ...[
            _RevokedRow(theme: theme),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 6),
          // สวิตช์อยู่บน Material ของการ์ดเอง (เอฟเฟกต์แตะ/ripple มองเห็น)
          Material(
            color: Colors.transparent,
            child: Ink(
              decoration: AppDecorations.card(radius: 18),
              child: Column(
                children: [
                  SwitchListTile(
                    value: ThemeService.standardIcons,
                    onChanged: (value) async {
                      await ThemeService.setStandardIcons(value);

                      if (mounted) setState(() {});
                    },
                    secondary: const ThemedIcon(ThemeSlot.home),
                    title: Text(
                      'ใช้ไอคอนมาตรฐาน',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      'ใช้ไอคอนแบบเดิมของแอปแทนไอคอนของธีม สีและพื้นหลังของธีมยังอยู่',
                      style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                    ),
                  ),
                  if (themeChat) ...[
                    Divider(height: 1, color: AppColors.border),
                    SwitchListTile(
                      value: ThemeService.preferThemeChat,
                      onChanged: (value) async {
                        await ThemeService.setPreferThemeChat(value);

                        if (mounted) setState(() {});
                      },
                      secondary: const ThemedIcon(ThemeSlot.chat),
                      title: Text(
                        'ใช้พื้นหลังแชทของธีมแทนที่ตั้งเอง',
                        style: TextStyle(
                          color: AppColors.navy,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        'ปิด = ห้องที่ตั้งพื้นหลังเองไว้ยังใช้ภาพเดิม (ภาพที่ตั้งเองไม่ถูกลบ)',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: AppTheming.active.isFree
                ? null
                : () => resetToDefault(context),
            icon: const Icon(Icons.restart_alt_rounded),
            label: const Text('กลับธีมเริ่มต้น (Lavender)'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: restoring ? null : restorePurchases,
            icon: restoring
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.restore_rounded),
            label: Text(restoring ? 'กำลังกู้คืน...' : 'กู้คืนการซื้อ'),
          ),
        ],
      ),
    );
  }

  Future<void> redownload(ThemeListing theme) async {
    try {
      await ThemeService.ensurePack(theme, force: true);

      if (AppTheming.active.id == theme.slug) {
        await ThemeService.use(theme);
      }

      if (mounted) showSnack(context, 'ดาวน์โหลดธีม ${theme.name} ใหม่แล้ว');
    } on ThemeException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }
}

// ธีมแนะนำ = ธีมที่แค็ตตาล็อกตั้งเป็น featured (ไม่ได้มาจากยอดขาย)
ThemeListing? _featuredOf(List<ThemeListing> themes) {
  for (final ThemeListing theme in themes) {
    if (theme.featured) return theme;
  }

  return null;
}

// ธีมมาใหม่ = เรียงตามวันที่วางขายจริง (วันเดียวกัน → ตามลำดับในแค็ตตาล็อก)
List<ThemeListing> _newestOf(List<ThemeListing> themes) {
  final List<ThemeListing> dated = [
    for (final ThemeListing theme in themes)
      if (theme.releasedAt != null && !theme.isFree) theme,
  ];

  dated.sort((a, b) {
    final int byDate = b.releasedAt!.compareTo(a.releasedAt!);

    return byDate != 0 ? byDate : themes.indexOf(a) - themes.indexOf(b);
  });

  return dated.take(6).toList();
}

// คอลเลกชัน = หมวดที่มีตั้งแต่ 2 ธีมขึ้นไป (ข้อมูลจริงจากแค็ตตาล็อก)
List<(String, List<ThemeListing>)> _collectionsOf(List<ThemeListing> themes) =>
    [
      for (final String key in ThemeListing.storeCategories)
        if (themes.where((theme) => theme.category == key).length >= 2)
          (
            'คอลเลกชัน${ThemeListing.categoryLabel(key)}',
            [
              for (final ThemeListing theme in themes)
                if (theme.category == key) theme,
            ],
          ),
    ];

// ราคาที่แสดง = ราคาจากแหล่งที่เรียกเก็บจริง (Google Play / โหมดทดสอบ) — ไม่มี = ยังไม่เปิดขาย
String? priceLabel(ThemeCatalog catalog, ThemeListing theme) {
  if (theme.isFree) return null;

  return switch (catalog.provider) {
    'test' => theme.testPrice,
    'google_play' => ThemePlayBilling.product(theme.productId)?.price,
    _ => null,
  };
}

// สีหลักของธีม (จากแค็ตตาล็อก) และสีไอคอน/ตัวอักษรที่อ่านชัดบนสีนั้น
Color _themeColor(ThemeListing theme) =>
    theme.swatch.isNotEmpty ? theme.swatch.first : AppColors.primary;

Color _inkOn(Color color) =>
    color.computeLuminance() > 0.45 ? const Color(0xFF1C2233) : Colors.white;

// =======================================================
// หน้ารายละเอียดธีม
// =======================================================

class ThemeDetailPage extends StatefulWidget {
  final String slug;

  const ThemeDetailPage({super.key, required this.slug});

  @override
  State<ThemeDetailPage> createState() => _ThemeDetailPageState();
}

class _ThemeDetailPageState extends State<ThemeDetailPage> {
  final PageController pages = PageController(viewportFraction: 0.64);

  int page = 0;

  // โหมดของภาพตัวอย่าง (null = ตามโหมดที่แอปใช้อยู่)
  Brightness? mode;

  bool busy = false;

  // ชุดธีมอยู่ในเครื่องครบแล้ว (null = กำลังตรวจ)
  bool? downloaded;

  bool wasDownloading = false;

  @override
  void initState() {
    super.initState();

    ThemeService.downloads.addListener(onDownloads);

    checkDownloaded();
  }

  @override
  void dispose() {
    ThemeService.downloads.removeListener(onDownloads);

    pages.dispose();

    super.dispose();
  }

  void onDownloads() {
    final bool now = ThemeService.downloads.value.containsKey(widget.slug);

    if (wasDownloading && !now) checkDownloaded();

    wasDownloading = now;
  }

  Future<void> checkDownloaded() async {
    final ThemeListing? theme = ThemeService.catalog.value?.bySlug(widget.slug);

    if (theme == null) return;

    final bool value = await ThemeService.isDownloaded(theme);

    if (mounted && value != downloaded) setState(() => downloaded = value);
  }

  void goToPage(int index) {
    final Duration duration = AppMotion.of(context, AppMotion.page);

    if (duration == Duration.zero) {
      pages.jumpToPage(index);
    } else {
      pages.animateToPage(index, duration: duration, curve: AppMotion.move);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeCatalog?>(
      valueListenable: ThemeService.catalog,
      builder: (context, catalog, child) {
        final ThemeListing? theme = catalog?.bySlug(widget.slug);

        if (catalog == null || theme == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const _ErrorState(message: 'ไม่พบธีมนี้'),
          );
        }

        final Brightness shown =
            mode ?? (AppColors.isDark ? Brightness.dark : Brightness.light);

        final List<ThemePreview> all = theme.screens(shown);

        final List<ThemePreview> shots = [
          for (final ThemePreview preview in all)
            if (preview.name != 'components') preview,
        ];

        final ThemePreview? parts = all
            .where((preview) => preview.name == 'components')
            .firstOrNull;

        final bool canToggle =
            theme.supportsLight &&
            theme.supportsDark &&
            theme.screensDark.isNotEmpty &&
            theme.screensLight.isNotEmpty;

        return Scaffold(
          appBar: AppBar(title: Text(theme.name)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              buildCover(theme),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      theme.name,
                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _StatusChip(theme: theme, catalog: catalog),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Badge(ThemeListing.categoryLabel(theme.category)),
                  _Badge(
                    theme.supportsLight && theme.supportsDark
                        ? 'สว่าง • มืด ในชุดเดียว'
                        : theme.modesLabel,
                    icon: Icons.contrast_rounded,
                  ),
                  if (theme.packBytes != null)
                    _Badge(
                      'ขนาด ${(theme.packBytes! / 1024).ceil()} KB',
                      icon: Icons.download_outlined,
                    ),
                ],
              ),
              if (theme.style != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.softPrimary,
                    borderRadius: AppShapes.circular(16),
                  ),
                  child: Text(
                    theme.style!,
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 14.5,
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                theme.description,
                style: TextStyle(
                  color: AppColors.subtle,
                  fontSize: 14.5,
                  height: 1.5,
                ),
              ),
              _SectionTitle(
                'ตัวอย่างหน้าจอจริง',
                trailing: shots.isEmpty ? null : 'ปัดดูทีละหน้า',
              ),
              if (canToggle) ...[
                Center(
                  child: SegmentedButton<Brightness>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: Brightness.light,
                        icon: Icon(Icons.light_mode_outlined),
                        label: Text('โหมดสว่าง'),
                      ),
                      ButtonSegment(
                        value: Brightness.dark,
                        icon: Icon(Icons.dark_mode_outlined),
                        label: Text('โหมดมืด'),
                      ),
                    ],
                    selected: {shown},
                    onSelectionChanged: (value) =>
                        setState(() => mode = value.first),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              buildShots(theme, shots, shown),
              _SectionTitle('ไอคอนของธีม'),
              if (theme.iconPreviews.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'ธีมนี้ใช้ไอคอนมาตรฐานของแอปในสไตล์ของธีม',
                    style: TextStyle(color: AppColors.muted, fontSize: 13),
                  ),
                ),
              _IconGrid(theme: theme),
              if (parts != null) ...[
                const _SectionTitle('ชิ้นส่วนตัวอย่าง'),
                Text(
                  'พื้นหลังหน้า พื้นหลังแชท ฟองข้อความ ปุ่ม แท็บ ภาพประกอบ และแถบล่าง (ภาพจากหน้าลองธีมจริง)',
                  style: TextStyle(color: AppColors.muted, fontSize: 13),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Semantics(
                    container: true,
                    image: true,
                    label:
                        'ภาพชิ้นส่วนตัวอย่างของธีม ${theme.name} โหมด${shown == Brightness.dark ? 'มืด' : 'สว่าง'}',
                    child: ClipRRect(
                      borderRadius: AppShapes.circular(22),
                      child: SizedBox(
                        height: min(
                          460,
                          MediaQuery.sizeOf(context).height * 0.62,
                        ),
                        child: _NetImage(
                          url: parts.url,
                          fit: BoxFit.contain,
                          decodeWidth: 300,
                          fallback: const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const _SectionTitle('สิ่งที่ได้รับ'),
              for (final String change in theme.changes)
                _Bullet(
                  icon: Icons.check_circle_rounded,
                  color: AppColors.success,
                  text: change,
                ),
              const _SectionTitle('ข้อจำกัด'),
              for (final String limit in [
                'เปลี่ยนเฉพาะหน้าตา ปุ่มและเมนูอยู่ที่เดิม ทำงานเหมือนเดิมทุกอย่าง',
                'ไม่เปลี่ยนรูปโปรไฟล์ รูปโพสต์ หรือข้อมูลของผู้ใช้',
                'ไม่เปลี่ยนคีย์บอร์ด กล้อง หน้าขอสิทธิ์ หน้าชำระเงินของผู้ให้บริการ และไอคอนแอปบนหน้าจอโทรศัพท์',
                'ตัวแผนที่ใช้สีของ Google Maps ส่วนหมุด ปุ่ม และการ์ดบนแผนที่เปลี่ยนตามธีม',
                'ตั้ง "ใช้ไอคอนมาตรฐาน" ได้ในแท็บธีมของฉัน',
                if (!theme.supportsLight || !theme.supportsDark)
                  theme.supportsDark
                      ? 'ธีมนี้ใช้โหมดมืดเสมอ แม้ตั้งค่าโหมดสีเป็นสว่าง'
                      : 'ธีมนี้ใช้โหมดสว่างเสมอ แม้ตั้งค่าโหมดสีเป็นมืด',
                if (theme.retired)
                  'ธีมนี้เลิกขายในร้านแล้ว ผู้ที่ซื้อไว้ยังใช้และดาวน์โหลดได้',
              ])
                _Bullet(
                  icon: Icons.info_outline_rounded,
                  color: AppColors.muted,
                  text: limit,
                ),
            ],
          ),
          bottomNavigationBar: buildBottomBar(catalog, theme),
        );
      },
    );
  }

  Widget buildCover(ThemeListing theme) {
    final Color color = _themeColor(theme);

    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: AppShapes.circular(22),
        child: AspectRatio(
          aspectRatio: 2,
          child: _NetImage(
            url: theme.coverUrl,
            decodeWidth: MediaQuery.sizeOf(context).width,
            fallback: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    color,
                    theme.swatch.length > 3 ? theme.swatch[3] : color,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget buildShots(
    ThemeListing theme,
    List<ThemePreview> shots,
    Brightness shown,
  ) {
    if (shots.isEmpty) {
      return Column(
        children: [
          SizedBox(height: 300, child: _SwatchPhone(theme: theme)),
          const SizedBox(height: 8),
          Text(
            'กด "ลองธีม" เพื่อดูหน้าฟีด แชท ร้านค้า กลุ่ม โปรไฟล์ กิจกรรม และตั้งค่า',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, fontSize: 12.5),
          ),
        ],
      );
    }

    final double width = MediaQuery.sizeOf(context).width - 32;

    final double height = min(
      width * 0.64 / 0.4875,
      MediaQuery.sizeOf(context).height * 0.6,
    );

    final int current = min(page, shots.length - 1);

    return Column(
      children: [
        SizedBox(
          height: height,
          child: PageView.builder(
            controller: pages,
            itemCount: shots.length,
            onPageChanged: (value) => setState(() => page = value),
            itemBuilder: (context, index) {
              final ThemePreview preview = shots[index];

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Semantics(
                  container: true,
                  image: true,
                  label:
                      'ภาพตัวอย่างหน้า${preview.label} โหมด${shown == Brightness.dark ? 'มืด' : 'สว่าง'} (${index + 1} จาก ${shots.length})',
                  child: ClipRRect(
                    borderRadius: AppShapes.circular(20),
                    child: _NetImage(
                      url: preview.url,
                      fit: BoxFit.contain,
                      decodeWidth: width * 0.64,
                      fallback: _SwatchPhone(theme: theme),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (int i = 0; i < shots.length; i++)
              _FilterPill(
                label: shots[i].label,
                selected: i == current,
                compact: true,
                onTap: () => goToPage(i),
              ),
          ],
        ),
      ],
    );
  }

  Widget buildBottomBar(ThemeCatalog catalog, ThemeListing theme) {
    final bool active = AppTheming.active.id == theme.slug;

    final bool simulated =
        catalog.testMode && !theme.isFree && !theme.owned && !theme.retired;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: ValueListenableBuilder<Map<String, ThemeDownload>>(
          valueListenable: ThemeService.downloads,
          builder: (context, downloads, child) {
            final ThemeDownload? download = downloads[theme.slug];

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (download != null && !download.failed) ...[
                  LinearProgressIndicator(
                    value: download.progress == 0 ? null : download.progress,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'กำลังดาวน์โหลดธีม ${(download.progress * 100).round()}% (ธีมเดิมยังใช้อยู่จนโหลดครบ)',
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                ],
                if (download?.failed == true) ...[
                  Text(
                    download!.error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.danger, fontSize: 12.5),
                  ),
                  const SizedBox(height: 6),
                ],
                Row(
                  children: [
                    // ลองได้ทุกธีมที่ไม่ได้ใช้อยู่ (รวม Lavender ตอนใช้ธีมอื่น)
                    if (!active) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 50),
                          ),
                          onPressed: busy ? null : () => tryTheme(theme),
                          icon: const Icon(Icons.visibility_outlined),
                          label: const Text('ลองธีม'),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(child: buildMainButton(catalog, theme)),
                  ],
                ),
                if (simulated) ...[
                  const SizedBox(height: 6),
                  Text(
                    'โหมดทดสอบ: ซื้อแบบจำลอง ไม่เก็บเงินจริง',
                    style: TextStyle(
                      color: AppColors.warm,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget buildMainButton(ThemeCatalog catalog, ThemeListing theme) {
    final ButtonStyle style = FilledButton.styleFrom(
      minimumSize: const Size(0, 50),
    );

    if (AppTheming.active.id == theme.slug) {
      return FilledButton.icon(
        style: style,
        onPressed: null,
        icon: const Icon(Icons.check_rounded),
        label: const Text('กำลังใช้งาน'),
      );
    }

    if (theme.isFree || theme.owned) {
      // มีสิทธิ์แต่ยังไม่มีไฟล์ในเครื่อง → ดาวน์โหลดก่อน (ยังไม่เปลี่ยนธีม)
      if (downloaded == false) {
        return FilledButton.icon(
          style: style,
          onPressed: busy ? null : () => run(() => download(theme)),
          icon: const Icon(Icons.download_rounded),
          label: const Text('ดาวน์โหลด'),
        );
      }

      return FilledButton(
        style: style,
        onPressed: busy
            ? null
            : () => run(() => applyThemeFlow(context, theme)),
        child: const Text('ใช้งาน'),
      );
    }

    if (theme.retired) {
      return FilledButton(
        style: style,
        onPressed: null,
        child: const Text('เลิกขายแล้ว'),
      );
    }

    final String? price = priceLabel(catalog, theme);

    return FilledButton(
      style: style,
      onPressed: busy || price == null
          ? null
          : () => run(() => buy(catalog, theme)),
      child: Text(price == null ? 'ยังไม่เปิดขาย' : 'ซื้อ $price'),
    );
  }

  Future<void> run(Future<void> Function() action) async {
    setState(() => busy = true);

    try {
      await action();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> download(ThemeListing theme) async {
    try {
      await ThemeService.ensurePack(theme);

      await checkDownloaded();

      if (mounted) {
        showSnack(
          context,
          'ดาวน์โหลดธีม ${theme.name} แล้ว กด "ใช้งาน" เพื่อเปลี่ยนธีม',
        );
      }
    } on ThemeException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }

  Future<void> tryTheme(ThemeListing theme) async {
    final String? result = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => ThemeTrialPage(theme: theme)),
    );

    if (!mounted) return;

    await checkDownloaded();

    if (!mounted || result == null) return;

    final ThemeCatalog? catalog = ThemeService.catalog.value;

    if (result == 'use') {
      await run(() => applyThemeFlow(context, theme));
    } else if (result == 'buy' && catalog != null) {
      await run(() => buy(catalog, theme));
    }
  }

  Future<void> buy(ThemeCatalog catalog, ThemeListing theme) async {
    if (catalog.provider == 'test') {
      final String? outcome = await showModalBottomSheet<String>(
        context: context,
        builder: (context) => _TestPaySheet(theme: theme),
      );

      if (outcome == null || !mounted) return;

      try {
        final ThemeBuyResult result = await ThemeService.buyTest(
          theme,
          outcome,
        );

        if (!mounted) return;

        showSnack(context, result.message);

        if (result.purchased) {
          final ThemeListing? updated = ThemeService.catalog.value?.bySlug(
            theme.slug,
          );

          if (updated != null) await applyThemeFlow(context, updated);
        }
      } catch (e) {
        if (mounted) showSnack(context, 'ซื้อไม่สำเร็จ ลองใหม่อีกครั้ง');
      }

      return;
    }

    if (catalog.provider == 'google_play' && theme.productId != null) {
      try {
        if (!await ThemePlayBilling.available()) {
          throw const ThemeException(
            'Google Play ยังไม่พร้อมในเครื่องนี้ (ต้องติดตั้งแอปจาก Google Play และเข้าสู่ระบบ Play Store)',
          );
        }

        await ThemePlayBilling.buy(theme.productId!, catalog.accountRef);
      } on ThemeException catch (e) {
        if (mounted) showSnack(context, e.message);
      }
    }
  }
}

// =======================================================
// เปิดใช้ธีม: ดาวน์โหลด (ถ้ายังไม่มี) → ถามเรื่องพื้นหลังแชท (ถ้าตั้งเองไว้) → สลับธีม
// ล้มเหลว → ธีมเดิมยังใช้อยู่
// =======================================================

Future<void> applyThemeFlow(BuildContext context, ThemeListing theme) async {
  try {
    final AppThemeSpec spec = await ThemeService.ensurePack(theme);

    bool? preferThemeChat;

    final int? userId = await AuthService.userId();

    if (spec.decor.hasChatBackground &&
        userId != null &&
        await ChatBackgroundStore.hasAnyFor(userId)) {
      if (!context.mounted) return;

      preferThemeChat = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('พื้นหลังแชท'),
          content: const Text(
            'คุณตั้งพื้นหลังแชทเองไว้ในบางห้อง ต้องการใช้พื้นหลังของธีมนี้แทน หรือเก็บพื้นหลังที่ตั้งไว้?\n'
            '(พื้นหลังที่ตั้งเองไม่ถูกลบ เปลี่ยนใจภายหลังได้ในธีมของฉัน)',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('เก็บที่ตั้งเอง'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('ใช้ของธีม'),
            ),
          ],
        ),
      );

      if (preferThemeChat == null) return;
    }

    await ThemeService.use(theme, preferThemeChat: preferThemeChat ?? false);

    if (context.mounted) {
      showSnack(context, 'เปลี่ยนเป็นธีม ${theme.name} แล้ว');
    }
  } on ThemeException catch (e) {
    if (context.mounted) showSnack(context, e.message);
  }
}

Future<void> resetToDefault(BuildContext context) async {
  await ThemeService.useDefault();

  if (context.mounted) {
    showSnack(
      context,
      'กลับไปใช้ธีมเริ่มต้นแล้ว ธีมที่ซื้อไว้ยังอยู่ในธีมของฉัน',
    );
  }
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

// =======================================================
// ลองธีม (ไม่บันทึก ไม่ใช่สิทธิ์ ออกจากหน้านี้ = กลับธีมเดิม)
// ใช้ส่วนประกอบจริงกับข้อมูลจำลอง: ไม่ส่งข้อความ ไม่สั่งซื้อ ไม่แก้ข้อมูลจริง
// =======================================================

class ThemeTrialPage extends StatefulWidget {
  final ThemeListing theme;

  const ThemeTrialPage({super.key, required this.theme});

  @override
  State<ThemeTrialPage> createState() => _ThemeTrialPageState();
}

class _ThemeTrialPageState extends State<ThemeTrialPage> {
  ThemePreviewScreen screen = ThemePreviewScreen.feed;

  String? error;

  bool ready = false;

  @override
  void initState() {
    super.initState();

    start();
  }

  Future<void> start() async {
    setState(() => error = null);

    try {
      final AppThemeSpec spec = await ThemeService.ensurePack(
        widget.theme,
        trial: true,
      );

      if (!mounted) return;

      AppTheming.startTrial(spec);

      setState(() => ready = true);
    } on ThemeException catch (e) {
      if (mounted) setState(() => error = e.message);
    }
  }

  @override
  void dispose() {
    // ออกด้วยปุ่มย้อนกลับ / ปิดหน้า / ปิดแอป → ไม่บันทึกอะไร
    // dispose อยู่กลางรอบวาด (ต้นไม้ล็อกอยู่) → กลับธีมเดิมหลังรอบนี้จบ ให้ทุกหน้าวาดใหม่ได้
    scheduleMicrotask(AppTheming.endTrial);

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeListing theme = widget.theme;

    final bool canUse = theme.isFree || theme.owned;

    final ThemeCatalog? catalog = ThemeService.catalog.value;

    final String? price = catalog == null ? null : priceLabel(catalog, theme);

    final bool dark = AppColors.isDark;

    return Scaffold(
      appBar: AppBar(
        title: Text('ลองธีม ${theme.name}'),
        leading: IconButton(
          tooltip: 'ออกจากการลองธีม',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded),
        ),
        actions: [
          // ดูโหมดสว่าง/มืดของธีมนี้ (เฉพาะตอนลอง ไม่เปลี่ยนการตั้งค่าโหมดสี)
          if (ready && theme.supportsLight && theme.supportsDark)
            IconButton(
              tooltip: dark ? 'ดูโหมดสว่าง' : 'ดูโหมดมืด',
              onPressed: () => AppTheming.setTrialBrightness(
                dark ? Brightness.light : Brightness.dark,
              ),
              icon: Icon(
                dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              ),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.softPrimary,
                borderRadius: AppShapes.circular(14),
              ),
              child: Text(
                canUse
                    ? 'กำลังลองธีม (${dark ? 'โหมดมืด' : 'โหมดสว่าง'}) ออกจากหน้านี้แล้วจะกลับธีมเดิม'
                    : 'กำลังลองธีม (${dark ? 'โหมดมืด' : 'โหมดสว่าง'}) ยังไม่ได้ซื้อ ออกจากหน้านี้แล้วจะกลับธีมเดิม',
                style: TextStyle(
                  color: AppColors.navy,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final ThemePreviewScreen value
                      in ThemePreviewScreen.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _FilterPill(
                        label: value.label,
                        selected: screen == value,
                        onTap: () => setState(() => screen = value),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: error != null
                    ? _ErrorState(message: error!, onRetry: start)
                    : !ready
                    ? ValueListenableBuilder<Map<String, ThemeDownload>>(
                        valueListenable: ThemeService.downloads,
                        builder: (context, downloads, child) {
                          final double progress =
                              downloads[theme.slug]?.progress ?? 0;

                          return Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(
                                  value: progress == 0 ? null : progress,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'กำลังเตรียมธีม ${(progress * 100).round()}%',
                                  style: TextStyle(color: AppColors.muted),
                                ),
                              ],
                            ),
                          );
                        },
                      )
                    : Center(child: ThemePreviewFrame(screen: screen)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 50),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('ออกจากการลอง'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 50),
                      ),
                      onPressed: !ready
                          ? null
                          : canUse
                          ? () => Navigator.of(context).pop('use')
                          : price == null
                          ? null
                          : () => Navigator.of(context).pop('buy'),
                      child: Text(
                        canUse
                            ? 'ใช้งานธีมนี้'
                            : (price == null ? 'ยังไม่เปิดขาย' : 'ซื้อ $price'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =======================================================
// ส่วนประกอบย่อย
// =======================================================

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: compact ? 36 : 40),
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 18),
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : AppColors.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.border,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? AppColors.onPrimary : AppColors.navy,
                fontSize: compact ? 13 : 14,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String? trailing;

  const _SectionTitle(this.title, {this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 22, 2, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: TextStyle(
                  color: AppColors.navy,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: TextStyle(color: AppColors.muted, fontSize: 12.5),
            ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final IconData? icon;

  const _Badge(this.label, {this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: AppColors.muted),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.subtle,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _Bullet({required this.icon, required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 19, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: AppColors.navy,
                fontSize: 14,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SaleNotice extends StatelessWidget {
  final String? provider;

  const _SaleNotice({required this.provider});

  @override
  Widget build(BuildContext context) {
    final String? text = switch (provider) {
      'test' => 'โหมดทดสอบ: การซื้อเป็นการจำลอง ไม่มีการเก็บเงินจริง และไม่นับเป็นการซื้อจริง',
      null =>
        'ยังไม่เปิดขายธีม ดูรายละเอียดและกด "ลองธีม" ได้ก่อน ธีมฟรีใช้ได้ทันที',
      _ => null,
    };

    if (text == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.softWarm,
        borderRadius: AppShapes.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            provider == 'test'
                ? Icons.science_outlined
                : Icons.schedule_rounded,
            color: AppColors.warm,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: AppColors.navy, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

// รูปจากเซิร์ฟเวอร์ (ภาพปก/ภาพหน้าจอ/ไอคอน): ถอดรหัสเท่าที่แสดง / ระหว่างโหลดเป็นพื้นเรียบ / เสีย → fallback
class _NetImage extends StatelessWidget {
  final String? url;
  final Widget fallback;
  final BoxFit fit;
  final Alignment alignment;
  final double decodeWidth;

  const _NetImage({
    required this.url,
    required this.fallback,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.decodeWidth = 360,
  });

  @override
  Widget build(BuildContext context) {
    final String? link = url;

    if (link == null) return fallback;

    final double ratio = MediaQuery.devicePixelRatioOf(context);

    return Image.network(
      link,
      fit: fit,
      alignment: alignment,
      gaplessPlayback: true,
      cacheWidth: (decodeWidth * ratio).round().clamp(96, 1440),
      frameBuilder: (context, child, frame, synchronous) =>
          frame == null && !synchronous
          ? ColoredBox(color: AppColors.fill)
          : child,
      errorBuilder: (context, error, stackTrace) => fallback,
    );
  }
}

// ไอคอนตามหน้าที่ของธีมจากภาพในร้าน (ภาพขาวพื้นใส ระบายสี) / ธีมไม่มีไอคอนเฉพาะ → ไอคอนมาตรฐาน
class _SlotIcon extends StatelessWidget {
  final ThemeListing theme;
  final ThemeSlot slot;
  final double size;
  final Color color;

  const _SlotIcon({
    required this.theme,
    required this.slot,
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final Widget standard = Icon(
      ThemedIcon.material(slot, ThemeIconStyle.rounded, true),
      size: size,
      color: color,
    );

    final String? url = theme.iconPreviews[slot.key];

    if (url == null) return standard;

    return SizedBox(
      width: size,
      height: size,
      child: Image.network(
        url,
        width: size,
        height: size,
        color: color,
        colorBlendMode: BlendMode.srcIn,
        filterQuality: FilterQuality.medium,
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(24, 192),
        errorBuilder: (context, error, stackTrace) => standard,
      ),
    );
  }
}

// ไอคอนตัวอย่าง 4 ช่องบนการ์ด (บนสีหลักของธีม)
class _IconStrip extends StatelessWidget {
  final ThemeListing theme;

  const _IconStrip({required this.theme});

  static const List<ThemeSlot> slots = [
    ThemeSlot.home,
    ThemeSlot.chat,
    ThemeSlot.shop,
    ThemeSlot.bell,
  ];

  @override
  Widget build(BuildContext context) {
    final Color tint = _themeColor(theme);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < slots.length; i++) ...[
            if (i > 0) const SizedBox(width: 9),
            _SlotIcon(
              theme: theme,
              slot: slots[i],
              size: 18,
              color: _inkOn(tint),
            ),
          ],
        ],
      ),
    );
  }
}

// ตารางไอคอนทุกหน้าที่ + ชื่อหน้าที่ (หน้ารายละเอียด)
class _IconGrid extends StatelessWidget {
  final ThemeListing theme;

  const _IconGrid({required this.theme});

  @override
  Widget build(BuildContext context) {
    final Color tint = _themeColor(theme);

    final Color ink = _inkOn(tint);

    return LayoutBuilder(
      builder: (context, constraints) {
        final int columns = max(3, (constraints.maxWidth / 86).floor());

        final double cell =
            (constraints.maxWidth - (columns - 1) * 8) / columns;

        return Wrap(
          spacing: 8,
          runSpacing: 14,
          children: [
            for (final ThemeSlot slot in ThemeSlot.values)
              SizedBox(
                width: cell,
                child: Semantics(
                  container: true,
                  image: true,
                  label: 'ไอคอน${slot.label}',
                  excludeSemantics: true,
                  child: Column(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: tint,
                          borderRadius: AppShapes.circular(16),
                        ),
                        child: _SlotIcon(
                          theme: theme,
                          slot: slot,
                          size: 28,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        slot.label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// สถานะ/ราคาของธีม (ข้อความสั้น)
String _statusLabel(ThemeCatalog catalog, ThemeListing theme) {
  if (AppTheming.active.id == theme.slug) return 'กำลังใช้งาน';

  if (theme.isFree) return 'ฟรี';

  if (theme.owned) return 'ซื้อแล้ว';

  return priceLabel(catalog, theme) ?? 'ยังไม่เปิดขาย';
}

class _StatusChip extends StatelessWidget {
  final ThemeListing theme;
  final ThemeCatalog catalog;

  const _StatusChip({required this.theme, required this.catalog});

  @override
  Widget build(BuildContext context) {
    final bool active = AppTheming.active.id == theme.slug;

    final bool mine = active || theme.owned || theme.isFree;

    final String? price = mine ? null : priceLabel(catalog, theme);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: price != null ? AppColors.primary : AppColors.softPrimary,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (active) ...[
            Icon(Icons.check_rounded, size: 16, color: AppColors.primary),
            const SizedBox(width: 3),
          ],
          Text(
            _statusLabel(catalog, theme),
            style: TextStyle(
              color: price != null ? AppColors.onPrimary : AppColors.primary,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

// แบนเนอร์ธีมแนะนำ: ภาพประกอบของธีม + ภาพหน้าจอจริง 2 หน้า
class _FeaturedBanner extends StatelessWidget {
  final ThemeListing theme;
  final ThemeCatalog catalog;
  final Brightness mode;
  final VoidCallback onOpen;

  const _FeaturedBanner({
    required this.theme,
    required this.catalog,
    required this.mode,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final List<ThemePreview> shots = [
      for (final ThemePreview preview in theme.screens(mode))
        if (preview.name == 'feed' || preview.name == 'chat') preview,
    ];

    final String status = _statusLabel(catalog, theme);

    const double shotWidth = 66;

    return Semantics(
      container: true,
      button: true,
      label: 'ธีมแนะนำ ${theme.name} ${theme.style ?? ''} $status',
      excludeSemantics: true,
      child: Material(
        color: _themeColor(theme),
        borderRadius: AppShapes.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 200),
            child: Stack(
              children: [
                Positioned.fill(
                  child: _NetImage(
                    url: theme.coverUrl,
                    decodeWidth: MediaQuery.sizeOf(context).width,
                    fallback: const SizedBox.shrink(),
                  ),
                ),
                // ไล่เข้มด้านซ้าย/ล่าง ให้ตัวอักษรขาวอ่านชัดบนภาพทุกแบบ
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [Color(0xD9000000), Color(0x33000000)],
                      ),
                    ),
                  ),
                ),
                for (int i = 0; i < shots.length; i++)
                  Positioned(
                    right: 14 + (shots.length - 1 - i) * (shotWidth + 8),
                    top: 16 + i * 18,
                    child: Container(
                      width: shotWidth,
                      height: shotWidth / 0.4875,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white70, width: 2),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _NetImage(
                        url: shots[i].url,
                        decodeWidth: shotWidth,
                        fallback: const SizedBox.shrink(),
                      ),
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    18,
                    18,
                    shots.isEmpty
                        ? 18
                        : 18 + shots.length * (shotWidth + 8) + 4,
                    18,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: const Text(
                          'ธีมแนะนำ',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        theme.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (theme.style != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          theme.style!,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          status,
                          style: TextStyle(
                            color: _themeColor(theme).computeLuminance() > 0.45
                                ? const Color(0xFF1C2233)
                                : _themeColor(theme),
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// การ์ดธีม: ภาพหน้าจอใหญ่ ชื่อ ไอคอนตัวอย่าง ราคา/สถานะ (คำอธิบายยาวอยู่ในหน้ารายละเอียด)
class _ThemeCard extends StatelessWidget {
  final ThemeListing theme;
  final ThemeCatalog catalog;
  final Brightness mode;
  final VoidCallback onOpen;

  const _ThemeCard({
    required this.theme,
    required this.catalog,
    required this.mode,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final bool active = AppTheming.active.id == theme.slug;

    final String? badge = active
        ? 'กำลังใช้งาน'
        : (theme.owned && !theme.isFree ? 'ซื้อแล้ว' : null);

    // มีแล้ว → บอกโหมดที่ใช้ได้ / ยังไม่มี → ราคา (หรือ ฟรี / ยังไม่เปิดขาย)
    final String bottom = active || (theme.owned && !theme.isFree)
        ? theme.modesLabel
        : theme.isFree
        ? 'ฟรี'
        : (priceLabel(catalog, theme) ?? 'ยังไม่เปิดขาย');

    final bool forSale = !theme.isFree && !theme.owned && !active;

    return Semantics(
      container: true,
      button: true,
      label:
          '${theme.name}, ${ThemeListing.categoryLabel(theme.category)}, ${badge ?? bottom}',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppShapes.circular(20),
          boxShadow: AppDecorations.cardShadow,
        ),
        child: Material(
          color: AppColors.surface,
          borderRadius: AppShapes.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onOpen,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: AppShapes.circular(20),
                border: active
                    ? Border.all(color: AppColors.primary, width: 2)
                    : AppDecorations.cardBorder,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AspectRatio(
                    aspectRatio: 0.8,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _NetImage(
                          url: theme.thumbnail(mode),
                          alignment: Alignment.topCenter,
                          decodeWidth: 220,
                          fallback: _SwatchPhone(theme: theme, scale: 0.5),
                        ),
                        if (badge != null)
                          Positioned(
                            left: 8,
                            top: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: active
                                    ? AppColors.primary
                                    : AppColors.surface,
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                badge,
                                style: TextStyle(
                                  color: active
                                      ? AppColors.onPrimary
                                      : AppColors.primary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            theme.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.navy,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(height: 8),
                              _IconStrip(theme: theme),
                              const SizedBox(height: 8),
                              Text(
                                bottom,
                                style: TextStyle(
                                  color: forSale
                                      ? AppColors.primary
                                      : AppColors.muted,
                                  fontSize: forSale ? 15 : 12.5,
                                  fontWeight: forSale
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ตารางการ์ด: 2 คอลัมน์บนโทรศัพท์ / มากขึ้นบนจอกว้าง / 1 คอลัมน์เมื่อจอแคบหรือตัวอักษรใหญ่มาก
class _CardGrid extends StatelessWidget {
  final List<ThemeListing> themes;
  final ThemeCatalog catalog;
  final Brightness mode;
  final ValueChanged<ThemeListing> onOpen;

  const _CardGrid({
    required this.themes,
    required this.catalog,
    required this.mode,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final double textScale = MediaQuery.textScalerOf(context).scale(14) / 14;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;

        final int columns = width >= 900
            ? 4
            : width >= 620
            ? 3
            : (width < 300 || textScale >= 1.8)
            ? 1
            : 2;

        return Column(
          children: [
            for (int i = 0; i < themes.length; i += columns) ...[
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int j = 0; j < columns; j++) ...[
                      if (j > 0) const SizedBox(width: 12),
                      Expanded(
                        child: i + j < themes.length
                            ? _ThemeCard(
                                theme: themes[i + j],
                                catalog: catalog,
                                mode: mode,
                                onOpen: () => onOpen(themes[i + j]),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }
}

// แถวการ์ดเลื่อนแนวนอน (ธีมมาใหม่ / คอลเลกชัน)
class _CardRow extends StatelessWidget {
  final List<ThemeListing> themes;
  final ThemeCatalog catalog;
  final Brightness mode;
  final ValueChanged<ThemeListing> onOpen;

  const _CardRow({
    required this.themes,
    required this.catalog,
    required this.mode,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final double textScale = MediaQuery.textScalerOf(context).scale(14) / 14;

    final double cardWidth = (150 * min(textScale, 1.4)).roundToDouble();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (int i = 0; i < themes.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              SizedBox(
                width: cardWidth,
                child: _ThemeCard(
                  theme: themes[i],
                  catalog: catalog,
                  mode: mode,
                  onOpen: () => onOpen(themes[i]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// โทรศัพท์จำลองจากสีของธีม (ใช้เมื่อยังไม่มีภาพตัวอย่าง)
class _SwatchPhone extends StatelessWidget {
  final ThemeListing theme;
  final double scale;

  const _SwatchPhone({required this.theme, this.scale = 1});

  @override
  Widget build(BuildContext context) {
    final List<Color> c = theme.swatch.length >= 4
        ? theme.swatch
        : [
            AppColors.primary,
            AppColors.background,
            AppColors.surface,
            AppColors.softPrimary,
          ];

    final bool darkBg = c[1].computeLuminance() < 0.3;
    final Color line = darkBg ? Colors.white24 : Colors.black12;

    Widget bar(double width, {Color? color}) => Container(
      width: width * scale,
      height: 8 * scale,
      decoration: BoxDecoration(
        color: color ?? line,
        borderRadius: BorderRadius.circular(99),
      ),
    );

    return ExcludeSemantics(
      child: Center(
        child: AspectRatio(
          aspectRatio: 0.52,
          child: Container(
            padding: EdgeInsets.all(12 * scale),
            decoration: BoxDecoration(
              color: c[1],
              borderRadius: BorderRadius.circular(26 * scale),
              border: Border.all(color: AppColors.border, width: 4 * scale),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(radius: 9 * scale, backgroundColor: c[3]),
                    SizedBox(width: 6 * scale),
                    bar(60, color: c[0]),
                  ],
                ),
                SizedBox(height: 12 * scale),
                for (int i = 0; i < 2; i++) ...[
                  Container(
                    height: 70 * scale,
                    width: double.infinity,
                    padding: EdgeInsets.all(8 * scale),
                    decoration: BoxDecoration(
                      color: c[2],
                      borderRadius: BorderRadius.circular(14 * scale),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        bar(50),
                        SizedBox(height: 6 * scale),
                        bar(90),
                        const Spacer(),
                        bar(30, color: c[0]),
                      ],
                    ),
                  ),
                  SizedBox(height: 10 * scale),
                ],
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    for (int i = 0; i < 5; i++)
                      CircleAvatar(
                        radius: 6 * scale,
                        backgroundColor: i == 0 ? c[0] : line,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MineRow extends StatelessWidget {
  final ThemeListing theme;
  final ThemeDownload? download;
  final VoidCallback onOpen;
  final VoidCallback onUse;
  final VoidCallback? onRedownload;

  const _MineRow({
    required this.theme,
    required this.download,
    required this.onOpen,
    required this.onUse,
    required this.onRedownload,
  });

  @override
  Widget build(BuildContext context) {
    final bool active = AppTheming.active.id == theme.slug;
    final ThemeDownload? d = download;

    final String status = d != null && !d.failed
        ? 'กำลังดาวน์โหลด ${(d.progress * 100).round()}%'
        : d != null && d.failed
        ? d.error!
        : active
        ? 'กำลังใช้งาน'
        : theme.isFree
        ? 'ธีมฟรี ติดมากับแอป'
        : theme.retired
        ? 'ซื้อแล้ว • เลิกขายในร้านแล้ว ยังใช้ได้'
        : 'ซื้อแล้ว';

    final Color color = _themeColor(theme);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onOpen,
        borderRadius: AppShapes.circular(18),
        child: Ink(
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
          decoration: AppDecorations.card(radius: 18),
          child: Row(
            children: [
              ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 46,
                    height: 46,
                    child: _NetImage(
                      url: theme.coverUrl,
                      decodeWidth: 46,
                      fallback: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              color,
                              theme.swatch.length > 1 ? theme.swatch[1] : color,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      theme.name,
                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      status,
                      style: TextStyle(
                        color: d?.failed == true
                            ? AppColors.danger
                            : AppColors.muted,
                        fontSize: 12.5,
                      ),
                    ),
                    if (d != null && !d.failed) ...[
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: d.progress == 0 ? null : d.progress,
                      ),
                    ],
                  ],
                ),
              ),
              if (d?.failed == true)
                TextButton(onPressed: onUse, child: const Text('ลองใหม่'))
              else if (active)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.primary,
                    semanticLabel: 'กำลังใช้งาน',
                  ),
                )
              else
                TextButton(
                  onPressed: d == null ? onUse : null,
                  child: const Text('ใช้งาน'),
                ),
              if (onRedownload != null)
                PopupMenuButton<String>(
                  tooltip: 'ตัวเลือกเพิ่มเติม',
                  onSelected: (_) => onRedownload!(),
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'redownload',
                      child: Text('ดาวน์โหลดซ้ำ'),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RevokedRow extends StatelessWidget {
  final ThemeListing theme;

  const _RevokedRow({required this.theme});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: AppDecorations.card(radius: 18, color: AppColors.fill),
      child: Row(
        children: [
          Icon(Icons.block_rounded, color: AppColors.muted),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '${theme.name} — สิทธิ์ถูกยกเลิก (${ThemeListing.revokeReasonLabel(theme.revokeReason)})',
              style: TextStyle(color: AppColors.subtle, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _TestPaySheet extends StatelessWidget {
  final ThemeListing theme;

  const _TestPaySheet({required this.theme});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.science_outlined, color: AppColors.warm),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'ชำระเงินจำลอง (โหมดทดสอบ)',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${theme.name} ${theme.testPrice ?? ''} — ไม่มีการเก็บเงินจริง และไม่นับเป็นการซื้อจริง เลือกผลลัพธ์ที่ต้องการทดสอบ',
              style: TextStyle(color: AppColors.muted, fontSize: 13.5),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
              onPressed: () => Navigator.of(context).pop('purchased'),
              icon: const Icon(Icons.check_rounded),
              label: const Text('ชำระสำเร็จ'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50)),
              onPressed: () => Navigator.of(context).pop('pending'),
              icon: const Icon(Icons.hourglass_top_rounded),
              label: const Text('รอชำระเงิน'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50)),
              onPressed: () => Navigator.of(context).pop('cancelled'),
              icon: const Icon(Icons.close_rounded),
              label: const Text('ยกเลิกการชำระเงิน'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final Future<void> Function()? onRetry;

  const _ErrorState({required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 44, color: AppColors.muted),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.navy),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              FilledButton(onPressed: onRetry, child: const Text('ลองใหม่')),
            ],
          ],
        ),
      ),
    );
  }
}
