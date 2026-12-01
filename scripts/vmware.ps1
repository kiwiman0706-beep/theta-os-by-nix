# Theta OS を VMware Workstation Pro に作る（Windows の PowerShell で）
#
#   irm https://raw.githubusercontent.com/kiwiman0706-beep/theta-os-by-nix/main/scripts/vmware.ps1 | iex
#
# やること：NixOS の ISO を落とす → VM を作る（UEFI・3D・メモリ 8GB・CPU 4・ディスク 80GB・NVMe）→ 起動
#           → VM の画面で 2 行打ってもらう → インストールが終わって電源が切れたら ISO を外して起動し直す
# 変えたいとき：先に $ThetaName / $ThetaMemGB / $ThetaCpus / $ThetaDiskGB / $ThetaDir を決めてから実行

$ErrorActionPreference = "Stop"

$name   = if ($ThetaName)   { $ThetaName }   else { "theta" }
$memGB  = if ($ThetaMemGB)  { $ThetaMemGB }  else { 8 }
$cpus   = if ($ThetaCpus)   { $ThetaCpus }   else { 4 }
$diskGB = if ($ThetaDiskGB) { $ThetaDiskGB } else { 80 }
$vmRoot = if ($ThetaDir)    { $ThetaDir }    else { Join-Path ([Environment]::GetFolderPath("MyDocuments")) "Virtual Machines" }
$isoUrl = "https://channels.nixos.org/nixos-26.05/latest-nixos-minimal-x86_64-linux.iso"
$iso    = Join-Path $env:USERPROFILE "Downloads\nixos-26.05-minimal-x86_64-linux.iso"
$installCmd = "curl -L https://raw.githubusercontent.com/kiwiman0706-beep/theta-os-by-nix/main/scripts/install.sh | sudo sh"

function Say($msg) { Write-Host "`n== $msg" -ForegroundColor Yellow }
# VMware の設定ファイルは BOM なしの UTF-8 で書く（BOM があると 1 行目が読めない）
function Write-Utf8($path, $text) { [IO.File]::WriteAllText($path, $text, (New-Object Text.UTF8Encoding $false)) }

# ── VMware の道具を探す
$vmwDir = @(
    "${env:ProgramFiles(x86)}\VMware\VMware Workstation",
    "$env:ProgramFiles\VMware\VMware Workstation"
) | Where-Object { Test-Path (Join-Path $_ "vmrun.exe") } | Select-Object -First 1
if (-not $vmwDir) { throw "VMware Workstation が見つかりません（vmrun.exe）" }
$vmrun = Join-Path $vmwDir "vmrun.exe"
$vdisk = Join-Path $vmwDir "vmware-vdiskmanager.exe"

$dir = Join-Path $vmRoot $name
$vmx = Join-Path $dir "$name.vmx"

function Test-Running { $list = & $vmrun -T ws list; return ($list -contains (Resolve-Path $vmx).Path) }

if (Test-Path $vmx) {
    if (Test-Running) { throw "VM「$name」が動いています。止めてからもう一度実行してください" }
    Write-Host "`n前に作った VM「$name」があります：$dir" -ForegroundColor Yellow
    $ans = Read-Host "消して作り直しますか？（中身も消えます） [y/N]"
    if ($ans -notmatch '^[yY]') { throw "やめました。別の名前で作るなら `$ThetaName = ""theta2"" を決めてから実行してください" }
    & $vmrun -T ws deleteVM $vmx 2>$null | Out-Null
    if (Test-Path $dir) { Remove-Item -Recurse -Force $dir -ErrorAction SilentlyContinue }
    if (Test-Path $dir) { throw "消せませんでした。VMware のタブで「$name」を閉じてから、もう一度実行してください" }
}

# ── ISO
if (-not (Test-Path $iso)) {
    Say "NixOS の ISO を落とします（約 1.7GB）"
    try {
        Start-BitsTransfer -Source $isoUrl -Destination $iso -DisplayName "NixOS ISO"
    } catch {
        $ProgressPreference = "SilentlyContinue"   # 進み具合の表示を切ると速い
        Invoke-WebRequest -Uri $isoUrl -OutFile $iso -UseBasicParsing
    }
} else {
    Say "ISO はもうあります: $iso"
}

