# Artz Print Agent (Windows x64) — `2.0.0-dumb-html` (`aca092d`)

ملفات تنزيل وكيل الطباعة الحرارية لويندوز فقط (**لا كود متجر ولا كود مصدري Go ولا بيانات ولا أسرار**).

| الملف | الوصف | الحجم (بايت) | SHA-256 |
|---|---|---:|---|
| **`ArtzPrintAgent-Setup.exe`** | **مثبّت معالج عربي (`التالي ← إنهاء`) + أيقونة + إغلاق تلقائي لأي وكيل على `17777` + استثناء جدار الحماية + `/health?fast=1`** | `9034240` | `a0dbf970b6c1132a9d4a93e69c1c3c62aa133f9fb0c6ea92d58a8d76250d7097` |
| `ArtzPrintAgent.exe` | وكيل Go المحمول لويندوز x64 (`2.0.0-dumb-html`) | `6600704` | `f3f1b518bdca59774bfd3ad74c6b56765506a0d36867e8b3abac817fbfd7acd2` |
| `artz-print-agent-2.0.0-dumb-html-e87fb6a-win64.zip` | الحزمة الكاملة (`2.0.0-dumb-html`) | `2756923` | `af843cc8b233f6e8a1e0f32bd7dcd533553723bb5b339cfc5b28ca8441981485` |
| `Install-ArtzPrintAgent.cmd` | مثبّت `ps1` (`2.0.0-dumb-html`) | `54644` | `75a02fb6e70230389c81527f4e578bb534704ee343c071bf51099a275d4277ff` |
| `ArtzPrintAgent.ps1` | البديل النصي PowerShell (`2.0.0-dumb-html`) | `30576` | `1c974aeb61338dd91593d0ffa157786dd7f6d206535bebf5bc0c5225aec626a5` |

## الجديد في `v2.0.2-dumb-html-setup` (`aca092d`)
1. **إغلاق تلقائي لأي وكيل قديم يحجز المنفذ `17777`** عبر `GetExtendedTcpTable` (سواء كان `ArtzPrintAgent*.exe` من أي مجلد أو `ArtzPrintAgent.ps1` داخل `powershell.exe`/`pwsh.exe`/`wscript.exe`). يرفض المساس بأي برنامج نظام غير مرتبط ويعرض اسمه إن حجز المنفذ.
2. **استثناء Windows Defender Firewall تلقائيًا** (قاعدتان: `dir=in` مقيّدة بـ `127.0.0.1:<port>` و`dir=out` للطابعات الشبكية `TCP/9100`). إذا لم تكن القاعدتان موجودتين يطلب موافقة UAC واحدة عبر نفس ملف المثبّت (`--firewall-only`)؛ وإن رفض المستخدم لا يفشل التثبيت.
3. يشمل كامل إصلاحات `v2.0.1` (`/health?fast=1` غير حاجب + سقف `2.5s` للطباعة + `CREATE_NO_WINDOW` + `agent.log`/`setup.log`).
