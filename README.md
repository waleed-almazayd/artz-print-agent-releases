# Artz Print Agent (Windows x64) — `2.0.0-dumb-html` (`009d120`)

ملفات تنزيل وكيل الطباعة الحرارية لويندوز فقط (**لا كود متجر ولا كود مصدري Go ولا بيانات ولا أسرار**).

| الملف | الوصف | الحجم (بايت) | SHA-256 |
|---|---|---:|---|
| **`ArtzPrintAgent-Setup.exe`** | **مثبّت معالج عربي (`التالي ← إنهاء`) + أيقونة آرتز + إصلاح `/health?fast=1`** | `9010688` | `4bcbf78c0be7be2679ff6373eb83c49882330ee767091b272e63951aacd9bc6c` |
| `ArtzPrintAgent.exe` | وكيل Go المحمول لويندوز x64 (`2.0.0-dumb-html`) | `6600704` | `f3f1b518bdca59774bfd3ad74c6b56765506a0d36867e8b3abac817fbfd7acd2` |
| `artz-print-agent-2.0.0-dumb-html-e87fb6a-win64.zip` | الحزمة الكاملة (`2.0.0-dumb-html`) | `2756923` | `af843cc8b233f6e8a1e0f32bd7dcd533553723bb5b339cfc5b28ca8441981485` |
| `Install-ArtzPrintAgent.cmd` | مثبّت `ps1` (`2.0.0-dumb-html`) | `54644` | `75a02fb6e70230389c81527f4e578bb534704ee343c071bf51099a275d4277ff` |
| `ArtzPrintAgent.ps1` | البديل النصي PowerShell (`2.0.0-dumb-html`) | `30576` | `1c974aeb61338dd91593d0ffa157786dd7f6d206535bebf5bc0c5225aec626a5` |

## التحديثات في `v2.0.1-dumb-html-setup` (`009d120`)
- **`/health?fast=1` غير حاجب** (لا ينتظر Windows Spooler أو طابعة TCP غير متصلة) + حد أقصى `2.5s` لفحص الطابعة في `/health` العادي.
- رفع مهلة فحص المثبّت إلى `5s` لكل طلب / `25s` إجمالًا + كشف الخروج المبكر للعملية فورًا.
- إصلاح تعارض Win32 `CREATE_NO_WINDOW | DETACHED_PROCESS`.
- تسجيل أخطاء البدء والربط في `agent.log` وخطوات التثبيت في `setup.log` وعرض آخر سطور السجل مباشرة عند أي فشل.
