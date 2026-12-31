# Artz Print Agent (Windows x64) — `2.0.0-dumb-html` (`e87fb6a`)

ملفات تنزيل وكيل الطباعة الحرارية لويندوز فقط (**لا كود متجر ولا كود مصدري Go ولا بيانات ولا أسرار**).

الوكيل الآن **طابعة صمّاء (`mode: "html-passthrough"`, `template: "none"`)**: يستقبل HTML جاهزًا من شاشة الكاشير (تصميم ٣ الموحّد، شاملاً جدول الأصناف `الصنف / الكمية / السعر`) ويطبعه كما هو عبر Edge أو Chrome بوضع headless ثم `ESC/POS GS v 0`.

| الملف | الوصف | الحجم (بايت) | SHA-256 |
|---|---|---:|---|
| `ArtzPrintAgent.exe` | وكيل Go المحمول لويندوز x64 (`2.0.0-dumb-html`) | `6600704` | `f3f1b518bdca59774bfd3ad74c6b56765506a0d36867e8b3abac817fbfd7acd2` |
| `artz-print-agent-2.0.0-dumb-html-e87fb6a-win64.zip` | الحزمة الكاملة (`2.0.0-dumb-html`) | `2756923` | `af843cc8b233f6e8a1e0f32bd7dcd533553723bb5b339cfc5b28ca8441981485` |
| `Install-ArtzPrintAgent.cmd` | مثبّت `ps1` (`2.0.0-dumb-html`) | `54644` | `75a02fb6e70230389c81527f4e578bb534704ee343c071bf51099a275d4277ff` |
| `ArtzPrintAgent.ps1` | البديل النصي PowerShell (`2.0.0-dumb-html`) | `30576` | `1c974aeb61338dd91593d0ffa157786dd7f6d206535bebf5bc0c5225aec626a5` |

## المتطلبات
- **Microsoft Edge أو Google Chrome** مثبّت على جهاز Windows (يُكتشف تلقائيًا، ويمكن تحديد المسار بـ `ARTZ_BROWSER_BIN`).
- طابعة USB حرارية معرّفة في ويندوز، أو طابعة شبكة `IP:9100`.

## الترقية على ويندوز (خطوة واحدة بلا إعادة إعداد)
- **مسار `.exe` (الأفضل):** أغلق نافذة الوكيل الحالية ← استبدل **`ArtzPrintAgent.exe` وحده** داخل مجلد الوكيل (مع إبقاء `config.json` و`queue/` كما هما) ← شغّله بنقرتين.
- **مسار `.cmd` / `.ps1`:** شغّل **`Install-ArtzPrintAgent.cmd`** بنقرتين (يحتفظ بـ `config.json` والتوكن والطابعة).

## التحقق السريع
افتح `http://127.0.0.1:17777/health` وتأكد من:
- `"version": "2.0.0-dumb-html"`
- `"mode": "html-passthrough"`
- `"template": "none"`
- `"renderer"` يشير لمسار Edge أو Chrome.

**ملاحظة:** يُختبر بالتزامن مع حزمة الأم المحدّثة على **`qa-audit` أولًا** قبل أي نشر على `sl-na.store`.
