param([Parameter(Mandatory=$true)][string]$ImagePath)

$log = "C:\Users\voklo\Desktop\Hermes\x96mini-armbian-build\flash.log"
function L($m) { $line = "$(Get-Date -Format o) $m"; Write-Host $line; Add-Content -Path $log -Value $line }
L "START image=$ImagePath"

if (-not (Test-Path $ImagePath)) { L "FATAL: image not found"; exit 2 }
$img = Get-Item $ImagePath
L "image_bytes=$($img.Length)"

# Identify target by serial + exact size, never by drive letter alone.
$disk = Get-Disk | Where-Object { $_.SerialNumber.Trim() -eq '20240418000000' }
if (-not $disk) { L "FATAL: target disk serial 20240418000000 not found"; exit 3 }
$n = $disk.Number
L "target_disk=$n size=$($disk.Size) model=$($disk.FriendlyName)"
if ($disk.Size -ne 8165261312) { L "FATAL: size mismatch, refusing"; exit 4 }
if ($n -eq 0) { L "FATAL: disk 0 is the system disk, refusing"; exit 5 }

$dp = "select disk $n`nclean`noffline disk`nexit"
$dp | diskpart | Out-Null
L "diskpart clean/offline done"

$src = [IO.File]::OpenRead($ImagePath)
$dst = New-Object IO.FileStream("\\.\PhysicalDrive$n", [IO.FileMode]::Open, [IO.FileAccess]::Write, [IO.FileShare]::None)
$buf = New-Object byte[] (4MB)
$total = [long]0
while (($r = $src.Read($buf, 0, $buf.Length)) -gt 0) {
    $dst.Write($buf, 0, $r)
    $total += $r
    if (($total % (256MB)) -lt $buf.Length) { L "written=$total" }
}
$src.Close(); $dst.Flush(); $dst.Close()
L "DONE written=$total"
