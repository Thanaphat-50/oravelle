import 'package:flutter/material.dart';

import '../data/market_data.dart';
import '../services/api_helper.dart';
import '../services/order_service.dart';
import '../theme/app_theme.dart';

// =======================================================
// ร้าน: ข้อมูลการจัดส่ง (บริษัทขนส่ง เลขพัสดุ วันที่ส่ง หมายเหตุ)
//
// - ตรวจเฉพาะรูปแบบเลขพัสดุ ไม่ได้ตรวจกับบริษัทขนส่งว่ามีเลขนี้จริง
// - ดูตัวอย่างก่อนยืนยันทุกครั้ง / บันทึกไม่สำเร็จ = ไม่แจ้งว่าสำเร็จ และข้อมูลในฟอร์มยังอยู่
// - บันทึกไม่ได้เปลี่ยนสถานะคำสั่งซื้อ (ปุ่ม "ส่งสินค้าแล้ว" อยู่ในหน้าคำสั่งซื้อ)
// - แอปส่ง shipping_version ที่เห็น → มีคนแก้ก่อน = เซิร์ฟเวอร์ปฏิเสธ (409) แล้วโหลดข้อมูลล่าสุดมาให้
// คืนค่า = คำสั่งซื้อล่าสุดจากเซิร์ฟเวอร์ (null = ไม่ได้บันทึก)
// =======================================================

class ShipmentFormPage extends StatefulWidget {
  final Map<String, dynamic> order;

  const ShipmentFormPage({super.key, required this.order});

  // รูปแบบเลขพัสดุ (เหมือนเซิร์ฟเวอร์): ตัวอักษรอังกฤษ ตัวเลข ขีด 6–40 ตัว
  static final RegExp trackingPattern = RegExp(
    r'^[A-Z0-9][A-Z0-9\-]{4,38}[A-Z0-9]$',
  );

  // ตัดช่องว่าง (รวมตัวที่มองไม่เห็นจากการคัดลอก) + ตัวพิมพ์ใหญ่
  static String normalizeTracking(String value) =>
      value.replaceAll(RegExp(r'[\s​-‍﻿]+'), '').toUpperCase();

  @override
  State<ShipmentFormPage> createState() => _ShipmentFormPageState();
}

class _ShipmentFormPageState extends State<ShipmentFormPage> {
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();

  final TextEditingController carrierName = TextEditingController();
  final TextEditingController tracking = TextEditingController();
  final TextEditingController note = TextEditingController();

  late Map<String, dynamic> order;

  String? carrier;

  DateTime? shippedOn;

  bool saving = false;

  // เปลี่ยนเมื่อโหลดข้อมูลใหม่เข้าฟอร์ม (ให้ช่องเลือกบริษัทขนส่งแสดงค่าใหม่)
  int generation = 0;

  @override
  void initState() {
    super.initState();

    fill(widget.order);
  }

  @override
  void dispose() {
    carrierName.dispose();
    tracking.dispose();
    note.dispose();

    super.dispose();
  }

  List<Map<String, dynamic>> get carriers => [
    for (final dynamic item
        in (order['shipment_carriers'] as List?) ?? const [])
      if (item is Map) Map<String, dynamic>.from(item),
  ];

  Map<String, dynamic>? get selected {
    for (final Map<String, dynamic> item in carriers) {
      if (item['key'] == carrier) return item;
    }

    return null;
  }

  bool get needsTracking => selected?['tracking'] == true;

  // ค่าที่บันทึกไว้ในคำสั่งซื้อ (ครั้งแรก / หลังโหลดข้อมูลล่าสุดเพราะมีคนแก้ก่อน)
  void fill(Map<String, dynamic> source) {
    order = source;
    generation++;

    final String? saved = source['carrier']?.toString();

    carrier = carriers.any((item) => item['key'] == saved) ? saved : null;
    carrierName.text = source['carrier_name']?.toString() ?? '';
    tracking.text = source['tracking_number']?.toString() ?? '';
    note.text = source['seller_note']?.toString() ?? '';
    shippedOn = DateTime.tryParse(source['shipped_on']?.toString() ?? '');
  }

