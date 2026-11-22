<?php

use App\Services\Themes\ThemeCatalog;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\Log;

return new class extends Migration
{
    /**
     * ร้านธีมรอบ 2: โหลดแค็ตตาล็อกใหม่จาก resources/themes
     * - เพิ่มธีม แก๊งแมวขี้เล่น / Pixel Adventure / Magic Sword (ชุดไฟล์ v1 + ภาพปก + ภาพหน้าจอสว่าง/มืด + ไอคอนตัวอย่าง)
     * - Ocean Blue / Cosmic Orbit เปลี่ยนเป็น retired (ซ่อนจากร้าน ผู้ที่มีสิทธิ์ยังใช้ได้ใน "ธีมของฉัน")
     * รันซ้ำได้ ไม่ลบธีม/สิทธิ์/ธุรกรรม — ชุดไฟล์ไหนตรวจไม่ผ่านจะข้ามเวอร์ชันนั้น (บันทึก log) ไม่ทำให้ deploy ล้ม
     */
    public function up(): void
    {
        foreach (ThemeCatalog::sync() as $error) {
            Log::warning('Theme catalog sync: ' . $error);
        }
    }

    public function down(): void
    {
        // ข้อมูลแค็ตตาล็อกเท่านั้น
    }
};
