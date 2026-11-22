<?php

namespace Tests\Feature;

use App\Models\AppNotification;
use App\Models\Order;
use App\Models\OrderShipmentEvent;
use App\Models\Product;
use App\Models\Shop;
use App\Models\User;
use App\Support\MediaStorage;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use RuntimeException;
use Tests\TestCase;

// ติดตามพัสดุแบบไม่ใช้บริการภายนอก: ร้านเพิ่ม/แก้ข้อมูลการจัดส่ง → ลูกค้าเห็นประวัติจากข้อมูลจริงเท่านั้น
// ไม่มีสถานะจากบริษัทขนส่งอัตโนมัติ / ฐานข้อมูลทดสอบแยก / ไม่ส่ง push จริง
class ShipmentTrackingTest extends TestCase
{
    use RefreshDatabase;

    private User $seller;
    private Shop $shop;
    private Product $product;
    private User $buyer;

    protected function setUp(): void
    {
        parent::setUp();

        Storage::fake(MediaStorage::disk());

        [$this->seller, $this->shop, $this->product] = $this->makeShop('ร้านทดสอบ');

        $this->buyer = User::factory()->create();
    }

    private function makeShop(string $name): array
    {
        $seller = User::factory()->create();

        $shop = Shop::create([
            'user_id' => $seller->id,
            'name' => $name,
            'category' => 'produce',
            'phone' => '0812345678',
            'province' => 'เชียงใหม่',
            'status' => Shop::STATUS_ACTIVE,
            'terms_accepted_at' => now(),
            'delivery_methods' => ['shipping', 'delivery', 'storefront'],
            'payment_methods' => ['promptpay', 'cod', 'cash'],
            'promptpay_id' => '0899999999',
        ]);

        $product = $shop->products()->create([
            'title' => 'มะม่วง',
            'price' => 100,
            'stock' => 20,
            'shipping_fee' => 40,
            'category' => 'produce',
            'status' => Product::STATUS_ACTIVE,
        ]);

        return [$seller, $shop, $product];
    }

    // เก็บเงินปลายทาง → รอร้านจัดส่งทันที
    private function order(array $fields = [], ?User $buyer = null, ?Product $product = null): Order
    {
        Sanctum::actingAs($buyer ?? $this->buyer);

        $id = $this->postJson('/api/orders', [
            'product_id' => ($product ?? $this->product)->id,
            'quantity' => 1,
            'delivery_method' => 'shipping',
            'payment_method' => 'cod',
            'recipient_name' => 'คุณแม่ใจดี',
            'recipient_phone' => '0811112222',
            'address' => '99 ถ.นิมมาน เชียงใหม่ 50200',
            ...$fields,
        ])->assertCreated()->json('order.id');

        return Order::findOrFail($id);
    }

    private function saveShipment(Order $order, array $data, ?User $as = null)
    {
        Sanctum::actingAs($as ?? $this->seller);

        return $this->putJson("/api/orders/{$order->id}/shipment", [
            'version' => $order->fresh()->shipping_version,
            ...$data,
        ]);
    }

    private function tracking(Order $order, ?User $as = null)
    {
        Sanctum::actingAs($as ?? $this->buyer);

        return $this->getJson("/api/orders/{$order->id}/tracking");
    }

    private function buyerNotices(string $title): int
    {
        return AppNotification::where('user_id', $this->buyer->id)
            ->where('type', 'order_status')
            ->where('title', $title)
            ->count();
    }

    public function test_seller_adds_tracking_once_and_buyer_is_notified_once(): void
    {
        $order = $this->order();

        $this->saveShipment($order, ['carrier' => 'flash', 'tracking_number' => ' th 0123 4567 89a '])
            ->assertOk()
            ->assertJsonPath('changed', true)
            ->assertJsonPath('order.tracking_number', 'TH0123456789A')
            ->assertJsonPath('order.carrier', 'flash')
            ->assertJsonPath('order.shipping_version', 1)
            // กรอกเลขพัสดุไม่เปลี่ยนสถานะ ไม่ส่ง/ไม่จบคำสั่งซื้อให้เอง
            ->assertJsonPath('order.status', Order::STATUS_PREPARING);

        $this->assertSame(1, $order->shipmentEvents()->count());
        $this->assertSame(OrderShipmentEvent::TYPE_TRACKING_ADDED, $order->shipmentEvents()->value('type'));
        $this->assertSame(1, $this->buyerNotices('ร้านเพิ่มเลขพัสดุแล้ว'));

        // บันทึกซ้ำค่าเดิม (รวมส่งซ้ำด้วยเวอร์ชันเก่า) → ไม่มีเหตุการณ์/แจ้งเตือนซ้ำ
        $this->saveShipment($order, ['carrier' => 'flash', 'tracking_number' => 'TH0123456789A'])
            ->assertOk()
            ->assertJsonPath('changed', false);

        Sanctum::actingAs($this->seller);
        $this->putJson("/api/orders/{$order->id}/shipment", [
            'carrier' => 'flash', 'tracking_number' => 'TH0123456789A', 'version' => 0,
        ])->assertOk()->assertJsonPath('changed', false);

        $this->assertSame(1, $order->shipmentEvents()->count());
        $this->assertSame(1, $this->buyerNotices('ร้านเพิ่มเลขพัสดุแล้ว'));
    }

