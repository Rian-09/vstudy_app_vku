$ErrorActionPreference = 'Stop'
$ffmpeg = 'C:\Users\kieu dung\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg.Shared_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-9.1-full_build-shared\bin\ffmpeg.exe'
$dir = $PSScriptRoot

& $ffmpeg -y -ss 0 -i (Join-Path $dir 'vstudy-demo.mp4') -t 5 -vf 'fps=15,scale=720:1280,format=yuv420p' -an -c:v libx264 -preset ultrafast -crf 25 (Join-Path $dir 'part-home.mp4')
& $ffmpeg -y -i (Join-Path $dir 'calendar-docs.mp4') -t 35 -vf 'fps=15,scale=720:1280,format=yuv420p' -an -c:v libx264 -preset ultrafast -crf 25 (Join-Path $dir 'part-calendar-docs.mp4')
& $ffmpeg -y -ss 17 -i (Join-Path $dir 'raw-interactive.mp4') -t 8 -vf 'fps=15,scale=720:1280,format=yuv420p' -an -c:v libx264 -preset ultrafast -crf 25 (Join-Path $dir 'part-quiz.mp4')
& $ffmpeg -y -i (Join-Path $dir 'ai-tools.mp4') -vf 'fps=15,scale=720:1280,format=yuv420p' -an -c:v libx264 -preset ultrafast -crf 25 (Join-Path $dir 'part-ai.mp4')
& $ffmpeg -y -ss 60 -i (Join-Path $dir 'raw-interactive.mp4') -t 3 -vf 'fps=15,scale=720:1280,format=yuv420p' -an -c:v libx264 -preset ultrafast -crf 25 (Join-Path $dir 'part-stats.mp4')

@('file part-home.mp4', 'file part-calendar-docs.mp4', 'file part-quiz.mp4', 'file part-ai.mp4', 'file part-stats.mp4') | Set-Content -Encoding ascii (Join-Path $dir 'concat.txt')
& $ffmpeg -y -f concat -safe 0 -i (Join-Path $dir 'concat.txt') -c:v copy (Join-Path $dir 'picture-track.mp4')
& $ffmpeg -y -i (Join-Path $dir 'picture-track.mp4') -i (Join-Path $dir 'loi-thoai-final.mp3') -map 0:v:0 -map 1:a:0 -c:v copy -c:a aac -b:a 128k -movflags +faststart -shortest (Join-Path $dir 'vstudy-demo-final.mp4')

if ($LASTEXITCODE -ne 0) { throw 'Ghép video thất bại.' }
Write-Output (Join-Path $dir 'vstudy-demo-final.mp4')
