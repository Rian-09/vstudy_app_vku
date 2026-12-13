$ErrorActionPreference = 'Stop'

$adb = 'C:\Users\kieu dung\AppData\Local\Android\sdk\platform-tools\adb.exe'
$rawVideo = '/sdcard/vstudy-demo.mp4'
$duration = 0

function Tap([int]$x, [int]$y) {
  & $adb shell input tap $x $y
  if ($LASTEXITCODE -ne 0) { throw "Không gửi được thao tác chạm ($x,$y)." }
}

function PressBack {
  & $adb shell input keyevent 4
  if ($LASTEXITCODE -ne 0) { throw 'Không gửi được thao tác quay lại.' }
}

$devices = & $adb devices
if (($devices -join "`n") -notmatch 'emulator-5554\s+device') {
  throw 'Không tìm thấy emulator-5554 đang chạy.'
}

# Return to the home tab before the capture begins.
PressBack
Start-Sleep -Milliseconds 500
Tap 360 1158
Start-Sleep -Seconds 2

# Android screenrecord captures video only; narration is muxed in afterwards.
$capture = Start-Process -FilePath $adb -ArgumentList @('shell', 'screenrecord', '--time-limit', "$duration", $rawVideo) -WindowStyle Hidden -PassThru
Start-Sleep -Milliseconds 1200

# Opening and working through the Quiz: open subject, exam, start, select B, check answer.
Tap 360 1158
Start-Sleep -Seconds 2
Tap 216 1158
Start-Sleep -Seconds 2
Tap 170 1050
Start-Sleep -Seconds 2
& $adb shell input swipe 350 1020 350 500 500
Start-Sleep -Seconds 1
Tap 300 850
Start-Sleep -Seconds 2
Tap 300 1020
Start-Sleep -Seconds 2
Tap 350 750
Start-Sleep -Seconds 1
Tap 340 1022
Start-Sleep -Seconds 4

# Calendar: show scan sources, then add a clearly labelled demo study session.
Tap 70 1158
Start-Sleep -Seconds 2
Tap 438 330
Start-Sleep -Seconds 2
PressBack
Start-Sleep -Seconds 1
Tap 580 330
Start-Sleep -Seconds 1
Tap 300 310
& $adb shell input text 'Demo%ssession'
Tap 300 510
& $adb shell input text 'Triet%shoc'
PressBack
Start-Sleep -Milliseconds 500
Tap 560 1170
Start-Sleep -Seconds 5

# Show learning statistics.
Tap 505 1158
Start-Sleep -Seconds 6

# Search and open a study document, then use the download control.
Tap 647 1158
Start-Sleep -Seconds 3
Tap 320 215
& $adb shell input text 'Triet%shoc'
& $adb shell input keyevent 66
Start-Sleep -Seconds 3
Tap 200 950
Start-Sleep -Seconds 12
Tap 165 245
Start-Sleep -Seconds 4

# Open the document AI summary flow and let its real response/error state render.
Tap 544 105
Start-Sleep -Seconds 18

& $adb shell pkill -INT screenrecord
Start-Sleep -Seconds 2
$capture.WaitForExit(10000) | Out-Null
if (-not $capture.HasExited) { throw 'Không dừng được screenrecord sau demo.' }

& $adb pull $rawVideo artifacts/demo/raw-screen.mp4
if ($LASTEXITCODE -ne 0) { throw 'Không tải được video quay màn hình từ emulator.' }
