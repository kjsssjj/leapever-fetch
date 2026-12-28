# 在 GitHub Actions windows-latest 上运行：
# 1) 跟随 leapever 官网跳转到蓝奏云页面
# 2) 用真实 Chromium 过蓝奏云的 JS 挑战，拿到 zip 直链
# 3) 下载并解压
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36'
$outDir = Join-Path $env:RUNNER_TEMP 'leapever'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

Write-Host "== step 1: resolve leapever download page"
$r1 = Invoke-WebRequest -Uri 'https://api.leapever.com/signer/downloadLeapever' -UserAgent $ua -MaximumRedirection 5 -Headers @{Referer='https://leapever.com/'}
$html = $r1.Content
$fid = [regex]::Match($html, "var\s+fid\s*=\s*(\d+)").Groups[1].Value
$kd  = [regex]::Match($html, "var\s+kd\s*=\s*([0-9a-z]+)").Groups[1].Value
 if (-not $kd) { $kd = '1' }
$pageUrl = $r1.BaseResponse.RequestMessage.RequestUri.AbsoluteUri
Write-Host "fid=$fid kd=$kd page=$pageUrl"

Write-Host "== step 2: ajaxm downprocess (server side)"
$r2 = Invoke-WebRequest -Uri "https://leapever.lanzouw.com/ajaxm.php?file=$fid" -Method Post -Body "action=downprocess&sign=&kd=$kd" `
  -UserAgent $ua -Headers @{Referer=$pageUrl} -ContentType 'application/x-www-form-urlencoded'
Write-Host $r2.Content
$j = $r2.Content | ConvertFrom-Json
$dl = if ($j.dom) { $j.dom + $j.url } else { $j.url }
Write-Host "dl=$dl"

Write-Host "== step 3: resolve with real browser (JS challenge)"
$ws = Join-Path $env:RUNNER_TEMP 'ws'
New-Item -ItemType Directory -Force -Path $ws | Out-Null
$dlFile = Join-Path $outDir 'leapever.zip'
$js = @"
const pw = require(process.argv[2]);
(async () => {
  const b = await pw.chromium.launch({headless: true});
  const ctx = await b.newContext({acceptDownloads: true, userAgent: '$ua'});
  const p = await ctx.newPage();
  const respP = p.waitForResponse(r => /\.(zip|exe|rar|7z)(\?|$)/i.test(r.url()), {timeout: 90000});
  await p.goto('$dl', {waitUntil: 'domcontentloaded', timeout: 60000}).catch(e => console.log('goto:', e.message));
  const resp = await respP.catch(e => null);
  if (!resp) { console.log('no download response'); await b.close(); process.exit(2); }
  console.log('DOWNLOAD_URL=' + resp.url());
  const buf = await resp.body();
  require('fs').writeFileSync('$dlFile', buf);
  console.log('SAVED ' + buf.length);
  await b.close();
})().catch(e => { console.error(e); process.exit(1); });
"@
Set-Content -Path (Join-Path $ws 'grab.js') -Value $js -Encoding UTF8
Push-Location $ws
npm init -y | Out-Null
npm i playwright@1 --no-audit --no-fund --silent | Out-Null
npx playwright install chromium --silent --no-progress | Out-Null
node grab.js "$ws/node_modules/playwright" 2>&1 | ForEach-Object { Write-Host $_ }
Pop-Location

$fi = Get-Item $dlFile
Write-Host "downloaded $($fi.Length) bytes"
$b = [System.IO.File]::ReadAllBytes($dlFile)
if ($b.Length -lt 1000 -or $b[0] -ne 0x50) { throw "not a zip: $($b[0..3] -join ',')" }
Expand-Archive -Path $dlFile -DestinationPath $outDir -Force
Get-ChildItem -Recurse $outDir | Select-Object FullName, Length | Format-Table -AutoSize
