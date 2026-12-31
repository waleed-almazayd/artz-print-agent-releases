# Artz Print Agent (Windows x64) — `2.0.0-dumb-html` (`74ec7d5`)

ملفات تنزيل وكيل الطباعة الحرارية لويندوز فقط (**لا كود متجر ولا كود مصدري Go ولا بيانات ولا أسرار**).

| الملف | الوصف | الحجم (بايت) | SHA-256 |
|---|---|---:|---|
| **`ArtzPrintAgent-Setup.exe`** | **مثبّت بضغطة واحدة (`التالي ← إنهاء`) + إغلاق تلقائي لأي وكيل على `17777` + استثناء جدار الحماية + إعادة محاولة داخلية (3 محاولات) + أيقونة** | `9036288` | `a24da93b7bb2c66026e37b6e68033a5d9e5a9e55daf83c826017687da82aa9a4` |
| `ArtzPrintAgent.exe` | وكيل Go المحمول لويندوز x64 (`2.0.0-dumb-html`) | `6600704` | `f3f1b518bdca59774bfd3ad74c6b56765506a0d36867e8b3abac817fbfd7acd2` |
| `artz-print-agent-2.0.0-dumb-html-e87fb6a-win64.zip` | الحزمة الكاملة (`2.0.0-dumb-html`) | `2756923` | `af843cc8b233f6e8a1e0f32bd7dcd533553723bb5b339cfc5b28ca8441981485` |
| `Install-ArtzPrintAgent.cmd` | مثبّت `ps1` (`2.0.0-dumb-html`) | `54644` | `75a02fb6e70230389c81527f4e578bb534704ee343c071bf51099a275d4277ff` |
| `ArtzPrintAgent.ps1` | البديل النصي PowerShell (`2.0.0-dumb-html`) | `30576` | `1c974aeb61338dd91593d0ffa157786dd7f6d206535bebf5bc0c5225aec626a5` |

## الجديد في `v2.0.3-dumb-html-setup` (`74ec7d5`)
- **إعادة محاولة داخلية تلقائية (3 محاولات × 20 ثانية)** مع تنظيف المنفذ `17777` وتأخير متدرج (`1.5s / 3s`) بدل الفشل الفوري.
- إغلاق تلقائي لأي وكيل قديم (عملية `ArtzPrintAgent*.exe` أو مالك المنفذ `17777` عبر `GetExtendedTcpTable`).
- استثناء Windows Defender Firewall تلقائيًا (`127.0.0.1:<port>` دخول + `TCP` خروج).
- `/health?fast=1` غير حاجب + `agent.log` و`setup.log` للتشخيص الفوري.
