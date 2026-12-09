# ฝากหน้าคั่นกัน /u/1 ขึ้น GitHub Pages (ฟรี) — รันซ้ำเมื่อ launcher เปลี่ยน
# วิธีรัน:  cd D:\Project\CaseMgr-live\launcher ; powershell -ExecutionPolicy Bypass -File .\publish.ps1
#           ระบุเจ้าของอื่น: .\publish.ps1 -Owner <บัญชีหรือองค์กร> · ล็อกอินบัญชีใหม่ก่อน: .\publish.ps1 -New
# (ใช้ได้ทั้ง Windows PowerShell 5.1 และ pwsh 7)
# 8 ธ.ค. 69 (pb1): ใช้ 'Continue' + ตรวจ $LASTEXITCODE เอง — PowerShell 5.1 ถือ stderr ของ gh/git เป็น error
# 9 ธ.ค. 69 (pb2): เดิม push -f จากโฟลเดอร์ launcher ไป "<บัญชีที่ล็อกอิน>/casemgr"
#   (1) ปลายทางผิดเมื่อบัญชีที่ล็อกอินไม่ใช่เจ้าของหน้าคั่น (เจ้าของจริง = องค์กร enterkkcp-ai-pokklong)
#   (2) push -f ลบ .github/workflows (remind.yml · tick-backup.yml = ตัวปลุกสำรองกฎ 14) ที่อยู่เฉพาะใน repo หน้าคั่น
#   → โคลน repo ปลายทางไปโฟลเดอร์ชั่วคราว คัดลอกเฉพาะไฟล์หน้าคั่น แล้ว push ปกติ (ไม่ -f) · ไฟล์อื่นใน repo คงเดิม
param([string]$Owner = 'enterkkcp-ai-pokklong', [switch]$New)
$ErrorActionPreference = 'Continue'
$PSNativeCommandUseErrorActionPreference = $false
function Need($what) { if ($LASTEXITCODE -ne 0) { Write-Host "❌ $what ล้ม (exit $LASTEXITCODE) — หยุด" -ForegroundColor Red; exit 1 } }
if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { Write-Host "❌ ไม่พบ gh (GitHub CLI) — ติดตั้ง: winget install GitHub.cli" -ForegroundColor Red; exit 1 }
$src = $PSScriptRoot
# pb2: ตรวจด้วย gh api user (gh auth status คืน 1 เมื่อมีบัญชีอื่นที่หมดอายุค้างอยู่ แม้บัญชีที่ใช้งานปกติ → เดิมเด้งหน้าล็อกอินเปล่า ๆ)
gh api user --jq .login *> $null
if ($LASTEXITCODE -ne 0 -or $New) { gh auth login --web --git-protocol https; Need 'gh auth login' }
$u = "$(gh api user --jq .login 2>$null)".Trim(); Need 'gh api user'
Write-Host "บัญชี GitHub: $u · ปลายทาง: $Owner/casemgr"
gh repo view "$Owner/casemgr" *> $null
if ($LASTEXITCODE -ne 0) {
  gh repo create "$Owner/casemgr" --public --description "CaseMgr launcher"
  if ($LASTEXITCODE -ne 0) { Write-Host "สร้าง repo ไม่ได้ (ไม่มีสิทธิ์ใน $Owner) → ล็อกอินบัญชีที่มีสิทธิ์: .\publish.ps1 -New" -ForegroundColor Yellow; exit 1 }
}
# pb2: ใช้สิทธิ์ของ gh ส่ง git ตรง ๆ — ไม่เด้งหน้าต่างล็อกอินของ Git Credential Manager (ไม่แตะค่า git ส่วนกลาง)
$env:GIT_TERMINAL_PROMPT = '0'; $env:GCM_INTERACTIVE = 'never'
function G { git -c credential.helper= -c 'credential.helper=!gh auth git-credential' @args }
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("casemgr-launcher-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
G clone -q "https://github.com/$Owner/casemgr.git" $tmp 2>$null
if ($LASTEXITCODE -ne 0 -or -not (Test-Path "$tmp\.git")) { New-Item -ItemType Directory -Force $tmp | Out-Null; git -C $tmp init -q -b main; git -C $tmp remote add origin "https://github.com/$Owner/casemgr.git" }
git -C $tmp checkout -q -B main 2>$null
# ไฟล์หน้าคั่น = ไฟล์ที่อยู่ในโฟลเดอร์ launcher (ไม่รวม .git) · ไฟล์อื่นใน repo ปลายทาง (workflows ฯลฯ) ไม่แตะ
Get-ChildItem $src -Force -File | Where-Object { $_.Name -ne '.git' } | ForEach-Object { Copy-Item $_.FullName (Join-Path $tmp $_.Name) -Force }
git -C $tmp add -A
git -C $tmp diff --cached --quiet
if ($LASTEXITCODE -eq 0) { Write-Host "ไม่มีอะไรเปลี่ยน — หน้าคั่นเป็นรุ่นล่าสุดแล้ว" }
else { git -C $tmp commit -q -m "launcher: sync จาก casemgr-live"; Need 'git commit'; G -C $tmp push -q origin main; Need 'git push' }
gh api -X POST "repos/$Owner/casemgr/pages" -f "source[branch]=main" -f "source[path]=/" *> $null   # เปิด Pages ไว้แล้ว = 409 ปกติ
Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
$url = "https://$($Owner.ToLower()).github.io/casemgr/"
try { Set-Clipboard -Value $url } catch {}
Write-Host ""
Write-Host "✅ หน้าคั่น: $url  (รอ 1–2 นาทีให้ GitHub สร้างหน้า)"
Write-Host "➡ URL นี้อยู่ที่แท็บ 'ตั้งค่า' คอลัมน์ S แถว 'หน้าคั่นกัน /u/1 (URL · ว่าง = ปิด)'"
