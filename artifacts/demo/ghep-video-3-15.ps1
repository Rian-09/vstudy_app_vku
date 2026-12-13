$ErrorActionPreference = 'Stop'
$ffmpeg = 'C:\Users\kieu dung\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg.Shared_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-9.1-full_build-shared\bin\ffmpeg.exe'
$dir = $PSScriptRoot
$fps = 20

function New-StillClip([string]$inputFile, [double]$seconds, [string]$outputFile, [string]$mode = 'fit') {
    $source = (Resolve-Path (Join-Path $dir $inputFile)).Path
    $target = Join-Path $dir $outputFile
    $frames = [int][Math]::Round($fps * $seconds)
    if ($mode -eq 'logo') {
        & $ffmpeg -y -f lavfi -i "color=c=0x1d2845:s=720x1280:r=$($fps):d=$($seconds)" -loop 1 -framerate $fps -i $source -filter_complex "[1:v]scale=390:350:force_original_aspect_ratio=decrease[logo];[0:v][logo]overlay=(W-w)/2:(H-h)/2,format=yuv420p[v]" -map '[v]' -an -c:v libx264 -preset fast -crf 22 -frames:v $frames $target -loglevel error
    } else {
        & $ffmpeg -y -loop 1 -framerate $fps -i $source -vf "scale=720:1280:force_original_aspect_ratio=$mode,pad=720:1280:(ow-iw)/2:(oh-ih)/2:color=0xF3F0E9,setsar=1,fps=$fps,format=yuv420p" -an -c:v libx264 -preset fast -crf 22 -frames:v $frames $target -loglevel error
    }
    if ($LASTEXITCODE -ne 0) { throw "Không tạo được $outputFile" }
}

function New-VideoClip([string]$inputFile, [double]$start, [double]$seconds, [string]$outputFile, [double]$activeSeconds = 0) {
    $source = (Resolve-Path (Join-Path $dir $inputFile)).Path
    $target = Join-Path $dir $outputFile
    $frames = [int][Math]::Round($fps * $seconds)
    $activeTrim = if ($activeSeconds -gt 0) { ",trim=duration=$activeSeconds" } else { '' }
    $tail = if ($activeSeconds -gt 0) { [Math]::Max(1, $seconds - $activeSeconds) } else { $seconds }
    & $ffmpeg -y -ss $start -i $source -vf "setpts=PTS-STARTPTS,scale=720:1280:force_original_aspect_ratio=decrease,pad=720:1280:(ow-iw)/2:(oh-ih)/2:color=0xF3F0E9,setsar=1,fps=$fps$activeTrim,tpad=stop_mode=clone:stop_duration=$tail,trim=duration=$seconds,format=yuv420p" -frames:v $frames -an -c:v libx264 -preset fast -crf 22 $target -loglevel error
    if ($LASTEXITCODE -ne 0) { throw "Không tạo được $outputFile" }
}

# Độ dài mỗi cảnh căn theo nhịp lời đọc trong voice-over, sau đó giữ logo ở phần kết.
New-StillClip 'final-3.png' 24.68 'scene-01-problem.mp4' 'increase'
New-StillClip '..\..\assets\images\study_logo.png' 13.77 'scene-02-brand.mp4' 'logo'
New-StillClip 'login-screen.png' 15.60 'scene-03-login.mp4' 'decrease'
New-StillClip 'calendar-timetable.png' 20.67 'scene-04-calendar.mp4' 'increase'
New-VideoClip 'calendar-docs.mp4' 20 18.43 'scene-05-documents-download.mp4' 15
New-VideoClip 'raw-interactive.mp4' 15 20.47 'scene-06-quiz.mp4' 15
New-VideoClip 'raw-interactive.mp4' 5 19.66 'scene-07-statistics.mp4' 10
New-VideoClip 'ai-tools.mp4' 3 21.27 'scene-08-ai-tools.mp4' 18
New-StillClip 'admin-login.png' 19.85 'scene-09-admin.mp4' 'decrease'
New-StillClip '..\..\assets\images\study_logo.png' 20.60 'scene-10-endcard.mp4' 'logo'

$sceneList = @(
    'scene-01-problem.mp4', 'scene-02-brand.mp4', 'scene-03-login.mp4',
    'scene-04-calendar.mp4', 'scene-05-documents-download.mp4', 'scene-06-quiz.mp4',
    'scene-07-statistics.mp4', 'scene-08-ai-tools.mp4', 'scene-09-admin.mp4', 'scene-10-endcard.mp4'
)
$concatFile = Join-Path $dir 'concat-3-15.txt'
$sceneList | ForEach-Object { "file '$($_)'" } | Set-Content -Encoding ascii $concatFile
$pictureTrack = Join-Path $dir 'picture-track-3-15.mp4'
& $ffmpeg -y -f concat -safe 0 -i $concatFile -an -c:v libx264 -preset fast -crf 22 -pix_fmt yuv420p -r $fps $pictureTrack -loglevel error
if ($LASTEXITCODE -ne 0) { throw 'Không ghép được các cảnh video.' }

$voice = Join-Path $dir 'voice-3-15-final.mp3'
$output = Join-Path $dir 'vstudy-demo-3-15.mp4'
& $ffmpeg -y -i $pictureTrack -i $voice -filter_complex '[0:v]tpad=stop_mode=clone:stop_duration=2,trim=duration=195[v];[1:a]afade=t=out:st=181:d=2,apad=pad_dur=12,atrim=duration=195[a]' -map '[v]' -map '[a]' -t 195 -c:v libx264 -preset fast -crf 22 -pix_fmt yuv420p -r $fps -c:a aac -b:a 192k -movflags +faststart $output -loglevel error
if ($LASTEXITCODE -ne 0) { throw 'Không ghép được giọng đọc vào video.' }
Write-Output $output