    public function test_seller_edits_keep_history_and_stale_edits_are_rejected(): void
    {
        $order = $this->order();

        $this->saveShipment($order, ['carrier' => 'flash', 'tracking_number' => 'TH0123456789A'])->assertOk();

        // แก้เลขพัสดุ → ประวัติ "แก้ไข" + แจ้งลูกค้า
        $this->saveShipment($order, ['carrier' => 'flash', 'tracking_number' => 'TH0123456789B'])
            ->assertOk()
            ->assertJsonPath('order.shipping_version', 2);

        $updated = $order->shipmentEvents()->where('type', OrderShipmentEvent::TYPE_UPDATED)->firstOrFail();
        $this->assertSame(['tracking_number'], $updated->changes['fields']);
        $this->assertSame('TH0123456789A', $updated->changes['before']['tracking_number']);
        $this->assertSame(1, $this->buyerNotices('ร้านแก้ไขข้อมูลการจัดส่ง'));

        // แก้เฉพาะข้อความ/วันที่ → บันทึกประวัติ แต่ไม่แจ้งเตือน
        $this->saveShipment($order, [
            'carrier' => 'flash', 'tracking_number' => 'TH0123456789B',
            'note' => 'แพ็กกันกระแทกให้แล้ว', 'shipped_on' => now('Asia/Bangkok')->toDateString(),
        ])->assertOk()->assertJsonPath('changed', true);

        $this->assertSame(1, $this->buyerNotices('ร้านแก้ไขข้อมูลการจัดส่ง'));
        $this->assertSame(3, $order->shipmentEvents()->count());

        // แอปอีกเครื่องยังเห็นเวอร์ชันเก่า → ไม่ทับข้อมูลใหม่กว่า
        Sanctum::actingAs($this->seller);
        $this->putJson("/api/orders/{$order->id}/shipment", [
            'carrier' => 'kex', 'tracking_number' => 'SHP0000000001', 'version' => 1,
        ])->assertStatus(409)->assertJsonPath('code', 'shipment_conflict');

        $this->assertSame('TH0123456789B', $order->fresh()->tracking_number);
        $this->assertSame(3, $order->shipmentEvents()->count());
    }

    public function test_tracking_page_shows_only_real_events_with_their_source(): void
    {
        $order = $this->order();

        $this->tracking($order)
            ->assertOk()
            ->assertJsonPath('tracking.tracking_number', null)
            ->assertJsonPath('tracking.link', null)
            ->assertJsonPath('tracking.latest.title', 'ร้านค้ากำลังเตรียมสินค้า')
            ->assertJsonPath('tracking.latest.source', 'system')
            ->assertJsonCount(1, 'tracking.events');

        $this->saveShipment($order, ['carrier' => 'flash', 'tracking_number' => 'TH0123456789A'])->assertOk();

        $this->tracking($order)
            ->assertOk()
            ->assertJsonPath('tracking.events.0.title', 'ผู้ขายเพิ่มเลขพัสดุแล้ว')
            ->assertJsonPath('tracking.events.0.source_label', 'ร้านค้า')
            ->assertJsonPath('tracking.events.1.title', 'ร้านค้ากำลังเตรียมสินค้า')
            ->assertJsonPath('tracking.link.url', 'https://www.flashexpress.co.th/fle/tracking?se=TH0123456789A')
            ->assertJsonPath('tracking.link.prefilled', true)
            ->assertJsonPath('tracking.notice', 'ข้อมูลหน้านี้อัปเดตจากร้านค้าและการดำเนินการในแอป ตรวจสถานะการขนส่งล่าสุดได้ที่เว็บไซต์ขนส่ง');

        // ร้านกดส่งสินค้า (ใช้ข้อมูลที่บันทึกไว้) → "ผู้ขายแจ้งว่าส่งสินค้าแล้ว" ไม่ใช่ "ขนส่งรับพัสดุแล้ว"
        Sanctum::actingAs($this->seller);
        $this->postJson("/api/orders/{$order->id}/ship", ['carrier' => 'flash'])->assertOk()
            ->assertJsonPath('order.status', Order::STATUS_SHIPPED)
            ->assertJsonPath('order.tracking_number', 'TH0123456789A');

        $shipped = $this->tracking($order)->assertOk()
            ->assertJsonPath('tracking.latest.title', 'ผู้ขายแจ้งว่าส่งสินค้าแล้ว')
            ->assertJsonPath('tracking.latest.source', 'seller')
            ->assertJsonPath('tracking.order_status', Order::STATUS_SHIPPED);

        // ไม่มีสถานะของขนส่ง / วันที่คาดว่าจะได้รับ ที่ระบบแต่งขึ้น
        foreach (['ขนส่งรับพัสดุ', 'ศูนย์คัดแยก', 'ระหว่างนำส่ง', 'จัดส่งสำเร็จ', 'คาดว่าจะได้รับ', 'expected'] as $made) {
            $this->assertStringNotContainsString($made, $shipped->getContent(), $made);
        }

        // ข้อมูลการจัดส่งไม่ทำให้คำสั่งซื้อจบเอง
        $this->assertSame(Order::STATUS_SHIPPED, $order->fresh()->status);

        // ลูกค้ายืนยันรับสินค้า (กติกาเดิม)
        Sanctum::actingAs($this->buyer);
        $this->postJson("/api/orders/{$order->id}/received")->assertOk();

        $types = collect($this->tracking($order)->assertOk()
            ->assertJsonPath('tracking.latest.title', 'ลูกค้ายืนยันว่าได้รับสินค้าแล้ว')
            ->assertJsonPath('tracking.latest.source', 'buyer')
            ->json('tracking.events'))->pluck('type')->all();

        // เหตุการณ์ชำระเงินไม่อยู่ในประวัติการจัดส่ง
        $this->assertSame(['received', 'shipped', 'tracking_added', 'preparing'], $types);
    }

