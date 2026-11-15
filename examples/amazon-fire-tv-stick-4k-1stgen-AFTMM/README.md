# Amazon Fire TV Stick 4K (1st Gen, 2018 - `AFTMM` / `mantis`) & TCL Alto 8+ Soundbar

> **Hardware Specifications:**
> - **SoC:** MediaTek MT8695 (Quad-core ARM Cortex-A53 @ 1.7 GHz)
> - **GPU:** Imagination PowerVR GE9215 @ 650 MHz
> - **RAM:** 1.5 GB LPDDR4 (~1.25 GB usable by Android)
> - **Storage:** 8 GB eMMC 5.1
> - **OS:** Fire OS 6.7.1.1 (Android 7.1.2 Nougat, API 25)
> - **Applies to:** Amazon Fire TV Stick 4K 1st Gen, and integrated Fire TV soundbars like the **TCL Alto 8+ (TS8011)**.

---

## 1. The Bottleneck: 1.5 GB RAM & zRAM Exhaustion

On stock Fire OS 6, streaming apps like Netflix (`com.netflix.ninja`), Sling TV (`com.sling`), and SmartTube (`org.smarttube.stable`) frequently sit cached simultaneously in the background. Because the device only has 1.5 GB of physical memory:

1. **zRAM Swap Saturation:** The 383 MB zRAM swap partition reaches **99.98% saturation** (under 100 KB free).
2. **Kernel Thrashing (`kswapd0`):** The Linux kernel worker `kswapd0` constantly spins trying to compress and swap memory pages, causing input freezes and dropped frames.
3. **Background CPU Drains:** Daemons like Amazon Live TV Guide (`com.amazon.tv.livetv`) continuously consume **14% CPU** syncing channel data, and Sling TV holds background wake-locks.

---

## 2. Live Before vs. After Benchmarks

Measured on real hardware via `dumpsys meminfo`, `dumpsys cpuinfo`, and `dumpsys gfxinfo`:

| Metric | Stock State (Before) | Optimized State (After) | Improvement |
|---|---|---|---|
| **Available RAM (`MemAvailable`)** | **159 MB** (Only ~12% headroom) | **425 MB** | **+266 MB RAM (+2.7x more free memory)** |
| **Physical Free Memory (`MemFree`)** | **89 MB** | **281 MB** | **3.1x more physical free RAM** |
| **zRAM Swap Free** | **56 KB** (99.98% saturated) | **132,796 KB (~130 MB)** | **Swap thrashing eliminated (`kswapd0` idle)** |
| **Live TV Background CPU (`livetv`)** | **14.0% CPU** (72,884 faults) | **0% CPU** (Disabled) | **Killed constant background CPU churn** |
| **Audio Server CPU (`audioserver`)** | **19.0% CPU** | **4.0% CPU** | **~15% CPU reclaimed** |
| **Sling Median Frame Time** | Variable (stuttering) | **5 ms** | **Locked 60 FPS playback (budget: 16.6 ms)** |
| **Sling 90th Percentile Frame Time** | >60 ms | **14 ms** | **Smooth UI scrolling with 0 input lag** |
| **Clean Home Screen Median Frame Time** | Variable | **7 ms** | **Instant D-pad navigation** |

---

## 3. Core System Optimizations

### 1. Cap Background Processes
```bash
adb shell settings put global standard_background_process_limit 1
```

### 2. Fast UI Animations
```bash
adb shell settings put global window_animation_scale 0.5
adb shell settings put global transition_animation_scale 0.5
adb shell settings put global animator_duration_scale 0.5
```

### 3. AppOps Restrictions for Background Apps & Protected Telemetry
While Fire OS refuses `pm disable-user` on system-protected packages, AppOps ignores their background execution cleanly:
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
