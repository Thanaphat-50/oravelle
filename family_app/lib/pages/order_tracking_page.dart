import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/market_data.dart';
import '../services/api_helper.dart';
import '../services/chat_service.dart';
import '../services/order_service.dart';
import '../theme/app_theme.dart';
import 'chat_room_page.dart';

// =======================================================
// ติดตามพัสดุ (คำสั่งซื้อของฉัน → รายละเอียดคำสั่งซื้อ → ติดตามพัสดุ)
//
// - ข้อมูลจากร้านค้าและการดำเนินการในแอปเท่านั้น (ดึงจากเซิร์ฟเวอร์ของเรา ไม่ได้ถามบริษัทขนส่ง)
// - ไม่มีแผนที่รถส่งของ สถานะเรียลไทม์ หรือวันที่คาดว่าจะได้รับ ที่แต่งขึ้น
// - ปุ่ม "ตรวจสถานะกับขนส่ง" เปิดเว็บไซต์ทางการในเบราว์เซอร์ของเครื่อง (ลิงก์จากเซิร์ฟเวอร์ + ตรวจโดเมนซ้ำ)
// =======================================================

class OrderTrackingPage extends StatefulWidget {
  final int orderId;

  const OrderTrackingPage({super.key, required this.orderId});

  // ทดสอบ: แทนการเปิดเว็บ (คืน false = เปิดไม่สำเร็จ)
  @visibleForTesting
  static Future<bool> Function(Uri uri)? launchOverride;

  // เว็บไซต์ติดตามพัสดุทางการที่เปิดได้ (ตรงกับ config market.carriers ฝั่งเซิร์ฟเวอร์)
  static const Set<String> carrierHosts = {
    'track.thailandpost.co.th',
    'www.flashexpress.co.th',
    'th.kex-express.com',
    'www.jtexpress.co.th',
    'spx.co.th',
    'www.ninjavan.co',
  };

  static bool isOfficialLink(Uri uri) =>
      uri.scheme == 'https' && carrierHosts.contains(uri.host);

  @override
  State<OrderTrackingPage> createState() => _OrderTrackingPageState();
}

class _OrderTrackingPageState extends State<OrderTrackingPage> {
  Map<String, dynamic>? data;

  String? error;

  bool loading = true;

  bool openingChat = false;

