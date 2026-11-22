<?php

namespace App\Support;

// =======================================================
// เลขพัสดุ + ลิงก์ไปหน้าติดตามบนเว็บไซต์ทางการของบริษัทขนส่ง
//
// - ตรวจเฉพาะรูปแบบเบื้องต้น (ตัวอักษรอังกฤษ ตัวเลข ขีด) ไม่ได้ตรวจกับบริษัทขนส่งว่ามีเลขนี้จริง
// - ลิงก์สร้างจาก config market.carriers เท่านั้น (ไม่เปิด URL ที่ร้านพิมพ์ / ไม่สร้างลิงก์ให้ "ขนส่งอื่น")
// - ใน URL มีแค่เลขพัสดุ (เข้ารหัสแล้ว) ไม่มีชื่อ ที่อยู่ เบอร์โทร token หรือข้อมูลคำสั่งซื้อ
// =======================================================

class CarrierTracking
{
    // 6–40 ตัว: ตัวอักษรอังกฤษ/ตัวเลข ขึ้นต้นและลงท้ายด้วยตัวอักษรหรือตัวเลข ขีดกลางได้
    public const PATTERN = '/^[A-Z0-9][A-Z0-9\-]{4,38}[A-Z0-9]$/';

    // ตัดช่องว่าง (รวมช่องว่างที่มองไม่เห็นจากการคัดลอก) + ตัวพิมพ์ใหญ่
    public static function normalize(?string $value): ?string
    {
        if ($value === null) {
            return null;
        }

        $clean = strtoupper((string) preg_replace('/[\s\x{200B}-\x{200D}\x{FEFF}]+/u', '', $value));

        return $clean === '' ? null : $clean;
    }

    public static function validFormat(string $number): bool
    {
        return (bool) preg_match(self::PATTERN, $number);
    }

    // ลิงก์ติดตามของบริษัทขนส่ง
    // url = ลิงก์ที่ใส่เลขพัสดุให้แล้ว (prefilled true) หรือหน้าติดตามหลัก (prefilled false → คัดลอกเลขไปวาง)
    // null = บริษัทนี้ไม่มีหน้าติดตามในระบบ (ขนส่งอื่น / ร้านส่งเอง / เรียกรถ)
    public static function link(?string $carrier, ?string $number): ?array
    {
        if ($carrier === null) {
            return null;
        }

        $config = config("market.carriers.{$carrier}");

        if (!is_array($config)) {
            return null;
        }

        $template = $config['tracking_url'] ?? null;
        $home = $config['tracking_home'] ?? null;

        if ($template && $number !== null && self::validFormat($number)) {
            $url = str_replace('{number}', rawurlencode($number), $template);

            if (self::official($url, $template)) {
                return ['url' => $url, 'prefilled' => true, 'hint' => null];
            }
        }

        if ($home && self::official($home, $home)) {
            return [
                'url' => $home,
                'prefilled' => false,
                'hint' => 'เว็บไซต์นี้ไม่รับเลขพัสดุจากลิงก์ คัดลอกเลขพัสดุแล้ววางในช่องค้นหาบนหน้าเว็บ',
            ];
        }

        return null;
    }

    // https + โดเมนเดียวกับที่ตั้งไว้ใน config (กันค่าผิดพลาดจาก config)
    private static function official(string $url, string $configured): bool
    {
        $host = parse_url($url, PHP_URL_HOST);

        return parse_url($url, PHP_URL_SCHEME) === 'https'
            && is_string($host)
            && $host === parse_url($configured, PHP_URL_HOST);
    }
}
