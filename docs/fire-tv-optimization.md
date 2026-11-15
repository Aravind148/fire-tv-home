# Fire TV System & Audio Optimization Guide

> **Tested and verified on real hardware:**
> - **Streaming Stick / Soundbar (1.5 GB RAM):** Amazon Fire TV Stick 4K 1st Gen (`AFTMM`, codename `mantis`) and **TCL Alto 8+ (TS8011) Fire TV 4K Soundbar** running Fire OS 6.7.1.1 (Android 7.1.2 Nougat, API 25).
> - **SoC:** MediaTek MT8695 (Quad-core ARM Cortex-A53 @ 1.7 GHz) + PowerVR GE9215 GPU.

---

## 1. The Hardware Reality: Why Fire TV Sticks Lag

Fire TV sticks feature capable 4K HDR media decoding (MediaTek MT8695), but suffer from severe memory bottlenecks due to only having 1.5 GB of RAM (~1.25 GB usable by Android).

On stock Fire OS 6 with background apps like Netflix (137 MB), SmartTube (92 MB), and Sling (76 MB):
1. **zRAM Swap Saturation:** The 383 MB zRAM partition is routinely **99.98% saturated** (under 100 KB free swap).
2. **Kernel Thrashing (`kswapd0`):** The Linux kernel worker `kswapd0` constantly spins trying to compress and swap memory pages, causing input freezes and dropped frames.
3. **Background CPU Drains:** Daemons like Amazon Live TV Guide (`com.amazon.tv.livetv`) continuously consume **14% continuous CPU** syncing channel data, and Sling TV holds background wake-locks.

---

## 2. Live Before vs. After Optimization Benchmarks

Measured on device using Android's hardware monitors (`dumpsys meminfo`, `dumpsys cpuinfo`, and `dumpsys gfxinfo`):

| Metric | Stock State (Before) | Optimized State (After) | Improvement |
|---|---|---|---|
| **Available RAM (`MemAvailable`)** | **159 MB** (Only ~12% headroom) | **425 MB** | **+266 MB RAM (+2.7x more free memory)** |
| **Physical Free Memory (`MemFree`)** | **89 MB** | **281 MB** | **3.1x more physical free RAM** |
| **zRAM Swap Free** | **56 KB** (99.98% saturated) | **132,796 KB (~130 MB)** | **Swap thrashing eliminated (`kswapd0` idle)** |
| **Live TV Background CPU (`livetv`)** | **14.0% CPU** (72,884 faults) | **0% CPU** (Disabled) | **Killed constant CPU churn** |
| **Audio Server CPU (`audioserver`)** | **19.0% CPU** | **4.0% CPU** | **~15% CPU reclaimed** |
| **Sling Median Frame Time** | Variable (stuttering) | **5 ms** | **Locked 60 FPS playback (budget: 16.6 ms)** |
| **Sling 90th Percentile Frame Time** | >60 ms | **14 ms** | **Smooth UI scrolling with 0 input lag** |
| **Clean Home Screen Median Frame Time** | Variable | **7 ms** | **Instant D-pad home screen navigation** |
| **4K Torrent Video Stream in Nuvio** | N/A | **70%+ CPU Idle** | **Direct E-AC-3 hardware offload (0 dropped frames)** |

---

## 3. The Core Optimizations

### 1. Enforce Background Process Limits
```bash
adb shell settings put global standard_background_process_limit 1
```
*Why:* Prevents Netflix (137 MB), SmartTube (92 MB), and Sling (76 MB) from holding memory simultaneously. The active streaming app gets full RAM headroom.

### 2. Fast UI Animations
```bash
adb shell settings put global window_animation_scale 0.5
adb shell settings put global transition_animation_scale 0.5
adb shell settings put global animator_duration_scale 0.5
```
*Why:* Cuts PowerVR GE9215 GPU animation time in half, making D-pad navigation instant.