  @override
  void initState() {
    super.initState();

    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final Map<String, dynamic> result = await OrderService.getTracking(
        widget.orderId,
      );

      if (!mounted) return;

      if (result['status'] == true && result['tracking'] is Map) {
        setState(() {
          data = Map<String, dynamic>.from(result['tracking'] as Map);
          loading = false;
        });
      } else {
        setState(() {
          error = result['message']?.toString() ?? 'ไม่พบคำสั่งซื้อนี้';
          loading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          error = e.message;
          loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          error = 'โหลดข้อมูลการจัดส่งไม่สำเร็จ ลองใหม่อีกครั้ง';
          loading = false;
        });
      }
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> copyNumber(String number, {bool quiet = false}) async {
    await Clipboard.setData(ClipboardData(text: number));

    if (!quiet && mounted) showMessage('คัดลอกเลขพัสดุแล้ว');
  }

  // เปิดเว็บไซต์ขนส่ง: เว็บที่ไม่รับเลขในลิงก์ → คัดลอกเลขให้ก่อน / เปิดไม่ได้ → แจ้ง + คัดลอกเลขไว้ให้
  Future<void> openCarrier(Map link, String? number) async {
    final Uri? uri = Uri.tryParse(link['url']?.toString() ?? '');

    if (uri == null || !OrderTrackingPage.isOfficialLink(uri)) {
      showMessage('เปิดเว็บไซต์ขนส่งไม่ได้');

      return;
    }

    if (link['prefilled'] != true && number != null) {
      await copyNumber(number, quiet: true);
    }

    bool opened = false;

    try {
      opened =
          await (OrderTrackingPage.launchOverride ??
              (uri) =>
                  launchUrl(uri, mode: LaunchMode.externalApplication))(uri);
    } catch (_) {
      opened = false;
    }

    if (!mounted) return;

    if (!opened) {
      if (number != null) await copyNumber(number, quiet: true);

      if (!mounted) return;

      showMessage(
        number == null ? 'เปิดเว็บไซต์ขนส่งไม่สำเร็จ ลองใหม่อีกครั้ง' : 'เปิดเว็บไซต์ขนส่งไม่สำเร็จ คัดลอกเลขพัสดุไว้ให้แล้ว นำไปวางในเว็บไซต์ขนส่งได้',
      );
    } else if (link['prefilled'] != true && number != null) {
      showMessage('คัดลอกเลขพัสดุแล้ว วางในช่องค้นหาบนเว็บไซต์ขนส่งได้เลย');
    }
  }

  // แชทกับร้านจากคำสั่งซื้อนี้ (ระบบแชทเดิม ตรวจสิทธิ์ที่เซิร์ฟเวอร์)
  Future<void> contactShop() async {
    if (openingChat) return;

    setState(() => openingChat = true);

    try {
      final Map<String, dynamic> result = await ChatService.openOrderChat(
        widget.orderId,
      );

      if (!mounted) return;

      final dynamic conversation = result['conversation'];

      final int? conversationId = conversation is Map
          ? (conversation['id'] as num?)?.toInt()
          : null;

      if (result['status'] != true || conversationId == null) {
        showMessage(result['message']?.toString() ?? 'เปิดแชทไม่สำเร็จ');

        return;
      }

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => ChatRoomPage(
            conversationId: conversationId,
            user: conversation['user'] is Map
                ? Map<String, dynamic>.from(conversation['user'])
                : null,
            draft: 'คำสั่งซื้อ ${data?['code'] ?? ''} ',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) showMessage(e.message);
    } catch (_) {
      if (mounted) showMessage('เปิดแชทไม่สำเร็จ ลองใหม่อีกครั้ง');
    } finally {
      if (mounted) setState(() => openingChat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic>? tracking = data;

    return Scaffold(
      appBar: AppBar(title: const Text('ติดตามพัสดุ')),
      body: tracking == null
          ? (loading
                ? const Center(child: CircularProgressIndicator())
                : _ErrorView(
                    message: error ?? 'โหลดข้อมูลไม่สำเร็จ',
                    onRetry: load,
                  ))
          : RefreshIndicator(
              onRefresh: load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  if (error != null)
                    _InlineError(message: error!, onRetry: load),
                  buildSummary(tracking),
                  const SizedBox(height: 12),
                  buildParcel(tracking),
                  const SizedBox(height: 12),
                  _Notice(
                    text: tracking['notice']?.toString() ?? 'ข้อมูลหน้านี้อัปเดตจากร้านค้าและการดำเนินการในแอป ตรวจสถานะการขนส่งล่าสุดได้ที่เว็บไซต์ขนส่ง',
                  ),
                  const SizedBox(height: 12),
                  buildTimeline(tracking),
                  if (tracking['can_contact_shop'] == true) ...[
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                      ),
                      onPressed: openingChat ? null : contactShop,
                      icon: openingChat
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.chat_bubble_outline_rounded),
                      label: const Text('ติดต่อร้านค้า'),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  // สถานะล่าสุดที่ระบบมีข้อมูลจริง + เวลาอัปเดต + แหล่งข้อมูล
  Widget buildSummary(Map<String, dynamic> tracking) {
    final Map? latest = tracking['latest'] as Map?;

    final bool cancelled = tracking['order_status'] == 'cancelled';

    final Color tone = cancelled ? AppColors.danger : AppColors.primary;

    return _Card(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.12),
              borderRadius: AppShapes.circular(16),
            ),
            child: Icon(
              cancelled ? Icons.block_rounded : Icons.local_shipping_outlined,
              color: tone,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'สถานะล่าสุด',
                  style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 2),
                Text(
                  latest?['title']?.toString() ??
                      (tracking['order_status'] == 'awaiting_payment' ||
                              tracking['order_status'] == 'payment_review'
                          ? 'รอการชำระเงิน ร้านค้ายังไม่เริ่มจัดส่ง'
                          : 'ยังไม่มีข้อมูลการจัดส่ง'),
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
                if (latest != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'อัปเดตล่าสุด ${formatDateTime(tracking['updated_at'])} · ข้อมูลจาก${latest['source_label'] ?? 'ระบบ'}',
                    style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  'คำสั่งซื้อ ${tracking['code'] ?? ''}',
                  style: TextStyle(
                    color: AppColors.subtle,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  [
                    tracking['items_summary']?.toString() ?? '',
                    if ((tracking['shop'] as Map?)?['name'] != null)
                      'ร้าน ${(tracking['shop'] as Map)['name']}',
                  ].where((text) => text.isNotEmpty).join(' · '),
                  style: TextStyle(color: AppColors.muted, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // บริษัทขนส่ง + เลขพัสดุ + คัดลอก + เปิดเว็บไซต์ขนส่ง
  Widget buildParcel(Map<String, dynamic> tracking) {
    final String? number = tracking['tracking_number']?.toString();
    final String carrier = tracking['carrier_label']?.toString() ?? '';
    final Map? link = tracking['link'] as Map?;
    final String note = tracking['note']?.toString() ?? '';

    if (number == null || number.isEmpty) {
      return _Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.inventory_2_outlined, color: AppColors.muted),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tracking['order_status'] == 'cancelled'
                        ? 'คำสั่งซื้อนี้ถูกยกเลิก ไม่มีการจัดส่ง'
                        : 'ร้านค้ายังไม่ได้เพิ่มเลขพัสดุ',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (carrier.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'ส่งโดย $carrier',
                style: TextStyle(color: AppColors.subtle, fontSize: 13.5),
              ),
            ],
            if (note.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'ร้านแจ้ง: $note',
                style: TextStyle(color: AppColors.subtle, fontSize: 13.5),
              ),
            ],
          ],
        ),
      );
    }

    final bool prefilled = link?['prefilled'] == true;

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            carrier.isEmpty ? 'เลขพัสดุ' : carrier,
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: SelectableText(
                  number,
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => copyNumber(number),
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('คัดลอก'),
              ),
            ],
          ),
          if ((tracking['shipped_on']?.toString() ?? '').isNotEmpty)
            Text(
              'ร้านแจ้งว่าส่งวันที่ ${formatDateTime(tracking['shipped_on'], withTime: false)}',
              style: TextStyle(color: AppColors.subtle, fontSize: 13),
            ),
          if (note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'ร้านแจ้ง: $note',
                style: TextStyle(color: AppColors.subtle, fontSize: 13),
              ),
            ),
          const SizedBox(height: 12),
          if (link != null) ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: () => openCarrier(link, number),
                icon: const Icon(Icons.open_in_new_rounded),
                label: Text(
                  prefilled ? 'ตรวจสถานะกับขนส่ง' : 'คัดลอกเลขและเปิดเว็บขนส่ง',
                ),
              ),
            ),
            if (!prefilled && link['hint'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  link['hint'].toString(),
                  style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                ),
              ),
          ] else
            Text(
              'ขนส่งนี้ไม่มีหน้าติดตามในระบบ สอบถามสถานะได้ที่ร้านค้า',
              style: TextStyle(color: AppColors.muted, fontSize: 12.5),
            ),
        ],
      ),
    );
  }

  // ประวัติการจัดส่ง ใหม่สุดอยู่บน (เวลาและแหล่งข้อมูลทุกเหตุการณ์)
  Widget buildTimeline(Map<String, dynamic> tracking) {
    final List events = (tracking['events'] as List?) ?? const [];

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              'ประวัติการจัดส่ง',
              style: TextStyle(
                color: AppColors.navy,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (events.isEmpty)
            Text(
              'ยังไม่มีเหตุการณ์การจัดส่ง',
              style: TextStyle(color: AppColors.muted),
            ),
          for (int i = 0; i < events.length; i++)
            if (events[i] is Map)
              _TimelineEntry(
                event: Map<String, dynamic>.from(events[i] as Map),
                first: i == 0,
                last: i == events.length - 1,
              ),
        ],
      ),
    );
  }
}

