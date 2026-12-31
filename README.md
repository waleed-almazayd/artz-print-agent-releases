# Artz Print Agent (Windows x64) — `v2.1.0-dumb-html-setup` (`b37d975`)

ملفات تنزيل وكيل الطباعة الحرارية لويندوز فقط (**لا كود متجر ولا كود مصدري Go ولا بيانات ولا أسرار**).

> **حالة الإرسال:** **قيد الإيقاف المؤقت (HOLD)** حتى الاختبار على Windows 10/11 حقيقي + طابعة USB بعد الافتتاح.

| الملف | الوصف | الحجم (بايت) | SHA-256 |
|---|---|---:|---|
| **`ArtzPrintAgent-Setup.exe`** | مثبّت معالج عربي (`التالي ← إنهاء`) + نسخة احتياطية تلقائية + `1.3.0-design3` مدمجة + **رجوع تلقائي عند الفشل** + اختصار رجوع + إغلاق تلقائي لمنفذ `17777` + استثناء جدار الحماية + 3 محاولات داخلية | `11820544` | `c2ca9c5c7323a92f3e0f7313fc7e5caa0c8a60946b4688cf56dd843fc6a033a7` |
| **`ArtzPrintAgent-Rollback.exe`** | **رجوع فوري بضغطة واحدة** — يعيد `backup\prev\` (إن وجدت) أو `1.3.0-design3` المدمجة (تقبل JSON القديم من `54f3944`) مع حفظ `config.json` والدرج والطابور | `11820544` | `d5eb081472a35ae5e7a3ada27178787c2b8bbad5deb24ccdbcf01de22abc78e0` |
| `ArtzPrintAgent.exe` | وكيل Go المحمول لويندوز x64 (`2.0.0-dumb-html`) | `6600704` | `f3f1b518bdca59774bfd3ad74c6b56765506a0d36867e8b3abac817fbfd7acd2` |
| `artz-print-agent-2.0.0-dumb-html-e87fb6a-win64.zip` | الحزمة الكاملة (`2.0.0-dumb-html`) | `2756923` | `af843cc8b233f6e8a1e0f32bd7dcd533553723bb5b339cfc5b28ca8441981485` |
| `Install-ArtzPrintAgent.cmd` | مثبّت `ps1` (`2.0.0-dumb-html`) | `54644` | `75a02fb6e70230389c81527f4e578bb534704ee343c071bf51099a275d4277ff` |
| `ArtzPrintAgent.ps1` | البديل النصي PowerShell (`2.0.0-dumb-html`) | `30576` | `1c974aeb61338dd91593d0ffa157786dd7f6d206535bebf5bc0c5225aec626a5` |
