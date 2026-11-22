<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

// ธีมในร้านธีม (ข้อมูลตั้งต้นจาก resources/themes/catalog.json ผ่าน themes:sync)
class Theme extends Model
{
    // หมวดในร้าน (โหมดสว่าง/มืดเป็นการตั้งค่าฟรี ไม่ใช่หมวดสินค้า)
    public const STORE_CATEGORIES = ['cartoon', 'anime', 'game', 'fantasy', 'cute', 'nature'];

    // default = ธีมฟรีในแอป / simple, dark = หมวดเดิมของธีมที่เลิกขายแล้ว (ยังใช้ได้ใน "ธีมของฉัน")
    public const CATEGORIES = ['default', 'cartoon', 'anime', 'game', 'fantasy', 'cute', 'nature', 'simple', 'dark'];

    // active = ขายในร้าน / retired = ซ่อนจากร้าน แต่ผู้ที่มีสิทธิ์ยังใช้ได้
    public const STATUSES = ['active', 'retired'];

    public const SCREENS = ['feed', 'chat', 'shop', 'group', 'profile', 'activity', 'settings', 'components'];

    protected $fillable = [
        'slug',
        'name',
        'description',
        'category',
        'is_free',
        'target_price_thb',
        'supports_light',
        'supports_dark',
        'changes',
        'previews',
        'swatch',
        'current_version',
        'sort_order',
        'status',
        'featured',
        'style',
        'released_at',
    ];

    protected function casts(): array
    {
        return [
            'is_free' => 'boolean',
            'supports_light' => 'boolean',
            'supports_dark' => 'boolean',
            'changes' => 'array',
            'previews' => 'array',
            'swatch' => 'array',
            'featured' => 'boolean',
            'released_at' => 'date',
        ];
    }

    public function versions(): HasMany
    {
        return $this->hasMany(ThemeVersion::class);
    }

    public function products(): HasMany
    {
        return $this->hasMany(ThemeProduct::class);
    }

    public function currentVersion(): ?ThemeVersion
    {
        if ($this->current_version < 1) {
            return null;
        }

        return $this->versions()->where('version', $this->current_version)->first();
    }

    public function productId(string $provider): ?string
    {
        return $this->products->firstWhere('provider', $provider)?->product_id;
    }
}