class _TimelineEntry extends StatelessWidget {
  final Map<String, dynamic> event;
  final bool first;
  final bool last;

  const _TimelineEntry({
    required this.event,
    required this.first,
    required this.last,
  });

  String detail() {
    final List changed = (event['changed'] as List?) ?? const [];

    return [
      if (changed.isNotEmpty) 'แก้ไข: ${changed.join(', ')}',
      event['carrier_label']?.toString() ?? '',
      if ((event['tracking_number']?.toString() ?? '').isNotEmpty)
        'เลขพัสดุ ${event['tracking_number']}',
      if ((event['shipped_on']?.toString() ?? '').isNotEmpty)
        'ส่งวันที่ ${formatDateTime(event['shipped_on'], withTime: false)}',
    ].where((text) => text.isNotEmpty).join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final String info = detail();

    final String when = formatDateTime(event['at']);

    final String source = 'ข้อมูลจาก${event['source_label'] ?? 'ระบบ'}';

    return Semantics(
      container: true,
      label: [
        event['title']?.toString() ?? '',
        info,
        when,
        source,
      ].where((text) => text.isNotEmpty).join(', '),
      excludeSemantics: true,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 22,
              child: Column(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    margin: const EdgeInsets.only(top: 4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: first ? AppColors.primary : AppColors.surface,
                      border: Border.all(
                        color: first ? AppColors.primary : AppColors.border,
                        width: 2,
                      ),
                    ),
                  ),
                  if (!last)
                    Expanded(
                      child: Container(width: 2, color: AppColors.border),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: last ? 0 : 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event['title']?.toString() ?? '',
                      style: TextStyle(
                        color: first ? AppColors.navy : AppColors.subtle,
                        fontSize: 14.5,
                        fontWeight: first ? FontWeight.w800 : FontWeight.w700,
                      ),
                    ),
                    if (info.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        info,
                        style: TextStyle(color: AppColors.subtle, fontSize: 13),
                      ),
                    ],
                    const SizedBox(height: 2),
                    Text(
                      '$when · $source',
                      style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;

  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppDecorations.card(radius: 20),
      child: child,
    );
  }
}

class _Notice extends StatelessWidget {
  final String text;

  const _Notice({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.softPrimary,
        borderRadius: AppShapes.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: AppColors.navy,
                fontSize: 13,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;

  const _InlineError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.danger.withValues(alpha: 0.08),
        borderRadius: AppShapes.circular(14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(color: AppColors.danger, fontSize: 13),
                ),
              ),
              TextButton(onPressed: onRetry, child: const Text('ลองใหม่')),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;

  const _ErrorView({required this.message, required this.onRetry});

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
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('ลองใหม่')),
          ],
        ),
      ),
    );
  }
}
