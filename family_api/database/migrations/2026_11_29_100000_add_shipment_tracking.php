<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * ติดตามพัสดุ (ไม่ใช้บริการติดตามภายนอก)
     *
     * orders: ใช้ carrier / tracking_number / seller_note / shipped_at เดิม แล้วเพิ่ม
     * - carrier_name: ชื่อบริษัทที่ร้านพิมพ์เอง เมื่อเลือก "ขนส่งอื่น" (ไม่ใช้สร้างลิงก์)
     * - shipped_on: วันที่ร้านแจ้งว่าส่ง (ร้านกรอกเอง ไม่ใช่ข้อมูลจากขนส่ง)
     * - shipping_version: กันแก้ทับกันผิดลำดับ (แอปส่งเลขเวอร์ชันที่เห็น → ไม่ตรง = 409)
     *
     * order_shipment_events: ประวัติการจัดส่ง ใคร/อะไร/เมื่อไร/แหล่งข้อมูล (source)
     * - source = seller | buyer | system | carrier (carrier เตรียมไว้สำหรับต่อ API ขนส่งภายหลัง ยังไม่มีงานดึงข้อมูล)
     * - external_id + unique(order, source, external_id) = กันเหตุการณ์จากแหล่งภายนอกซ้ำในอนาคต
     *
     * คอลัมน์/ตารางใหม่เท่านั้น ไม่แตะคำสั่งซื้อและเลขพัสดุเดิม / รันซ้ำได้
     */
    public function up(): void
    {
        Schema::table('orders', function (Blueprint $table) {
            if (!Schema::hasColumn('orders', 'carrier_name')) {
                $table->string('carrier_name', 60)->nullable()->after('carrier');
            }

            if (!Schema::hasColumn('orders', 'shipped_on')) {
                $table->date('shipped_on')->nullable()->after('shipped_at');
            }

            if (!Schema::hasColumn('orders', 'shipping_version')) {
                $table->unsignedInteger('shipping_version')->default(0)->after('shipped_on');
            }
        });

        if (!Schema::hasTable('order_shipment_events')) {
            Schema::create('order_shipment_events', function (Blueprint $table) {
                $table->id();
                $table->foreignId('order_id')->constrained('orders')->cascadeOnDelete();
                // tracking_added / info_added / shipping_updated / shipped (+ carrier_status ในอนาคต)
                $table->string('type', 30);
                $table->string('source', 20);
                // ผู้ทำรายการ (ภายใน ไม่ส่งให้ลูกค้า)
                $table->foreignId('actor_id')->nullable()->constrained('users')->nullOnDelete();
                // ข้อมูลหลังเหตุการณ์นี้ (สำเนา ณ เวลานั้น)
                $table->string('carrier', 30)->nullable();
                $table->string('carrier_name', 60)->nullable();
                $table->string('tracking_number', 60)->nullable();
                $table->date('shipped_on')->nullable();
                $table->string('note', 500)->nullable();
                // ช่องที่เปลี่ยน + ค่าเดิม (ภายใน)
                $table->json('changes')->nullable();
                $table->string('external_id', 100)->nullable();
                $table->timestamp('occurred_at');
                $table->timestamps();

                $table->index(['order_id', 'occurred_at']);
                $table->unique(['order_id', 'source', 'external_id']);
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('order_shipment_events');

        Schema::table('orders', function (Blueprint $table) {
            foreach (['carrier_name', 'shipped_on', 'shipping_version'] as $column) {
                if (Schema::hasColumn('orders', $column)) {
                    $table->dropColumn($column);
                }
            }
        });
    }
};
