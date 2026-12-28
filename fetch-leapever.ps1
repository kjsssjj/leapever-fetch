# 在 GitHub Actions windows-latest 里运行：
# 1) 跟随官网两个跳转拿到蓝奏云直链   2) 下载 zip 解压
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36'

Write-Host "== step 1: api.leapever.com/signer/downloadLeapever"
$r1 = Invoke-WebRequest -Uri 'https://api.leapever.com/signer/downloadLeapever' -UserAgent $ua -MaximumRedirection 5 -Headers @{Referer='https://leapever.com/'}
$html = $r1.Content
$fid = [regex]::Match($html, "var\s+fid\s*=\s*(\d+)").Groups[1].Value
Write-Host "fid=$fid page_len=$($html.Length)"

Write-Host "== step 2: ajaxm.php downprocess"
$sign = ''
$kd = [regex]::Match($html, "var\s+kd\s*=\s*([0-9a-z]+)").Groups[1].Value
if (-not $kd) { $kd = '1' }
$body = "action=downprocess&sign=$sign&kd=$kd"
$r2 = Invoke-WebRequest -Uri "https://leapever.lanzouw.com/ajaxm.php?file=$fid" -Method Post -Body $body `
  -UserAgent $ua -Headers @{Referer='https://leapever.lanzouw.com/iSgks2twk6te'} -ContentType 'application/x-www-form-urlencoded'
$j = $r2.Content | ConvertFrom-Json
Write-Host "zt=$($j.zt) dom=$($j.dom) url=$($j.url)"
if (-not $j.url) { throw "no url from ajaxm" }
$dl = if ($j.dom) { $j.dom + $j.url } else { "https://developer4.lanrar.com" + $j.url }
Write-Host "== step 3: download $dl"
$out = Join-Path $env:RUNNER_TEMP 'leapever.zip'
Invoke-WebRequest -Uri $dl -UserAgent $ua -Headers @{Referer='https://leapever.lanzouw.com/'} -OutFile $out
$fi = Get-Item $out
Write-Host "downloaded $($fi.Length) bytes"
$b = [System.IO.File]::ReadAllBytes($out)
Write-Host ("first bytes: " + ($b[0..3] -join ','))
if ($b[0] -ne 0x50 -or $b[1] -ne 0x4B) {
  $txt = [System.Text.Encoding]::UTF8.GetString($b, 0, [Math]::Min(400, $b.Length))
  Write-Host $txt
  throw "not a zip"
}
Expand-Archive -Path $out -DestinationPath (Join-Path $env:RUNNER_TEMP 'leapever') -Force
Get-ChildItem -Recurse (Join-Path $env:RUNNER_TEMP 'leapever') | Select-Object FullName, Length | Format-Table -AutoSize