### 3. AppOps Restrictions for Background Apps & Protected Telemetry
While Fire OS refuses `pm disable-user` on system-protected packages (SecurityException), AppOps ignores their background execution cleanly:
```bash
# Sling background execution & wakelock lock:
adb shell cmd appops set com.sling RUN_IN_BACKGROUND ignore

# System telemetry & crash daemons:
adb shell cmd appops set com.amazon.client.metrics RUN_IN_BACKGROUND ignore
adb shell cmd appops set com.amazon.device.crashmanager RUN_IN_BACKGROUND ignore
adb shell cmd appops set com.amazon.device.software.ota RUN_IN_BACKGROUND ignore
adb shell cmd appops set com.amazon.ftvads.deeplinking RUN_IN_BACKGROUND ignore
```

### 4. Disable Heavy Background CPU Consumers
```bash
# Disable Live TV channel guide syncer (saves 14% CPU and 46 MB RAM):
adb shell pm disable-user --user 0 com.amazon.tv.livetv

# Disable forced OTA updater (protects custom launcher from being uninstalled by Amazon):
adb shell pm disable-user --user 0 com.amazon.tv.forcedotaupdater.v2

# Disable background logging:
adb shell pm disable-user --user 0 com.amazon.dp.logger
```

### 5. Ahead-Of-Time (AOT) Machine Code Compilation
Compile apps from JIT bytecode to native ARM instructions to eliminate runtime compilation:
```bash
adb shell cmd package compile -m speed -f com.gathin.tvhome
adb shell cmd package compile -m speed -f com.sling
adb shell cmd package compile -m speed -f org.smarttube.stable
adb shell cmd package compile -m speed -f com.netflix.ninja
adb shell cmd package compile -m speed -f com.nuvio.tv
```

---

## 4. Audio & Dolby Bitstream Tuning

To get the best sound quality and speech clarity from the built-in speaker / soundbar setup:

1. **Dialogue Enhancer (Dolby Voice Clarity):**
   ```bash
   adb shell settings put secure dialogue_enhancer 1
   ```
   Isolates speech frequencies (1 kHz – 4 kHz) on 2.1 systems so dialogue is crystal clear over music and explosions.

2. **Surround Output Always Encoded:**
   ```bash
   adb shell settings put global encoded_surround_output 2
   adb shell settings put secure amazon_settings_audio_format_compressed_pref 1
   ```
   Ensures streaming apps feed pure multi-channel Dolby Digital Plus (`E-AC-3`) directly to the hardware offload decoder (`AudioOut_36D` / `AudioOut_395`).

3. **Enable Dolby Atmos Platform Descriptors:**
   ```powershell
   python -c "import subprocess, json; subprocess.run(['adb', 'connect', '<tv-ip>:5555']); d = {'audiocaps': {'continuousAudio': True, 'pcm': {'mixing': True, 'easing': False, 'highResMixing': True}, 'ddplus': {'mixing': True, 'easing': False}, 'atmos': {'enabled': True, 'mixing': True, 'easing': False}}}; s = json.dumps(d, separators=(',', ':')); subprocess.run(['adb', 'shell', 'settings', 'put', 'global', 'audio_platform_capabilities', s]); subprocess.run(['adb', 'shell', 'settings', 'put', 'global', 'nrdp_audio_platform_capabilities', s])"
   ```

---

## 5. Display & Monitor Scaling Reality

* **HDMI Output:** Physical HDMI signal is **3840 x 2160 @ 59.94 Hz (4K60 UHD)** with **12-bit Deep Color** (`persist.sys.open.deepcolor = 12`).
* **Hardware Polyphase Scaler:** MediaTek's video pipeline (`disp_drv_vdp`) upscales 720p/1080p video directly to 4K in silicon with **0% CPU**.
* **Connected to 2K (1440p) PC Monitors:** TV streaming chipsets do not support 1440p VESA computer timings. Monitors like the LG UltraGear automatically perform 4K input downsampling (Super-Sampled Anti-Aliasing), which produces a significantly sharper picture than native 1080p.
