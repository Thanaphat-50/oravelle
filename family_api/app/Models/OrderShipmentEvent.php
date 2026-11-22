<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

// =======================================================
// ประวัติการจัดส่งของคำสั่งซื้อ (ข้อมูลจริงจากการกระทำในแอปเท่านั้น)
//
// ตอนนี้แหล่งข้อมูลมีแค่ร้านค้า (seller) — ยังไม่มีสถานะจากบริษัทขนส่งอัตโนมัติ
// ห้ามสร้างเหตุการณ์ "ถึงศูนย์คัดแยก / กำลังนำส่ง / ส่งสำเร็จ" เองตามเวลาที่ผ่านไป
// source = carrier เตรียมไว้สำหรับต่อ API ขนส่งภายหลัง (ต้องมี external_id กันซ้ำ)
// =======================================================

class OrderShipmentEvent extends Model
{
    public const TYPE_TRACKING_ADDED = 'tracking_added';
    public const TYPE_INFO_ADDED = 'info_added';
    public const TYPE_UPDATED = 'shipping_updated';
    public const TYPE_SHIPPED = 'shipped';

    public const SOURCE_SELLER = 'seller';
    public const SOURCE_BUYER = 'buyer';
    public const SOURCE_SYSTEM = 'system';
    public const SOURCE_CARRIER = 'carrier';

    // ชื่อช่องที่ลูกค้าเห็นเมื่อร้านแก้ข้อมูล
    public const FIELD_LABELS = [
        'carrier' => 'บริษัทขนส่ง',
        'carrier_name' => 'บริษัทขนส่ง',
        'tracking_number' => 'เลขพัสดุ',
        'shipped_on' => 'วันที่ส่ง',
        'note' => 'ข้อความจากร้าน',
    ];

    protected $fillable = [
        'order_id',
        'type',
        'source',
        'actor_id',
        'carrier',
        'carrier_name',
        'tracking_number',
        'shipped_on',
        'note',
        'changes',
        'external_id',
        'occurred_at',
    ];

    protected $casts = [
        'shipped_on' => 'date:Y-m-d',
        'changes' => 'array',
        'occurred_at' => 'datetime',
    ];

    public function order()
    {
        return $this->belongsTo(Order::class);
    }

    public static function sourceLabel(string $source): string
    {
        return match ($source) {
            self::SOURCE_SELLER => 'ร้านค้า',
            self::SOURCE_BUYER => 'ลูกค้า',
            self::SOURCE_CARRIER => 'บริษัทขนส่ง',
            default => 'ระบบคำสั่งซื้อ',
        };
    }

    public static function carrierLabelOf(?string $carrier, ?string $carrierName): ?string
    {
        if ($carrier === null) {
            return null;
        }

        if ($carrier === 'other' && filled($carrierName)) {
            return $carrierName;
        }

        return config("market.carriers.{$carrier}.label", $carrier);
    }

    // สิ่งที่ลูกค้าเห็นในประวัติการจัดส่ง (ไม่มีรหัสผู้ใช้ / ค่าเดิม / ข้อมูลภายใน)
    public function timelinePayload(bool $handover): array
    {
        return [
            'type' => $this->type,
            'title' => match ($this->type) {
                self::TYPE_TRACKING_ADDED => 'ผู้ขายเพิ่มเลขพัสดุแล้ว',
                self::TYPE_INFO_ADDED => 'ผู้ขายเพิ่มข้อมูลการจัดส่ง',
                self::TYPE_UPDATED => 'ผู้ขายแก้ไขข้อมูลการจัดส่ง',
                self::TYPE_SHIPPED => $handover ? 'ผู้ขายแจ้งว่าส่งมอบสินค้าแล้ว' : 'ผู้ขายแจ้งว่าส่งสินค้าแล้ว',
                default => 'อัปเดตการจัดส่ง',
            },
            'carrier_label' => self::carrierLabelOf($this->carrier, $this->carrier_name),
            'tracking_number' => $this->tracking_number,
            'shipped_on' => $this->shipped_on?->toDateString(),
            // แก้อะไรบ้าง (ชื่อช่องเท่านั้น)
            'changed' => collect($this->changes['fields'] ?? [])
                ->map(fn (string $field) => self::FIELD_LABELS[$field] ?? null)
                ->filter()
                ->unique()
                ->values()
                ->all(),
            'source' => $this->source,
            'source_label' => self::sourceLabel($this->source),
            'at' => $this->occurred_at,
        ];
    }
}