  DateTime get orderDay {
    final DateTime created =
        DateTime.tryParse(order['created_at']?.toString() ?? '')?.toLocal() ??
        DateTime.now();

    return DateTime(created.year, created.month, created.day);
  }

  Future<void> pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: shippedOn ?? today,
      firstDate: orderDay.isAfter(today) ? today : orderDay,
      lastDate: today,
      helpText: 'วันที่ส่งสินค้า',
    );

    if (picked != null) setState(() => shippedOn = picked);
  }

  String dateText(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> review() async {
    if (!(formKey.currentState?.validate() ?? false)) return;

    final String number = ShipmentFormPage.normalizeTracking(tracking.text);

    tracking.text = number;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('ตรวจข้อมูลก่อนบันทึก'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PreviewRow(
                'บริษัทขนส่ง',
                carrier == 'other'
                    ? '${carrierName.text.trim()} (ขนส่งอื่น)'
                    : selected?['label']?.toString() ?? '-',
              ),
              _PreviewRow('เลขพัสดุ', number.isEmpty ? '-' : number),
              _PreviewRow(
                'วันที่ส่ง',
                shippedOn == null
                    ? 'ไม่ระบุ'
                    : formatDateTime(dateText(shippedOn!), withTime: false),
              ),
              _PreviewRow(
                'ข้อความถึงลูกค้า',
                note.text.trim().isEmpty ? '-' : note.text.trim(),
              ),
              const SizedBox(height: 8),
              Text(
                'ระบบตรวจเฉพาะรูปแบบเลขพัสดุ ยังไม่ได้ตรวจกับบริษัทขนส่ง กรุณาตรวจเลขให้ตรงกับใบเสร็จ\n'
                'ลูกค้าจะเห็นข้อมูลนี้ในหน้าติดตามพัสดุ (บันทึกแล้วสถานะคำสั่งซื้อยังไม่เปลี่ยน)',
                style: TextStyle(color: AppColors.muted, fontSize: 12.5),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('แก้ไข'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('ยืนยันบันทึก'),
          ),
        ],
      ),
    );

    if (confirmed == true) await save(number);
  }

  Future<void> save(String number) async {
    final int? orderId = (order['id'] as num?)?.toInt();

    if (orderId == null) return;

    setState(() => saving = true);

    try {
      final Map<String, dynamic> result = await OrderService.saveShipment(
        orderId,
        {
          'carrier': carrier,
          if (carrier == 'other') 'carrier_name': carrierName.text.trim(),
          'tracking_number': number.isEmpty ? null : number,
          'shipped_on': shippedOn == null ? null : dateText(shippedOn!),
          'note': note.text.trim().isEmpty ? null : note.text.trim(),
          'version': (order['shipping_version'] as num?)?.toInt() ?? 0,
        },
      );

      if (!mounted) return;

      final dynamic latest = result['order'];

      if (result['status'] == true) {
        Navigator.of(context).pop({
          'order': latest is Map ? Map<String, dynamic>.from(latest) : null,
          'message':
              result['message']?.toString() ?? 'บันทึกข้อมูลการจัดส่งแล้ว',
        });

        return;
      }

      // มีคนแก้ก่อน → โหลดข้อมูลล่าสุดเข้าฟอร์ม ให้ตรวจแล้วบันทึกใหม่
      if (result['code'] == 'shipment_conflict' && latest is Map) {
        setState(() => fill(Map<String, dynamic>.from(latest)));
      } else if (latest is Map && latest['can_edit_shipment'] != true) {
        // สถานะคำสั่งซื้อเปลี่ยน (เช่น ถูกยกเลิก) → กลับหน้าคำสั่งซื้อพร้อมข้อมูลล่าสุด
        Navigator.of(context).pop({
          'order': Map<String, dynamic>.from(latest),
          'message': result['message']?.toString(),
        });

        return;
      }

      showMessage(
        result['message']?.toString() ?? 'บันทึกไม่สำเร็จ ลองใหม่อีกครั้ง',
      );
    } on ApiException catch (e) {
      if (mounted) showMessage('บันทึกไม่สำเร็จ: ${e.message}');
    } catch (_) {
      if (mounted) {
        showMessage(
          'บันทึกไม่สำเร็จ ตรวจอินเทอร์เน็ตแล้วลองใหม่ (ข้อมูลยังไม่ถูกบันทึก)',
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool hasInfo = (order['tracking_number'] ?? order['carrier']) != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(hasInfo ? 'แก้ไขข้อมูลการจัดส่ง' : 'เพิ่มข้อมูลการจัดส่ง'),
      ),
      body: Form(
        key: formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Text(
              'คำสั่งซื้อ ${order['code'] ?? ''}',
              style: TextStyle(
                color: AppColors.subtle,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('carrier-$generation'),
              initialValue: carrier,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'บริษัทขนส่ง'),
              items: [
                for (final Map<String, dynamic> item in carriers)
                  DropdownMenuItem(
                    value: item['key'].toString(),
                    child: Text(item['label']?.toString() ?? ''),
                  ),
              ],
              onChanged: saving
                  ? null
                  : (value) => setState(() => carrier = value),
              validator: (value) =>
                  value == null ? 'กรุณาเลือกบริษัทขนส่ง' : null,
            ),
            if (carrier == 'other') ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: carrierName,
                enabled: !saving,
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'ชื่อบริษัทขนส่ง',
                  hintText: 'เช่น Best Express',
                ),
                validator: (value) => (value ?? '').trim().isEmpty
                    ? 'กรุณาระบุชื่อบริษัทขนส่ง'
                    : null,
              ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: tracking,
              enabled: !saving,
              maxLength: 40,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: needsTracking ? 'เลขพัสดุ' : 'เลขพัสดุ (ไม่บังคับ)',
                hintText: 'เช่น TH0123456789A',
                helperText: 'ระบบตรวจเฉพาะรูปแบบ ไม่ได้ตรวจกับบริษัทขนส่ง',
              ),
              validator: (value) {
                final String number = ShipmentFormPage.normalizeTracking(
                  value ?? '',
                );

                if (number.isEmpty) {
                  return needsTracking ? 'กรุณากรอกเลขพัสดุ' : null;
                }

                return ShipmentFormPage.trackingPattern.hasMatch(number)
                    ? null
                    : 'ใช้ได้เฉพาะตัวอักษรอังกฤษ ตัวเลข และขีด 6–40 ตัว';
              },
            ),
            const SizedBox(height: 4),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.event_outlined, color: AppColors.primary),
              title: const Text('วันที่ส่ง (ไม่บังคับ)'),
              subtitle: Text(
                shippedOn == null
                    ? 'ไม่ระบุ'
                    : formatDateTime(dateText(shippedOn!), withTime: false),
              ),
              trailing: shippedOn == null
                  ? null
                  : IconButton(
                      tooltip: 'ล้างวันที่ส่ง',
                      onPressed: saving
                          ? null
                          : () => setState(() => shippedOn = null),
                      icon: const Icon(Icons.close_rounded),
                    ),
              onTap: saving ? null : pickDate,
            ),
            const SizedBox(height: 4),
            TextFormField(
              controller: note,
              enabled: !saving,
              maxLength: 500,
              minLines: 1,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'ข้อความถึงลูกค้า (ไม่บังคับ)',
                hintText: 'เช่น แพ็กกันกระแทกให้แล้ว',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.market,
                minimumSize: const Size(double.infinity, 50),
              ),
              onPressed: saving ? null : review,
              child: saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('ตรวจข้อมูลก่อนบันทึก'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  final String label;
  final String value;

  const _PreviewRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
          Text(
            value,
            style: TextStyle(
              color: AppColors.navy,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
