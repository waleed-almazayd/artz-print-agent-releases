param(
  [switch]$Run,
  [switch]$TestPrint,
  [string]$ConfigPath = (Join-Path $env:LOCALAPPDATA 'ArtzPrintAgent\config.json')
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Web.Extensions

$script:BaseDir = Split-Path -Parent $ConfigPath
$script:QueueDir = Join-Path $script:BaseDir 'queue'
$script:DoneDir  = Join-Path $script:BaseDir 'done'
$script:FailDir  = Join-Path $script:BaseDir 'failed'
$script:SeenFile = Join-Path $script:BaseDir 'printed_keys.txt'
$script:LogFile  = Join-Path $script:BaseDir 'agent.log'
$script:LockObj  = New-Object object

foreach ($d in @($script:BaseDir, $script:QueueDir, $script:DoneDir, $script:FailDir)) {
  if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
}

function Write-AgentLog([string]$msg) {
  try {
    $line = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $msg
    Add-Content -LiteralPath $script:LogFile -Value $line -Encoding UTF8
  } catch {}
}

function ConvertTo-PlainObject($v) {
  if ($null -eq $v) { return $null }
  if ($v -is [System.Management.Automation.PSObject]) {
    $base = $v.BaseObject
    if ($null -ne $base -and -not ($base -is [System.Management.Automation.PSCustomObject])) {
      $v = $base
    }
  }
  if ($v -is [string] -or $v -is [char] -or $v -is [bool] -or
      $v -is [int] -or $v -is [long] -or $v -is [double] -or $v -is [decimal] -or
      $v -is [byte] -or $v -is [single] -or $v -is [int16] -or $v -is [uint32] -or $v -is [uint64]) {
    return $v
  }
  if ($v -is [System.Collections.IDictionary]) {
    $ht = @{}
    $id = [System.Collections.IDictionary]$v
    foreach ($k in $id.Keys) {
      $ks = [string]$k
      $ht[$ks] = ConvertTo-PlainObject ($id[$k])
    }
    return $ht
  }
  if ($v -is [System.Collections.IEnumerable]) {
    $arr = New-Object System.Collections.Generic.List[object]
    foreach ($item in $v) {
      [void]$arr.Add((ConvertTo-PlainObject $item))
    }
    return ,$arr.ToArray()
  }
  if ($v -is [System.Management.Automation.PSCustomObject]) {
    $ht = @{}
    foreach ($p in $v.PSObject.Properties) {
      if ($p.MemberType -eq 'NoteProperty' -or $p.MemberType -eq 'Property') {
        $ht[[string]$p.Name] = ConvertTo-PlainObject $p.Value
      }
    }
    return $ht
  }
  return [string]$v
}

function ConvertTo-SafeJson($obj) {
  $plain = ConvertTo-PlainObject $obj
  return ($plain | ConvertTo-Json -Depth 16 -Compress)
}

function Get-Prop($d, [string]$k, $def = $null) {
  if ($null -eq $d) { return $def }
  try {
    if ($d -is [System.Collections.IDictionary]) {
      $id = [System.Collections.IDictionary]$d
      if ($id.Contains($k)) { return $id[$k] }
      return $def
    }
    if ($d.PSObject -and $d.PSObject.Properties[$k]) { return $d.$k }
  } catch {}
  return $def
}

function Resolve-FontScale($val) {
  try {
    if ($null -ne $val) {
      $d = 1.0
      $s = [System.Convert]::ToString($val, [System.Globalization.CultureInfo]::InvariantCulture).Trim()
      if ($s -and [double]::TryParse($s, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$d)) {
        if ($d -eq 1.0 -or $d -eq 1.25 -or $d -eq 1.5) { return $d }
      }
    }
  } catch {}
  return 1.25
}

function Read-AgentConfig {
  if (-not (Test-Path -LiteralPath $ConfigPath)) { throw "Config not found: $ConfigPath" }
  $raw = Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8
  $js = New-Object System.Web.Script.Serialization.JavaScriptSerializer
  $cfg = ConvertTo-PlainObject ($js.DeserializeObject($raw))
  $pVal = Get-Prop $cfg 'port' 17777
  $paperVal = Get-Prop $cfg 'paper' 80
  $cutVal = Get-Prop $cfg 'cut' $true
  $drawerVal = Get-Prop $cfg 'drawer' $false
  $fontScaleVal = Get-Prop $cfg 'fontScale' 1.25
  return @{
    printer   = [string](Get-Prop $cfg 'printer' '')
    token     = [string](Get-Prop $cfg 'token' '')
    port      = $(if ($pVal) { [int]$pVal } else { 17777 })
    paper     = $(if ([int]$paperVal -eq 58) { 58 } else { 80 })
    cut       = $(if ($null -eq $cutVal) { $true } else { [bool]$cutVal })
    drawer    = $(if ($null -eq $drawerVal) { $false } else { [bool]$drawerVal })
    fontScale = (Resolve-FontScale $fontScaleVal)
  }
}

$rawSpoolerCode = @'
using System;
using System.IO;
using System.Runtime.InteropServices;

public static class ArtzRawPrinter {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public class DOCINFOW {
        [MarshalAs(UnmanagedType.LPWStr)] public string pDocName;
        [MarshalAs(UnmanagedType.LPWStr)] public string pOutputFile;
        [MarshalAs(UnmanagedType.LPWStr)] public string pDataType;
    }

    [DllImport("winspool.drv", EntryPoint = "OpenPrinterW", SetLastError = true, CharSet = CharSet.Unicode)]
    public static extern bool OpenPrinter(string src, out IntPtr hPrinter, IntPtr pd);

    [DllImport("winspool.drv", EntryPoint = "ClosePrinter", SetLastError = true)]
    public static extern bool ClosePrinter(IntPtr hPrinter);

    [DllImport("winspool.drv", EntryPoint = "StartDocPrinterW", SetLastError = true, CharSet = CharSet.Unicode)]
    public static extern int StartDocPrinter(IntPtr hPrinter, int level, [In] DOCINFOW di);

    [DllImport("winspool.drv", EntryPoint = "EndDocPrinter", SetLastError = true)]
    public static extern bool EndDocPrinter(IntPtr hPrinter);

    [DllImport("winspool.drv", EntryPoint = "StartPagePrinter", SetLastError = true)]
    public static extern bool StartPagePrinter(IntPtr hPrinter);

    [DllImport("winspool.drv", EntryPoint = "EndPagePrinter", SetLastError = true)]
    public static extern bool EndPagePrinter(IntPtr hPrinter);

    [DllImport("winspool.drv", EntryPoint = "WritePrinter", SetLastError = true)]
    public static extern bool WritePrinter(IntPtr hPrinter, IntPtr pBytes, int dwCount, out int dwWritten);

    public static bool SendRawBytes(string printerName, byte[] bytes, string docName, out int winErr) {
        winErr = 0;
        IntPtr hPrinter = IntPtr.Zero;
        IntPtr pUnmanaged = IntPtr.Zero;
        try {
            if (!OpenPrinter(printerName, out hPrinter, IntPtr.Zero)) {
                winErr = Marshal.GetLastWin32Error();
                return false;
            }
            DOCINFOW di = new DOCINFOW();
            di.pDocName = string.IsNullOrEmpty(docName) ? "Artz Receipt" : docName;
            di.pDataType = "RAW";
            if (StartDocPrinter(hPrinter, 1, di) == 0) {
                winErr = Marshal.GetLastWin32Error();
                return false;
            }
            try {
                if (!StartPagePrinter(hPrinter)) {
                    winErr = Marshal.GetLastWin32Error();
                    return false;
                }
                try {
                    pUnmanaged = Marshal.AllocCoTaskMem(bytes.Length);
                    Marshal.Copy(bytes, 0, pUnmanaged, bytes.Length);
                    int written = 0;
                    if (!WritePrinter(hPrinter, pUnmanaged, bytes.Length, out written) || written != bytes.Length) {
                        winErr = Marshal.GetLastWin32Error();
                        return false;
                    }
                    return true;
                } finally {
                    EndPagePrinter(hPrinter);
                }
            } finally {
                EndDocPrinter(hPrinter);
            }
        } finally {
            if (pUnmanaged != IntPtr.Zero) Marshal.FreeCoTaskMem(pUnmanaged);
            if (hPrinter != IntPtr.Zero) ClosePrinter(hPrinter);
        }
    }
}
'@
Add-Type -TypeDefinition $rawSpoolerCode -Language CSharp

function Get-InstalledPrinterList {
  $list = New-Object System.Collections.Generic.List[string]
  try {
    foreach ($n in [System.Drawing.Printing.PrinterSettings]::InstalledPrinters) {
      $ns = [string]$n
      if (-not [string]::IsNullOrWhiteSpace($ns) -and -not $list.Contains($ns)) {
        [void]$list.Add($ns)
      }
    }
  } catch {}
  try {
    $wmi = Get-CimInstance -ClassName Win32_Printer -ErrorAction Stop
    foreach ($p in $wmi) {
      $ns = [string]$p.Name
      if (-not [string]::IsNullOrWhiteSpace($ns) -and -not $list.Contains($ns)) {
        [void]$list.Add($ns)
      }
    }
  } catch {}
  return ,$list.ToArray()
}

function Normalize-PrinterName([string]$name) {
  if ([string]::IsNullOrWhiteSpace($name)) { return '' }
  $s = $name.Trim().ToLowerInvariant()
  # Strip parenthetical suffixes like "(ZKT)", "(Copy 1)", "(redirected 2)"
  $s = [regex]::Replace($s, '\([^)]*\)', ' ')
  # Collapse whitespace and remove separators so "POS-80C" == "pos 80c" == "pos80c"
  $s = [regex]::Replace($s, '[\s\-_]+', '')
  return $s
}

function Resolve-PrinterName([string]$wanted, [string[]]$installed) {
  $wTrim = $(if ($null -eq $wanted) { '' } else { $wanted.Trim() })
  if ([string]::IsNullOrWhiteSpace($wTrim)) {
    return @{ resolved = ''; match = 'none' }
  }
  foreach ($p in $installed) {
    if ($p.Trim().ToLowerInvariant() -eq $wTrim.ToLowerInvariant()) {
      return @{ resolved = $p; match = 'exact' }
    }
  }
  $wNorm = Normalize-PrinterName $wTrim
  if ($wNorm) {
    foreach ($p in $installed) {
      if ((Normalize-PrinterName $p) -eq $wNorm) {
        return @{ resolved = $p; match = 'normalized' }
      }
    }
    $prefMatches = @($installed | Where-Object { (Normalize-PrinterName $_).StartsWith($wNorm) })
    if ($prefMatches.Count -eq 1) {
      return @{ resolved = $prefMatches[0]; match = 'normalized_prefix' }
    }
    $subMatches = @($installed | Where-Object { (Normalize-PrinterName $_).Contains($wNorm) })
    if ($subMatches.Count -eq 1) {
      return @{ resolved = $subMatches[0]; match = 'normalized_contains' }
    }
  }
  return @{ resolved = ''; match = 'none' }
}

function Test-PrinterOnline([string]$printerName) {
  $installed = Get-InstalledPrinterList
  $res = Resolve-PrinterName -wanted $printerName -installed $installed
  $resolved = [string]$res.resolved
  $matchKind = [string]$res.match
  if (-not $resolved) {
    return @{
      online           = $false
      reason           = 'printer_not_found'
      resolved_printer = ''
      printer_match    = 'none'
      printers         = $installed
    }
  }
  try {
    $safe = $resolved.Replace("'", "''")
    $p = Get-CimInstance -ClassName Win32_Printer -Filter ("Name='" + $safe + "'") -ErrorAction Stop
    if ($p) {
      if ($p.WorkOffline) {
        return @{ online = $false; reason = 'work_offline'; resolved_printer = $resolved; printer_match = $matchKind; printers = $installed }
      }
      # PrinterStatus: 1=Other,2=Unknown,3=Idle,4=Printing,5=Warmup,6=Stopped,7=Offline
      if ($p.PrinterStatus -eq 7 -or $p.PrinterStatus -eq 6) {
        return @{ online = $false; reason = ('status_' + $p.PrinterStatus); resolved_printer = $resolved; printer_match = $matchKind; printers = $installed }
      }
    }
  } catch {
    # InstalledPrinters confirmed the printer exists; allow spooler attempt
  }
  return @{
    online           = $true
    reason           = 'ok'
    resolved_printer = $resolved
    printer_match    = $matchKind
    printers         = $installed
  }
}

function Test-TokenEq([string]$given, [string]$expected) {
  if ([string]::IsNullOrEmpty($expected) -or [string]::IsNullOrEmpty($given)) { return $false }
  $a = [System.Text.Encoding]::UTF8.GetBytes($given)
  $b = [System.Text.Encoding]::UTF8.GetBytes($expected)
  if ($a.Length -ne $b.Length) { return $false }
  $diff = 0
  for ($i = 0; $i -lt $a.Length; $i++) { $diff = $diff -bor ($a[$i] -bxor $b[$i]) }
  return ($diff -eq 0)
}

function Convert-BitmapToEscPosRaster([System.Drawing.Bitmap]$bmp, [bool]$cut, [bool]$drawer) {
  $w = $bmp.Width
  $h = $bmp.Height
  $bytesPerRow = [int][Math]::Ceiling($w / 8.0)
  $ms = New-Object System.IO.MemoryStream
  # ESC @ (Initialize printer)
  $ms.Write([byte[]]@(0x1B, 0x40), 0, 2)
  # Send GS v 0 strips (max 256 rows per strip for cheap USB printer buffers)
  $stripH = 256
  for ($y0 = 0; $y0 -lt $h; $y0 += $stripH) {
    $sh = [Math]::Min($stripH, $h - $y0)
    $xL = [byte]($bytesPerRow -band 0xFF)
    $xH = [byte](($bytesPerRow -shr 8) -band 0xFF)
    $yL = [byte]($sh -band 0xFF)
    $yH = [byte](($sh -shr 8) -band 0xFF)
    $ms.Write([byte[]]@(0x1D, 0x76, 0x30, 0x00, $xL, $xH, $yL, $yH), 0, 8)
    $buf = New-Object byte[] ($bytesPerRow * $sh)
    for ($ry = 0; $ry -lt $sh; $ry++) {
      $y = $y0 + $ry
      $rowOff = $ry * $bytesPerRow
      for ($x = 0; $x -lt $w; $x++) {
        $px = $bmp.GetPixel($x, $y)
        $lum = (0.299 * $px.R) + (0.587 * $px.G) + (0.114 * $px.B)
        if ($lum -lt 168) {
          $byteIdx = $rowOff + [int][Math]::Floor($x / 8)
          $bit = 0x80 -shr ($x -band 7)
          $buf[$byteIdx] = $buf[$byteIdx] -bor [byte]$bit
        }
      }
    }
    $ms.Write($buf, 0, $buf.Length)
  }
  # Feed 4 lines (ESC d 4)
  $ms.Write([byte[]]@(0x1B, 0x64, 0x04), 0, 3)
  # Partial cut (GS V 66 0)
  if ($cut) { $ms.Write([byte[]]@(0x1D, 0x56, 0x42, 0x00), 0, 4) }
  # Cash drawer pulse (ESC p 0 25 250)
  if ($drawer) { $ms.Write([byte[]]@(0x1B, 0x70, 0x00, 0x19, 0xFA), 0, 5) }
  return $ms.ToArray()
}

$script:ResolvedFontName = $null
$script:LastFontName = $null
function Find-BrowserRenderer {
  $envBin = [string]$env:ARTZ_BROWSER_BIN
  if ($envBin -and (Test-Path -LiteralPath $envBin)) { return $envBin }
  $cands = @(
    (Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe'),
    (Join-Path $env:ProgramFiles 'Microsoft\Edge\Application\msedge.exe'),
    (Join-Path ${env:ProgramFiles(x86)} 'Google\Chrome\Application\chrome.exe'),
    (Join-Path $env:ProgramFiles 'Google\Chrome\Application\chrome.exe'),
    (Join-Path $env:LocalAppData 'Microsoft\Edge\Application\msedge.exe'),
    (Join-Path $env:LocalAppData 'Google\Chrome\Application\chrome.exe')
  )
  foreach ($c in $cands) {
    if ($c -and (Test-Path -LiteralPath $c)) { return $c }
  }
  foreach ($n in @('msedge.exe', 'chrome.exe')) {
    $cmd = Get-Command $n -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source) { return $cmd.Source }
  }
  return ''
}

function Render-ReceiptBitmap($job, [int]$paperMm, [double]$fontScale = 1.0) {
  $html = [string](Get-Prop $job 'html' '')
  if (-not $html.Trim()) { throw 'html_required' }
  $bin = Find-BrowserRenderer
  if (-not $bin) { throw 'browser_missing' }
  $width = $(if ($paperMm -eq 58) { 384 } else { 576 })
  $height = [int](Get-Prop $job 'heightPx' 4000)
  if ($height -lt 600) { $height = 600 }
  if ($height -gt 12000) { $height = 12000 }

  $tmpDir = Join-Path $env:TEMP ('artz_html_' + [guid]::NewGuid().ToString('N').Substring(0, 10))
  $profDir = Join-Path $tmpDir 'profile'
  New-Item -ItemType Directory -Path $profDir -Force | Out-Null
  $htmlPath = Join-Path $tmpDir 'receipt.html'
  $pngPath = Join-Path $tmpDir 'receipt.png'
  try {
    [IO.File]::WriteAllText($htmlPath, $html, (New-Object System.Text.UTF8Encoding($false)))
    $uri = ([System.Uri]$htmlPath).AbsoluteUri
    $ok = $false
    foreach ($hFlag in @('--headless=new', '--headless')) {
      $argsList = @(
        $hFlag, '--disable-gpu', '--disable-extensions', '--disable-plugins', '--disable-javascript',
        '--no-first-run', '--no-default-browser-check', '--disable-background-networking', '--disable-sync',
        '--hide-scrollbars', '--force-device-scale-factor=1', '--default-background-color=ffffffff',
        '--host-resolver-rules=MAP * ~NOTFOUND',
        ('--user-data-dir=' + $profDir),
        ('--window-size=' + $width + ',' + $height),
        '--virtual-time-budget=2000',
        ('--screenshot=' + $pngPath),
        $uri
      )
      $p = Start-Process -FilePath $bin -ArgumentList $argsList -NoNewWindow -PassThru
      if ($p.WaitForExit(20000) -and (Test-Path -LiteralPath $pngPath) -and ((Get-Item -LiteralPath $pngPath).Length -gt 0)) {
        $ok = $true
        break
      }
      try { if (-not $p.HasExited) { $p.Kill() } } catch {}
    }
    if (-not $ok) { throw 'browser_render_err' }
    $src = New-Object System.Drawing.Bitmap($pngPath)
    try {
      $sw = $src.Width; $sh = $src.Height
      $lastBlack = -1
      for ($y = 0; $y -lt $sh; $y++) {
        for ($x = 0; $x -lt $sw; $x++) {
          $c = $src.GetPixel($x, $y)
          $lum = 0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B
          if ($lum -lt 168) { $lastBlack = $y; break }
        }
      }
      $outH = $(if ($lastBlack -lt 0) { 16 } else { [Math]::Min($sh, [Math]::Max(16, $lastBlack + 25)) })
      $out = New-Object System.Drawing.Bitmap($width, $outH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
      $g = [System.Drawing.Graphics]::FromImage($out)
      $g.Clear([System.Drawing.Color]::White)
      $g.DrawImage($src, 0, 0, $width, $outH)
      $g.Dispose()
      return $out
    } finally {
      $src.Dispose()
    }
  } finally {
    Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
  }
}

function Test-IdemSeen([string]$key) {
  if ([string]::IsNullOrWhiteSpace($key) -or -not (Test-Path -LiteralPath $script:SeenFile)) { return $false }
  $lines = Get-Content -LiteralPath $script:SeenFile -ErrorAction SilentlyContinue
  return ($lines -contains $key)
}

function Add-IdemSeen([string]$key) {
  if ([string]::IsNullOrWhiteSpace($key)) { return }
  Add-Content -LiteralPath $script:SeenFile -Value $key -Encoding UTF8
  # Trim seen file to last 2000 keys
  try {
    $all = Get-Content -LiteralPath $script:SeenFile
    if ($all.Count -gt 2200) {
      Set-Content -LiteralPath $script:SeenFile -Value ($all[($all.Count - 2000)..($all.Count - 1)]) -Encoding UTF8
    }
  } catch {}
}

function Invoke-PrintJobFile([string]$filePath, $cfg) {
  $js = New-Object System.Web.Script.Serialization.JavaScriptSerializer
  $raw = Get-Content -LiteralPath $filePath -Raw -Encoding UTF8
  $job = ConvertTo-PlainObject ($js.DeserializeObject($raw))
  $idem = [string](Get-Prop $job 'idem' '')
  if ($idem -and (Test-IdemSeen $idem)) {
    Move-Item -LiteralPath $filePath -Destination (Join-Path $script:DoneDir (Split-Path -Leaf $filePath)) -Force
    return @{ ok = $true; dup = $true }
  }
  $st = Test-PrinterOnline $cfg.printer
  if (-not $st.online) {
    return @{ ok = $false; reason = $st.reason }
  }
  $targetPrinter = $(if ($st.resolved_printer) { [string]$st.resolved_printer } else { [string]$cfg.printer })
  $copies = [int](Get-Prop $job 'copies' 1)
  if ($copies -lt 1) { $copies = 1 }
  if ($copies -gt 3) { $copies = 3 }
  $paperJob = [int](Get-Prop $job 'paper' 0)
  $paper = $(if ($paperJob -eq 58) { 58 } elseif ($paperJob -eq 80) { 80 } else { $cfg.paper })
  $cutJob = Get-Prop $job 'cut' $null
  $cut = $(if ($null -eq $cutJob) { $cfg.cut } else { [bool]$cutJob })
  $drawerJob = Get-Prop $job 'drawer' $null
  $drawer = $(if ($null -eq $drawerJob) { $cfg.drawer } else { [bool]$drawerJob })
  $seqJob = [string](Get-Prop $job 'seq' '')

  $fsJob = Get-Prop $job 'fontScale' $null
  $fontScale = $(if ($null -eq $fsJob) { $cfg.fontScale } else { Resolve-FontScale $fsJob })
  $bmp = Render-ReceiptBitmap -job $job -paperMm $paper -fontScale $fontScale
  try {
    for ($i = 0; $i -lt $copies; $i++) {
      $rawBytes = Convert-BitmapToEscPosRaster -bmp $bmp -cut $cut -drawer ($drawer -and ($i -eq 0))
      $errCode = 0
      $ok = [ArtzRawPrinter]::SendRawBytes($targetPrinter, $rawBytes, ('Artz #' + $seqJob), [ref]$errCode)
      if (-not $ok) {
        Write-AgentLog ('PRINT_FAIL printer="' + $targetPrinter + '" win32=' + $errCode + ' file=' + (Split-Path -Leaf $filePath))
        return @{ ok = $false; reason = ('spooler_err_' + $errCode) }
      }
    }
  } finally {
    $bmp.Dispose()
  }
  if ($idem) { Add-IdemSeen $idem }
  Move-Item -LiteralPath $filePath -Destination (Join-Path $script:DoneDir (Split-Path -Leaf $filePath)) -Force
  $usedFont = $(if ($script:LastFontName) { $script:LastFontName } else { Resolve-ReceiptFontName })
  Write-AgentLog ('PRINTED seq=' + $seqJob + ' copies=' + $copies + ' drawer=' + $drawer + ' fontScale=' + $fontScale + ' font="' + $usedFont + '" printer="' + $targetPrinter + '"')
  return @{ ok = $true; dup = $false }
}

function Process-QueueOnce($cfg) {
  [System.Threading.Monitor]::Enter($script:LockObj)
  try {
    $files = Get-ChildItem -LiteralPath $script:QueueDir -Filter '*.json' -ErrorAction SilentlyContinue | Sort-Object Name
    foreach ($f in $files) {
      try {
        $res = Invoke-PrintJobFile -filePath $f.FullName -cfg $cfg
        if (-not $res.ok) { break }
      } catch {
        Write-AgentLog ('QUEUE_ERR file=' + $f.Name + ' err=' + $_.Exception.Message)
        break
      }
    }
  } finally {
    [System.Threading.Monitor]::Exit($script:LockObj)
  }
}

function Save-JobToQueue($jobObj) {
  $id = (Get-Date -Format 'yyyyMMddHHmmssfff') + '_' + ([guid]::NewGuid().ToString('N').Substring(0, 8))
  $tmp = Join-Path $script:QueueDir ($id + '.tmp')
  $dst = Join-Path $script:QueueDir ($id + '.json')
  $jsonText = ConvertTo-SafeJson $jobObj
  Set-Content -LiteralPath $tmp -Value $jsonText -Encoding UTF8
  Move-Item -LiteralPath $tmp -Destination $dst -Force
  return @{ id = $id; path = $dst }
}

function Send-JsonResp($resp, [int]$status, $obj, [string]$origin) {
  $resp.StatusCode = $status
  if ($origin) {
    $resp.Headers.Add('Access-Control-Allow-Origin', $origin)
    $resp.Headers.Add('Vary', 'Origin')
  }
  $resp.Headers.Add('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
  $resp.Headers.Add('Access-Control-Allow-Headers', 'Content-Type, X-Print-Token, Authorization, Idempotency-Key')
  $resp.Headers.Add('Access-Control-Allow-Private-Network', 'true')
  $resp.Headers.Add('Cache-Control', 'no-store')
  if ($status -eq 204) {
    $resp.ContentLength64 = 0
    $resp.OutputStream.Close()
    return
  }
  $bytes = [System.Text.Encoding]::UTF8.GetBytes((ConvertTo-SafeJson $obj))
  $resp.ContentType = 'application/json; charset=utf-8'
  $resp.ContentLength64 = $bytes.Length
  $resp.OutputStream.Write($bytes, 0, $bytes.Length)
  $resp.OutputStream.Close()
}

function Get-AllowedOrigin([string]$reqOrigin) {
  if ([string]::IsNullOrWhiteSpace($reqOrigin)) { return '' }
  if ($reqOrigin -match '^https://[a-zA-Z0-9.-]+(:\d+)?$' -or $reqOrigin -match '^http://(127\.0\.0\.1|localhost)(:\d+)?$') {
    return $reqOrigin
  }
  return ''
}

function New-TestReceiptJob($cfg) {
  $w = $(if ($cfg.paper -eq 58) { 384 } else { 576 })
  $dt = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
  $html = '<!doctype html><html dir="rtl" lang="ar"><head><meta charset="utf-8"><style>body{margin:0;padding:18px;width:' + $w + 'px;box-sizing:border-box;font-family:"Segoe UI",Tahoma,Arial,sans-serif;text-align:center;color:#000;background:#fff}h2{margin:0 0 8px;font-size:24px}p{margin:4px 0;font-size:15px}</style></head><body><h2>Artz Print Agent</h2><p>تم الربط بنجاح (2.0.0-dumb-html)</p><p dir="ltr">' + $dt + '</p><p dir="ltr">' + $cfg.printer + ' · 127.0.0.1:' + $cfg.port + '</p></body></html>'
  return @{
    idem   = 'test_' + ([guid]::NewGuid().ToString('N').Substring(0, 10))
    seq    = 'TEST'
    lang   = 'ar'
    paper  = $cfg.paper
    kind   = 'test'
    html   = $html
    copies = 1
    cut    = $cfg.cut
    drawer = [bool]$cfg.drawer
  }
}

if ($TestPrint) {
  $cfg = Read-AgentConfig
  $job = New-TestReceiptJob $cfg
  $saved = Save-JobToQueue $job
  $res = Invoke-PrintJobFile -filePath $saved.path -cfg $cfg
  Write-Output (ConvertTo-SafeJson $res)
  exit $(if ($res.ok) { 0 } else { 1 })
}

$cfg = Read-AgentConfig
$prefix = 'http://127.0.0.1:' + $cfg.port + '/'
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add($prefix)
$listener.Start()
Write-AgentLog ('STARTED bind=' + $prefix + ' printer="' + $cfg.printer + '" paper=' + $cfg.paper + ' fontScale=' + $cfg.fontScale)

$lastRetry = [DateTime]::UtcNow
try {
  while ($listener.IsListening) {
    $ar = $listener.BeginGetContext($null, $null)
    while (-not $ar.AsyncWaitHandle.WaitOne(1000)) {
      if (([DateTime]::UtcNow - $lastRetry).TotalSeconds -ge 3) {
        $lastRetry = [DateTime]::UtcNow
        try {
          $cfg = Read-AgentConfig
          Process-QueueOnce $cfg
        } catch {
          Write-AgentLog ('RETRY_ERR ' + $_.Exception.Message)
        }
      }
    }
    $ctx = $listener.EndGetContext($ar)
    $req = $ctx.Request
    $resp = $ctx.Response
    $origin = Get-AllowedOrigin $req.Headers['Origin']
    try {
      $cfg = Read-AgentConfig
      if ($req.HttpMethod -eq 'OPTIONS') {
        Send-JsonResp $resp 204 @{} $origin
        continue
      }
      $path = $req.Url.AbsolutePath.TrimEnd('/')
      if ($path -eq '') { $path = '/' }

      if ($req.HttpMethod -eq 'GET' -and $path -eq '/health') {
        $qCount = @(Get-ChildItem -LiteralPath $script:QueueDir -Filter '*.json' -ErrorAction SilentlyContinue).Count
        $pSt = Test-PrinterOnline $cfg.printer
        Send-JsonResp $resp 200 @{
          ok               = $true
          app              = 'artz-print-agent'
          version          = '2.0.0-dumb-html'
          mode             = 'html-passthrough'
          template         = 'none'
          renderer         = (Find-BrowserRenderer)
          bind             = ('127.0.0.1:' + $cfg.port)
          printer          = $cfg.printer
          resolved_printer = [string]$pSt.resolved_printer
          printer_match    = [string]$pSt.printer_match
          printers         = @($pSt.printers)
          paper            = $cfg.paper
          fontScale        = $cfg.fontScale
          printer_online   = [bool]$pSt.online
          printer_status   = [string]$pSt.reason
          queue_pending    = $qCount
        } $origin
        continue
      }

      # Require pairing token on all non-health endpoints
      $tok = [string]$req.Headers['X-Print-Token']
      if (-not $tok) {
        $authH = [string]$req.Headers['Authorization']
        if ($authH.StartsWith('Bearer ')) { $tok = $authH.Substring(7).Trim() }
      }
      if (-not (Test-TokenEq $tok $cfg.token)) {
        Send-JsonResp $resp 401 @{ ok = $false; error = 'unauthorized' } $origin
        continue
      }

      if ($req.HttpMethod -eq 'GET' -and $path -eq '/queue') {
        $files = @(Get-ChildItem -LiteralPath $script:QueueDir -Filter '*.json' -ErrorAction SilentlyContinue | Sort-Object Name)
        Send-JsonResp $resp 200 @{ ok = $true; pending = $files.Count; jobs = @($files | ForEach-Object { $_.BaseName }) } $origin
        continue
      }

      if ($req.HttpMethod -eq 'POST' -and $path -eq '/test') {
        $job = New-TestReceiptJob $cfg
        try {
          $srT = New-Object System.IO.StreamReader($req.InputStream, [System.Text.Encoding]::UTF8)
          $btT = $srT.ReadToEnd()
          $srT.Close()
          if ($btT -and $btT.Trim().StartsWith('{')) {
            $jsT = New-Object System.Web.Script.Serialization.JavaScriptSerializer
            $tObj = ConvertTo-PlainObject ($jsT.DeserializeObject($btT))
            if ($tObj -is [System.Collections.IDictionary]) {
              $td = Get-Prop $tObj 'drawer' $null
              if ($null -ne $td) { $job['drawer'] = [bool]$td }
              $tfs = Get-Prop $tObj 'fontScale' $null
              if ($null -ne $tfs) { $job['fontScale'] = (Resolve-FontScale $tfs) }
            }
          }
        } catch {}
        $saved = Save-JobToQueue $job
        $res = Invoke-PrintJobFile -filePath $saved.path -cfg $cfg
        if ($res.ok) {
          Send-JsonResp $resp 200 @{ ok = $true; queued = $false; id = $saved.id } $origin
        } else {
          Send-JsonResp $resp 202 @{ ok = $true; queued = $true; id = $saved.id; reason = $res.reason } $origin
        }
        continue
      }

      if ($req.HttpMethod -eq 'POST' -and $path -eq '/print') {
        $sr = New-Object System.IO.StreamReader($req.InputStream, [System.Text.Encoding]::UTF8)
        $bodyText = $sr.ReadToEnd()
        $sr.Close()
        $js = New-Object System.Web.Script.Serialization.JavaScriptSerializer
        $js.MaxJsonLength = 8388608
        $jobObj = ConvertTo-PlainObject ($js.DeserializeObject($bodyText))
        if ($null -eq $jobObj -or -not ($jobObj -is [System.Collections.IDictionary])) {
          Send-JsonResp $resp 400 @{ ok = $false; error = 'bad_json' } $origin
          continue
        }
        $htmlIn = [string](Get-Prop $jobObj 'html' '')
        if (-not $htmlIn.Trim()) {
          Send-JsonResp $resp 400 @{ ok = $false; error = 'html_required'; msg_ar = 'الوكيل طابعة صمّاء تستقبل HTML جاهزًا من المتصفح فقط — حدّث شاشة الكاشير' } $origin
          continue
        }
        $idemHdr = [string]$req.Headers['Idempotency-Key']
        $idemCur = [string](Get-Prop $jobObj 'idem' '')
        if ($idemHdr -and -not $idemCur) {
          $jobObj['idem'] = $idemHdr
          $idemCur = $idemHdr
        }
        if ($idemCur -and (Test-IdemSeen $idemCur)) {
          Send-JsonResp $resp 200 @{ ok = $true; dup = $true; queued = $false } $origin
          continue
        }
        $saved = Save-JobToQueue $jobObj
        $res = Invoke-PrintJobFile -filePath $saved.path -cfg $cfg
        if ($res.ok) {
          Send-JsonResp $resp 200 @{ ok = $true; queued = $false; dup = [bool]$res.dup; id = $saved.id } $origin
        } else {
          Send-JsonResp $resp 202 @{ ok = $true; queued = $true; id = $saved.id; reason = $res.reason } $origin
        }
        continue
      }

      Send-JsonResp $resp 404 @{ ok = $false; error = 'not_found' } $origin
    } catch {
      Write-AgentLog ('HTTP_ERR ' + $_.Exception.Message)
      try { Send-JsonResp $resp 500 @{ ok = $false; error = 'agent_error' } $origin } catch {}
    }
  }
} finally {
  try { $listener.Stop(); $listener.Close() } catch {}
  Write-AgentLog 'STOPPED'
}
