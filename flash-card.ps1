param(
  [Parameter(Mandatory=$true)][string]$ImagePath
)
# Flash an Armbian raw .img to the X96 Mini SD card.
# Safety: identifies the card by serial 20240418000000 (USB only), refuses disk 0,
# refuses unexpected size, cleans the partition table with diskpart, writes raw,
# then verifies sha256 of the first and last 32 MiB.
$ErrorActionPreference = 'Stop'
$log = Join-Path $PSScriptRoot 'flash.log'
function L($m) { $line = "$(Get-Date -Format o) $m"; Add-Content -Path $log -Value $line; Write-Host $line }

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
L "START image=$ImagePath admin=$isAdmin"
if (-not $isAdmin) { L "FATAL: not elevated"; exit 1 }
if (-not (Test-Path $ImagePath)) { L "FATAL: image not found"; exit 2 }
$img = Get-Item $ImagePath
L "image_bytes=$($img.Length)"

$disk = @(Get-Disk | Where-Object { $_.SerialNumber.Trim() -eq '20240418000000' })
if ($disk.Count -ne 1) { L "FATAL: expected exactly one card with serial 20240418000000, found $($disk.Count)"; exit 3 }
$d = $disk[0]
$n = [int]$d.Number
L "target_disk=$n size=$($d.Size) model=$($d.FriendlyName) bus=$($d.BusType)"
if ($n -eq 0) { L "FATAL: disk 0 is the system disk, refusing"; exit 5 }
if ($d.BusType -ne 'USB') { L "FATAL: target bus is not USB, refusing"; exit 6 }
if ($d.Size -lt 8000000000 -or $d.Size -gt 8300000000) { L "FATAL: unexpected size, refusing"; exit 4 }
if (($img.Length % 512) -ne 0) { L "FATAL: image size not sector aligned"; exit 7 }
if ($img.Length -gt $d.Size) { L "FATAL: image larger than card"; exit 8 }

$dp = "select disk $n`r`nclean`r`nexit`r`n"
$dpFile = Join-Path $env:TEMP "dp_flash_$n.txt"
Set-Content -Path $dpFile -Value $dp -Encoding ASCII
$dpo = (diskpart /s $dpFile 2>&1 | Out-String)
L ("diskpart: " + ($dpo -replace "`r`n", " | "))
Start-Sleep -Seconds 2

$src = [IO.File]::OpenRead($ImagePath)
$dst = New-Object IO.FileStream("\\.\PhysicalDrive$n", [IO.FileMode]::Open, [IO.FileAccess]::Write, [IO.FileShare]::None)
$buf = New-Object byte[] (4MB)
$total = [long]0
$sw = [Diagnostics.Stopwatch]::StartNew()
while (($r = $src.Read($buf, 0, $buf.Length)) -gt 0) {
  $dst.Write($buf, 0, $r)
  $total += $r
  if (($total % (256MB)) -lt $buf.Length) { L ("written={0}MB t={1}s" -f [math]::Round($total/1MB), [math]::Round($sw.Elapsed.TotalSeconds)) }
}
$dst.Flush(); $dst.Close(); $src.Close()
L "WRITE_DONE written=$total t=$([math]::Round($sw.Elapsed.TotalSeconds))s"

function HashRange($fs, $count) {
  $sha = [Security.Cryptography.SHA256]::Create()
  $b = New-Object byte[] (4MB)
  $left = [long]$count
  while ($left -gt 0) {
    $want = [int][Math]::Min($b.Length, $left)
    $r = $fs.Read($b, 0, $want)
    if ($r -le 0) { break }
    $sha.TransformBlock($b, 0, $r, $null, 0) | Out-Null
    $left -= $r
  }
  $sha.TransformFinalBlock(@(), 0, 0) | Out-Null
  return [BitConverter]::ToString($sha.Hash).Replace('-', '').ToLower()
}

$src = [IO.File]::OpenRead($ImagePath)
$dst = New-Object IO.FileStream("\\.\PhysicalDrive$n", [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
try {
  $src.Position = 0; $h1 = HashRange $src (32MB)
  $dst.Position = 0; $h2 = HashRange $dst (32MB)
  L "HEAD_MATCH=$($h1 -eq $h2) src=$h1 dst=$h2"
  $src.Position = $img.Length - 32MB; $t1 = HashRange $src (32MB)
  $dst.Position = $img.Length - 32MB; $t2 = HashRange $dst (32MB)
  L "TAIL_MATCH=$($t1 -eq $t2) src=$t1 dst=$t2"
} finally {
  $dst.Close(); $src.Close()
}
L "ALL_DONE"
