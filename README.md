# Artz Print Agent (Windows x64) — `2.0.0-dumb-html` (`9d3d5fa` / `e87fb6a`)

ملفات تنزيل وكيل الطباعة الحرارية لويندوز فقط (**لا كود متجر ولا كود مصدري Go ولا بيانات ولا أسرار**).

الوكيل الآن **طابعة صمّاء (`mode: "html-passthrough"`, `template: "none"`)**: يستقبل HTML جاهزًا من شاشة الكاشير (تصميم ٣ الموحّد، شاملاً جدول الأصناف `الصنف / الكمية / السعر`) ويطبعه كما هو عبر Edge أو Chrome بوضع headless ثم `ESC/POS GS v 0`.

| الملف | الوصف | الحجم (بايت) | SHA-256 |
|---|---|---:|---|
| **`ArtzPrintAgent-Setup.exe`** | **مثبّت GUI حقيقي بضغطة واحدة (موصى به)** — بلا فك ضغط، بلا `cmd`، بلا نافذة سوداء، بلا صلاحيات أدمن، يحفظ `config.json` والدرج والطابور | `8869888` | `d61f736dd851dacda820e82aeb70ee24d1819fcf809956d240fd6808941813e9` |
| `ArtzPrintAgent.exe` | وكيل Go المحمول لويندوز x64 (`2.0.0-dumb-html`) | `6600704` | `f3f1b518bdca59774bfd3ad74c6b56765506a0d36867e8b3abac817fbfd7acd2` |
| `artz-print-agent-2.0.0-dumb-html-e87fb6a-win64.zip` | الحزمة الكاملة (`2.0.0-dumb-html`) | `2756923` | `af843cc8b233f6e8a1e0f32bd7dcd533553723bb5b339cfc5b28ca8441981485` |
| `Install-ArtzPrintAgent.cmd` | مثبّت `ps1` (`2.0.0-dumb-html`) | `54644` | `75a02fb6e70230389c81527f4e578bb534704ee343c071bf51099a275d4277ff` |
| `ArtzPrintAgent.ps1` | البديل النصي PowerShell (`2.0.0-dumb-html`) | `30576` | `1c974aeb61338dd91593d0ffa157786dd7f6d206535bebf5bc0c5225aec626a5` |

## التثبيت أو الترقية بضغطة واحدة (موصى به)
1. نزّل **`ArtzPrintAgent-Setup.exe`** وشغّله بنقرتين.
2. لا يحتاج فك ضغط ولا `cmd` ولا PowerShell ولا صلاحيات مدير (Admin).
3. يوقف أي نسخة قديمة، يثبّت الوكيل بدون نافذة سوداء في `%LOCALAPPDATA%\ArtzPrintAgent\`، يحفظ `config.json` و`queue/` وإعداد الدرج (`drawer`) كما هي عند الترقية، يفعّل التشغيل التلقائي عبر `HKCU\...\Run` (ويزيل مشغّل `.vbs` القديم إن وجد)، يتحقق من `/health`، ويعرض رسالة تأكيد عربية واحدة.

> **ملاحظة SmartScreen:** الملف غير موقّع رقميًا حاليًا (Code Signing). قد يعرض ويندوز تحذير «Windows protected your PC / فتح رغم ذلك» حتى يُوقَّع الملف بشهادة Code Signing موثوقة.

## المتطلبات
- **Microsoft Edge أو Google Chrome** مثبّت على جهاز Windows (يُكتشف تلقائيًا، ويمكن تحديد المسار بـ `ARTZ_BROWSER_BIN`).
- طابعة USB حرارية معرّفة في ويندوز، أو طابعة شبكة `IP:9100`.

## التحقق السريع
افتح `http://127.0.0.1:17777/health` وتأكد من:
- `"version": "2.0.0-dumb-html"`
- `"mode": "html-passthrough"`
- `"template": "none"`
- `"renderer"` يشير لمسار Edge أو Chrome.

**ملاحظة:** يُختبر بالتزامن مع حزمة الأم المحدّثة على **`qa-audit` أولًا** قبل أي نشر على `sl-na.store`.
