#!/usr/bin/env bash
# Fire TV System & Audio Optimization Script
# Usage: ./tools/optimize-firetv.sh <TV_IP>

set -e

TV_HOST="${1:-$TV_HOST}"
if [ -z "$TV_HOST" ]; then
    echo "Usage: $0 <TV_IP> (or set TV_HOST environment variable)"
    exit 1
fi

echo "==> Applying Fire TV optimizations to $TV_HOST..."

# Ensure ADB connected
adb connect "$TV_HOST:5555" >/dev/null 2>&1 || true

# 1. Background process limit (1 cached process)
echo "--> Enforcing background process limit = 1 (saves ~250MB RAM)..."
adb -s "$TV_HOST:5555" shell "settings put global standard_background_process_limit 1" >/dev/null

# 2. Snappy UI animations (0.5x)
echo "--> Setting snappy UI animation scales (0.5x)..."
adb -s "$TV_HOST:5555" shell "settings put global window_animation_scale 0.5; settings put global transition_animation_scale 0.5; settings put global animator_duration_scale 0.5" >/dev/null

# 3. Restrict AppOps for background leakers & protected telemetry
echo "--> Applying AppOps restrictions on background services..."
adb -s "$TV_HOST:5555" shell "cmd appops set com.sling RUN_IN_BACKGROUND ignore; cmd appops set com.amazon.client.metrics RUN_IN_BACKGROUND ignore; cmd appops set com.amazon.device.crashmanager RUN_IN_BACKGROUND ignore; cmd appops set com.amazon.device.software.ota RUN_IN_BACKGROUND ignore; cmd appops set com.amazon.ftvads.deeplinking RUN_IN_BACKGROUND ignore" >/dev/null

# 4. Disable heavy background CPU consumers
echo "--> Disabling LiveTV guide syncer (14% CPU) and forced OTA updater..."
adb -s "$TV_HOST:5555" shell "pm disable-user --user 0 com.amazon.tv.livetv; pm disable-user --user 0 com.amazon.tv.forcedotaupdater.v2; pm disable-user --user 0 com.amazon.dp.logger" >/dev/null 2>&1 || true

# 5. Audio quality tuning (Dialogue Enhancer + Encoded Bitstream)
echo "--> Tuning audio: Enabling Dialogue Enhancer & Encoded Dolby Surround..."
adb -s "$TV_HOST:5555" shell "settings put secure dialogue_enhancer 1; settings put global encoded_surround_output 2; settings put secure amazon_settings_audio_format_compressed_pref 1" >/dev/null

ATMOS_JSON='{"audiocaps":{"continuousAudio":true,"pcm":{"mixing":true,"easing":false,"highResMixing":true},"ddplus":{"mixing":true,"easing":false},"atmos":{"enabled":true,"mixing":true,"easing":false}}}'
adb -s "$TV_HOST:5555" shell "settings put global audio_platform_capabilities '$ATMOS_JSON'; settings put global nrdp_audio_platform_capabilities '$ATMOS_JSON'" >/dev/null

# 6. Ahead-Of-Time (AOT) ARM compilation for key apps
PACKAGES=("com.gathin.tvhome" "com.sling" "org.smarttube.stable" "com.netflix.ninja" "com.nuvio.tv" "com.amazon.amazonvideo.livingroom")
for PKG in "${PACKAGES[@]}"; do
    INSTALLED=$(adb -s "$TV_HOST:5555" shell "pm list packages $PKG" 2>/dev/null || true)
    if [[ "$INSTALLED" == *"$PKG"* ]]; then
        echo "--> Compiling $PKG to native ARM machine code..."
        adb -s "$TV_HOST:5555" shell "cmd package compile -m speed -f $PKG" >/dev/null
    fi
done

echo "==> Fire TV optimizations applied successfully!"
