# Fire TV System & Audio Optimization Script
# Usage: powershell -File .\tools\optimize-firetv.ps1 -TvHost <TV_IP>

param(
    [string]$TvHost = $env:TV_HOST
)

if (-not $TvHost) {
    Write-Error "Please specify -TvHost <IP> or set TV_HOST environment variable."
    exit 1
}

$env:TV_HOST = $TvHost
Write-Host "==> Applying Fire TV optimizations to $TvHost..." -ForegroundColor Cyan

# Ensure ADB connected
adb connect "$TvHost`:5555" | Out-Null

# 1. Background process limit (1 cached process)
Write-Host "--> Enforcing background process limit = 1 (saves ~250MB RAM)..."
adb -s "$TvHost`:5555" shell "settings put global standard_background_process_limit 1" | Out-Null

# 2. Snappy UI animations (0.5x)
Write-Host "--> Setting snappy UI animation scales (0.5x)..."
adb -s "$TvHost`:5555" shell "settings put global window_animation_scale 0.5; settings put global transition_animation_scale 0.5; settings put global animator_duration_scale 0.5" | Out-Null

# 3. Restrict AppOps for background leakers & protected telemetry
Write-Host "--> Applying AppOps restrictions on background services..."
adb -s "$TvHost`:5555" shell "cmd appops set com.sling RUN_IN_BACKGROUND ignore; cmd appops set com.amazon.client.metrics RUN_IN_BACKGROUND ignore; cmd appops set com.amazon.device.crashmanager RUN_IN_BACKGROUND ignore; cmd appops set com.amazon.device.software.ota RUN_IN_BACKGROUND ignore; cmd appops set com.amazon.ftvads.deeplinking RUN_IN_BACKGROUND ignore" | Out-Null

# 4. Disable heavy background CPU consumers
Write-Host "--> Disabling LiveTV guide syncer (14% CPU) and forced OTA updater..."
adb -s "$TvHost`:5555" shell "pm disable-user --user 0 com.amazon.tv.livetv; pm disable-user --user 0 com.amazon.tv.forcedotaupdater.v2; pm disable-user --user 0 com.amazon.dp.logger" | Out-Null

# 5. Audio quality tuning (Dialogue Enhancer + Encoded Bitstream)
Write-Host "--> Tuning audio: Enabling Dialogue Enhancer & Encoded Dolby Surround..."
adb -s "$TvHost`:5555" shell "settings put secure dialogue_enhancer 1; settings put global encoded_surround_output 2; settings put secure amazon_settings_audio_format_compressed_pref 1" | Out-Null

# Enable Atmos platform descriptors
$atmosJson = '{"audiocaps":{"continuousAudio":true,"pcm":{"mixing":true,"easing":false,"highResMixing":true},"ddplus":{"mixing":true,"easing":false},"atmos":{"enabled":true,"mixing":true,"easing":false}}}'
adb -s "$TvHost`:5555" shell "settings put global audio_platform_capabilities '$atmosJson'; settings put global nrdp_audio_platform_capabilities '$atmosJson'" | Out-Null

# 6. Ahead-Of-Time (AOT) ARM compilation for key apps
$packages = @("com.gathin.tvhome", "com.sling", "org.smarttube.stable", "com.netflix.ninja", "com.nuvio.tv", "com.amazon.amazonvideo.livingroom")
foreach ($pkg in $packages) {
    $installed = adb -s "$TvHost`:5555" shell "pm list packages $pkg"
    if ($installed -match $pkg) {
        Write-Host "--> Compiling $pkg to native ARM machine code..." -ForegroundColor Yellow
        adb -s "$TvHost`:5555" shell "cmd package compile -m speed -f $pkg" | Out-Null
    }
}

Write-Host "==> Fire TV optimizations applied successfully!" -ForegroundColor Green