    public function test_other_accounts_cannot_read_or_change_shipping(): void
    {
        $order = $this->order();
        $this->saveShipment($order, ['carrier' => 'flash', 'tracking_number' => 'TH0123456789A'])->assertOk();

        [$otherSeller] = $this->makeShop('ร้านอื่น');
        $otherBuyer = User::factory()->create();

        $this->tracking($order, $otherBuyer)->assertNotFound();
        $this->tracking($order, $otherSeller)->assertNotFound();

        $this->saveShipment($order, ['carrier' => 'kex', 'tracking_number' => 'SHP0000000001'], $otherSeller)->assertNotFound();
        $this->saveShipment($order, ['carrier' => 'kex', 'tracking_number' => 'SHP0000000001'], $otherBuyer)->assertNotFound();
        // ลูกค้าเจ้าของคำสั่งซื้อแก้ข้อมูลการจัดส่งไม่ได้
        $this->saveShipment($order, ['carrier' => 'kex', 'tracking_number' => 'SHP0000000001'], $this->buyer)->assertNotFound();

        $this->assertSame('TH0123456789A', $order->fresh()->tracking_number);
        $this->assertSame(1, $order->shipmentEvents()->count());

        // ร้านเห็นหน้าติดตามของคำสั่งซื้อตัวเอง
        $this->tracking($order, $this->seller)->assertOk()->assertJsonPath('tracking.can_contact_shop', false);
        $this->tracking($order)->assertOk()->assertJsonPath('tracking.can_contact_shop', true);
    }

    public function test_cancelled_and_pickup_orders_get_no_shipping_info(): void
    {
        $order = $this->order();

        Sanctum::actingAs($this->buyer);
        $this->postJson("/api/orders/{$order->id}/cancel", ['reason' => 'สั่งผิด'])->assertOk();

        $this->saveShipment($order, ['carrier' => 'flash', 'tracking_number' => 'TH0123456789A'])->assertStatus(409);

        Sanctum::actingAs($this->seller);
        $this->postJson("/api/orders/{$order->id}/ship", ['carrier' => 'flash', 'tracking_number' => 'TH0123456789A'])
            ->assertStatus(409);

        $fresh = $order->fresh();
        $this->assertSame(Order::STATUS_CANCELLED, $fresh->status);
        $this->assertNull($fresh->tracking_number);
        $this->assertSame(0, $order->shipmentEvents()->count());

        $this->tracking($order)->assertOk()->assertJsonPath('tracking.latest.title', 'คำสั่งซื้อถูกยกเลิก ไม่มีการจัดส่ง');

        // รับที่ร้าน: ไม่มีขนส่ง → เพิ่มข้อมูลการจัดส่งไม่ได้
        $pickup = $this->order(['delivery_method' => 'storefront', 'payment_method' => 'cash', 'address' => null]);

        Sanctum::actingAs($this->seller);
        $this->getJson("/api/orders/{$pickup->id}")->assertOk()
            ->assertJsonPath('order.can_edit_shipment', false)
            ->assertJsonPath('order.can_track', false);
        $this->saveShipment($pickup, ['carrier' => 'own'])->assertStatus(409);
    }