# ── ディスクと VM の設定
Say "VM を作ります: $dir"
New-Item -ItemType Directory -Force -Path $dir | Out-Null
& $vdisk -c -s "${diskGB}GB" -a lsilogic -t 0 (Join-Path $dir "$name.vmdk") | Out-Null
if ($LASTEXITCODE -ne 0) { throw "ディスクを作れませんでした" }

$memMB = [int]$memGB * 1024
$vmxText = @"
.encoding = "UTF-8"
config.version = "8"
virtualHW.version = "20"
displayName = "$name"
guestOS = "other6xlinux-64"
firmware = "efi"
uefi.secureBoot.enabled = "FALSE"
memsize = "$memMB"
numvcpus = "$cpus"
cpuid.coresPerSocket = "$cpus"
mks.enable3d = "TRUE"
svga.graphicsMemoryKB = "8388608"
pciBridge0.present = "TRUE"
pciBridge4.present = "TRUE"
pciBridge4.virtualDev = "pcieRootPort"
pciBridge4.functions = "8"
pciBridge5.present = "TRUE"
pciBridge5.virtualDev = "pcieRootPort"
pciBridge5.functions = "8"
pciBridge6.present = "TRUE"
pciBridge6.virtualDev = "pcieRootPort"
pciBridge6.functions = "8"
pciBridge7.present = "TRUE"
pciBridge7.virtualDev = "pcieRootPort"
pciBridge7.functions = "8"
vmci0.present = "TRUE"
nvme0.present = "TRUE"
nvme0:0.present = "TRUE"
nvme0:0.fileName = "$name.vmdk"
sata0.present = "TRUE"
sata0:1.present = "TRUE"
sata0:1.deviceType = "cdrom-image"
sata0:1.fileName = "$iso"
sata0:1.startConnected = "TRUE"
ethernet0.present = "TRUE"
ethernet0.connectionType = "nat"
ethernet0.virtualDev = "vmxnet3"
ethernet0.addressType = "generated"
usb.present = "TRUE"
ehci.present = "TRUE"
usb_xhci.present = "TRUE"
sound.present = "TRUE"
sound.virtualDev = "hdaudio"
sound.autoDetect = "TRUE"
tools.syncTime = "TRUE"
"@
Write-Utf8 $vmx $vmxText

# ── 起動して、VM の画面で 2 行打ってもらう
Say "VM を起動します"
$out = & $vmrun -T ws start $vmx gui 2>&1
$ok = $false
for ($i = 0; $i -lt 15; $i++) { if (Test-Running) { $ok = $true; break }; Start-Sleep -Seconds 2 }
if (-not $ok) {
    Write-Host ($out | Out-String) -ForegroundColor Red
    throw "VM が起動しませんでした。VMware に出ているエラーの内容を教えてください"
}

Write-Host ""
Write-Host "VM の画面に nixos@nixos:~$ と出たら、画面をクリックして次の 2 行を打ってください：" -ForegroundColor Cyan
Write-Host ""
Write-Host "    sudo loadkeys jp106" -ForegroundColor White
Write-Host "    $installCmd" -ForegroundColor White
Write-Host ""
Write-Host "（1 行目で日本語キーボードの配列になります。英語キーボードなら 1 行目は不要）" -ForegroundColor DarkGray
Write-Host "インストールが終わると VM の電源が自動で切れます。このウィンドウはそのまま待っていてください。" -ForegroundColor Cyan

# ── 電源が切れるのを待つ（インストールの最後に自動で切れる）
while (Test-Running) { Start-Sleep -Seconds 10 }

# ── ISO を外して起動し直す
Say "インストールが終わりました。ISO を外して起動し直します"
$vmxText = [IO.File]::ReadAllText($vmx) -replace '(?m)^sata0:1\.startConnected = .*$', 'sata0:1.startConnected = "FALSE"'
Write-Utf8 $vmx $vmxText
& $vmrun -T ws start $vmx gui 2>&1 | Out-Null

Write-Host ""
Write-Host "ログイン：ユーザー kiwi / パスワード theta（F3 でセッションを選べます。Hyprland を選択）" -ForegroundColor Cyan
Write-Host "入ったら Super+Enter でターミナルを開き、すぐ passwd でパスワードを変えてください。" -ForegroundColor Cyan
Write-Host "テーマは Super+T（SECURED がおすすめ）。" -ForegroundColor Cyan
