<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    /**
     * คำสั่งซื้อเดิมที่ร้านกดส่งไปแล้ว (ก่อนมีประวัติการจัดส่ง) → สร้างเหตุการณ์ "ผู้ขายแจ้งว่าส่งสินค้าแล้ว"
     * จาก carrier / tracking_number / seller_note / shipped_at เดิม (ไม่แก้ค่าในคำสั่งซื้อ)
     * ข้ามคำสั่งซื้อที่มีประวัติการจัดส่งแล้ว → รันซ้ำได้ไม่เกิดเหตุการณ์ซ้ำ
     */
    public function up(): void
    {
        DB::table('orders')
            ->whereNotNull('shipped_at')
            ->whereNotExists(fn ($query) => $query
                ->select(DB::raw(1))
                ->from('order_shipment_events')
                ->whereColumn('order_shipment_events.order_id', 'orders.id'))
            ->select(['id', 'carrier', 'tracking_number', 'seller_note', 'shipped_at'])
            ->chunkById(200, function ($orders) {
                $now = now();

                DB::table('order_shipment_events')->insert($orders->map(fn ($order) => [
                    'order_id' => $order->id,
                    'type' => 'shipped',
                    'source' => 'seller',
                    'actor_id' => null,
                    'carrier' => $order->carrier,
                    'carrier_name' => null,
                    'tracking_number' => $order->tracking_number,
                    'shipped_on' => null,
                    'note' => $order->seller_note === null ? null : mb_substr($order->seller_note, 0, 500),
                    'changes' => null,
                    'external_id' => null,
                    'occurred_at' => $order->shipped_at,
                    'created_at' => $now,
                    'updated_at' => $now,
                ])->all());
            });
    }

    public function down(): void
    {
        // ข้อมูลย้อนหลังเท่านั้น ลบพร้อมตารางใน migration ก่อนหน้า
    }
};