    public function test_carrier_links_come_only_from_the_official_list(): void
    {
        $order = $this->order();

        // ขนส่งอื่น: ต้องมีชื่อ / เก็บชื่อ+เลขได้ แต่ไม่สร้างลิงก์จากชื่อที่ร้านพิมพ์
        $this->saveShipment($order, ['carrier' => 'other', 'tracking_number' => 'AB-123456'])->assertStatus(422);
        $this->saveShipment($order, ['carrier' => 'other', 'carrier_name' => 'https://evil.example', 'tracking_number' => 'AB-123456'])
            ->assertOk();

        $this->tracking($order)->assertOk()
            ->assertJsonPath('tracking.carrier_label', 'https://evil.example')
            ->assertJsonPath('tracking.link', null);

        // SPX: เว็บไม่รับเลขในลิงก์ → หน้าติดตามหลัก + คำแนะนำให้คัดลอก
        $this->saveShipment($order, ['carrier' => 'spx', 'tracking_number' => 'SPXTH012345678901'])->assertOk();
        $this->tracking($order)->assertOk()
            ->assertJsonPath('tracking.link.url', 'https://spx.co.th/track')
            ->assertJsonPath('tracking.link.prefilled', false);

        // ไปรษณีย์ไทย: ลิงก์มีแค่เลขพัสดุ ไม่มีชื่อ ที่อยู่ เบอร์โทร หรือรหัสคำสั่งซื้อ
        $this->saveShipment($order, ['carrier' => 'thailand_post', 'tracking_number' => 'ef582568151th'])->assertOk();
        $url = $this->tracking($order)->assertOk()->json('tracking.link.url');

        $this->assertSame('https://track.thailandpost.co.th/?trackNumber=EF582568151TH', $url);

        foreach (['0811112222', 'คุณแม่ใจดี', 'นิมมาน', $order->code] as $private) {
            $this->assertStringNotContainsString($private, $url);
        }

        // รูปแบบผิด / วันที่ส่งในอนาคต → ไม่บันทึก
        $this->saveShipment($order, ['carrier' => 'flash', 'tracking_number' => 'TH01<script>'])->assertStatus(422);
        $this->saveShipment($order, [
            'carrier' => 'flash', 'tracking_number' => 'TH0123456789A',
            'shipped_on' => now('Asia/Bangkok')->addDays(2)->toDateString(),
        ])->assertStatus(422);

        $this->assertSame('EF582568151TH', $order->fresh()->tracking_number);
    }

    public function test_old_orders_open_and_legacy_shipments_are_backfilled_once(): void
    {
        // คำสั่งซื้อเก่าที่ยังไม่มีข้อมูลจัดส่ง
        $plain = $this->order();
        $this->tracking($plain)->assertOk()
            ->assertJsonPath('tracking.tracking_number', null)
            ->assertJsonCount(1, 'tracking.events');

        // คำสั่งซื้อที่ส่งไปก่อนมีระบบติดตาม (มีแต่ข้อมูลในคำสั่งซื้อ ไม่มีประวัติการจัดส่ง)
        $legacy = $this->order();
        $legacy->forceFill([
            'status' => Order::STATUS_SHIPPED,
            'shipped_at' => now()->addMinutes(5),
            'carrier' => 'kex',
            'tracking_number' => 'SHP1234567890',
            'seller_note' => 'ส่งรอบเช้า',
        ])->save();

        $backfill = require database_path('migrations/2026_11_29_100001_backfill_order_shipment_events.php');
        $backfill->up();
        $backfill->up();

        $this->assertSame(1, $legacy->shipmentEvents()->count());

        $this->tracking($legacy)->assertOk()
            ->assertJsonPath('tracking.latest.title', 'ผู้ขายแจ้งว่าส่งสินค้าแล้ว')
            ->assertJsonPath('tracking.tracking_number', 'SHP1234567890')
            ->assertJsonPath('tracking.link.url', 'https://th.kex-express.com/th/track/?track=SHP1234567890');

        // ร้านแก้เลขที่กรอกผิดได้หลังส่งแล้ว (ยังไม่สำเร็จ)
        $this->saveShipment($legacy, ['carrier' => 'kex', 'tracking_number' => 'SHP1234567891', 'note' => 'ส่งรอบเช้า'])
            ->assertOk()
            ->assertJsonPath('order.status', Order::STATUS_SHIPPED);
    }

    public function test_failed_notification_does_not_lose_saved_shipping(): void
    {
        $order = $this->order();

        Event::listen('eloquent.creating: ' . AppNotification::class, function () {
            throw new RuntimeException('notification service down');
        });

        $this->saveShipment($order, ['carrier' => 'flash', 'tracking_number' => 'TH0123456789A'])
            ->assertOk()
            ->assertJsonPath('changed', true);

        $this->assertSame('TH0123456789A', $order->fresh()->tracking_number);
        $this->assertSame(1, $order->shipmentEvents()->count());
    }
}
