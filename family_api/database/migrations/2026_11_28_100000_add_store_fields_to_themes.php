<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * ร้านธีมแบบเน้นภาพ: ธีมเด่น / แนวทางของธีม / วันที่วางขาย (ใช้เรียง "ธีมมาใหม่" ตามข้อมูลจริง)
     * คอลัมน์ใหม่เท่านั้น ไม่แตะธีม/สิทธิ์/ธุรกรรมเดิม / รันซ้ำได้
     */
    public function up(): void
    {
        Schema::table('themes', function (Blueprint $table) {
            if (!Schema::hasColumn('themes', 'featured')) {
                $table->boolean('featured')->default(false);
            }

            if (!Schema::hasColumn('themes', 'style')) {
                $table->text('style')->nullable();
            }

            if (!Schema::hasColumn('themes', 'released_at')) {
                $table->date('released_at')->nullable();
            }
        });
    }

    public function down(): void
    {
        Schema::table('themes', function (Blueprint $table) {
            foreach (['featured', 'style', 'released_at'] as $column) {
                if (Schema::hasColumn('themes', $column)) {
                    $table->dropColumn($column);
                }
            }
        });
    }
};
