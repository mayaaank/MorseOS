# MorseOS

**Offline Morse Code Communication Platform for Android**

![Flutter](https://img.shields.io/badge/Flutter-%2302569B.svg?style=for-the-badge&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-%230175C2.svg?style=for-the-badge&logo=dart&logoColor=white)
![BLoC](https://img.shields.io/badge/State%20Management-BLoC-%2300AEEF.svg?style=for-the-badge)

A lightweight, fully offline Flutter application that enables **bidirectional Morse code communication** using only your Android device's hardware: flashlight/audio for transmission and camera/microphone for reception.

MorseOS turns your phone into a complete Morse code station: encode text into Morse, transmit it via flashlight or audio tones, and decode incoming signals in real-time (flashlight signals using the camera or audio tones using the microphone).

---

## 📋 Table of Contents

1. [Key Features](#-key-features)
   - [Transmitter (TX)](#transmitter-tx)
   - [Receiver (RX)](#receiver-rx)
2. [Tech Stack](#-tech-stack)
3. [Prerequisites](#-prerequisites)
4. [Getting Started](#-getting-started)
5. [Architecture & Project Structure](#-architecture--project-structure)
   - [Directory Tree](#directory-tree)
   - [Request & Transmission Lifecycle](#request--transmission-lifecycle)
   - [Camera YUV Processing Pipeline](#camera-yuv-processing-pipeline)
   - [Microphone PCM & Goertzel Pipeline](#microphone-pcm--goertzel-pipeline)
6. [Permissions & Hardware Requirements](#-permissions--hardware-requirements)
7. [Available Scripts](#-available-scripts)
8. [Testing](#-testing)
9. [Deployment & Compilation](#-deployment--compilation)
10. [Troubleshooting & Calibration](#-troubleshooting--calibration)
11. [Contributing](#-contributing)
12. [License](#-license)

---

## ✨ Key Features

### Transmitter (TX)
* **Text-to-Morse Engine:** Real-time conversion of text into Morse code characters with a visual symbol preview.
* **Dual-Channel Output:** Supports transmission via the physical device **Flashlight**, standard **Audio Beep** (700 Hz sine wave), or both concurrently.
* **Adjustable Speed Multiplier:** Speed control slider adjusting scaling from **0.25x** to **3.0x** of standard timing.
* **Timing Engine:** Orchestrates dot, dash, and gap timings aligned with ITU-style ratios (1:3:1:3:7). Note: At the base speed of 1.0x, a dot is 120ms and a dash is 400ms (~3.33 units instead of a pure 3.0x scaling of 360ms) to fit real-world device responsiveness.
* **Live Telemetry & Metrics:** Metrics cards show completion percentage, remaining duration, and total signal counts. Highlighted previews are dynamically driven by active letter position maps.

### Receiver (RX)
* **Dual Reception Channels:** Supports **Light Mode** (camera YUV luminance stream for flashlight pulses) and **Audio Mode** (microphone PCM stream for sound tones).
* **Real-Time Sound Analysis:** Utilizes a custom-built Goertzel filter centered at 700 Hz to process raw 16-bit mono PCM chunks.
* **Adaptive Morse Decoder:** Self-calibrating timing engine featuring an Exponential Moving Average (EMA) algorithm to continuously adjust to sender speed variations and drift.
* **VVV Calibration Sequence:** Dedicated calibration module watching for three standard "VVV" sequences (···─ ···─ ···─) to establish a highly accurate base dot-unit timing before general transmission begins.
* **Visual Telemetry:** Integrated camera viewfinder overlays, real-time audio waveform visualizer (downsampled to 100 points), and a **700 Hz tone confidence** bar in audio mode only (Goertzel spectral ratio). Light mode uses binary hysteresis and does not report graded confidence.
* **Noise Sensitivity Control:** An active sensitivity slider (0.0 to 1.0) allowing manual adjustments of the spectral ratio threshold in noisy environments.
* **Hardware Interlock System (bidirectional):** While a beep/combined tone is sounding, TX locks the mutex and mic open is refused (`mutexHeld`). While the mic stream is open, RX locks the reverse flag and beep/combined TX is refused (torch-only TX still allowed). Leaving the RX tab auto-stops scanning so the mic does not run under the TX tab.
* **Extensible Sharing:** Integrates system share sheets and clipboard tools to instantly copy and forward decoded text.

---

## 🛠️ Tech Stack

MorseOS uses modern Flutter packages configured to run entirely offline without internet dependencies:

* **Dart SDK (`>=3.0.0 <4.0.0`) & Flutter:** Core application platform.
* **flutter_bloc (`^8.1.5`):** Strict, predictable unidirectional state management.
* **equatable (`^2.0.5`):** Enables value-based object comparisons for efficient state emission gates.
* **camera (`^0.12.0+1`):** Low-latency camera preview and YUV image stream frame access.
* **torch_light (`^1.0.0`):** Accesses and toggles the device's physical camera flashlight.
* **record (`^6.2.0`):** Direct 16-bit PCM mono audio stream sampling from the device microphone.
* **just_audio (`^0.9.38`):** Handles precise playback of synthesized audio WAV tones.
* **path_provider (`^2.1.3`):** Resolves local system directories to output temporary WAV beep files.
* **permission_handler (`^11.3.1`):** Unified framework for request and status check gates on hardware permissions.
* **share_plus (`^10.1.2`):** Interface for invoking native Android/iOS system share sheets.
* **google_fonts (`^6.2.1`):** Delivers Inter and JetBrains Mono typography styling.

---

## 📌 Prerequisites

Before setting up the project locally, ensure your development workstation meets the following criteria:

* **Flutter SDK:** Version `3.0.0` or higher installed. Run `flutter --version` to check.
* **Dart SDK:** Version `3.0.0` or higher.
* **Android SDK:** Configured with platform tools and API level 34 tools.
* **Hardware:** A physical Android device connected via ADB. Emulators are *not* recommended because they do not support flashlight control, camera frame streaming, or low-latency microphone recording.

---

## 🚀 Getting Started

Follow these step-by-step instructions to get your local environment running.

### 1. Clone the Repository
Clone the codebase and navigate to the project directory:
```bash
git clone <repository-url>
cd morseos
```

### 2. Fetch Flutter Packages
Run the package manager to fetch and link all dependencies declared in `pubspec.yaml`:
```bash
flutter pub get
```

### 3. Attach Hardware Device
Ensure your physical Android device has **Developer Options** and **USB Debugging** enabled. Verify connection:
```bash
flutter devices
```
*(Your physical phone should be listed in the console output).*

### 4. Run the Application
Compile the code and deploy the debug version of the app to your device:
```bash
flutter run
```

---

## 🏗️ Architecture & Project Structure

MorseOS is designed using a **Feature-First Architecture** with a clean separation between core shared logic and independent feature modules.

### Directory Tree
```bash
lib/
├── app_shell.dart                 # Bottom navigation layout orchestration
├── main.dart                      # Application initialization and entry point
├── core/                          # Shared app foundation
│   ├── constants/
│   │   └── morse_constants.dart   # Timing ratios, ITU standards, maps
│   ├── hardware/
│   │   └── audio_session_mutex.dart # Shared lock/guard for audio resources
│   ├── morse/
│   │   ├── adaptive_morse_decoder.dart # Calibration and decoding state machine
│   │   ├── signal_sample.dart     # Morse signal representation
│   │   └── signal_source.dart     # Abstraction for signal stream inputs
│   └── theme/
│       ├── app_colors.dart        # Color palette definition
│       └── app_theme.dart         # Global ThemeData setup
└── features/                      # Business modules
    ├── transmitter/               # Transmitter feature module
    │   ├── bloc/                  # TX states, events, and BLoC
    │   ├── models/                # TX config models
    │   ├── services/              # Torch toggling and WAV generation service
    │   ├── view/                  # TX screen layout
    │   └── widgets/               # TX metrics, inputs, controls, preview
    └── receiver/                  # Receiver feature module
        ├── bloc/                  # RX states, events, and BLoC
        ├── models/                # RX modes and configurations
        ├── services/              # Camera YUV processor, Mic recorder, Goertzel filter
        ├── view/                  # RX screen layout
        └── widgets/               # Viewfinder, waveform, metrics, confidence bars
```

### Request & Transmission Lifecycle
```
User Text Input
      ↓
[MorseConverter]  ──> Translates text to symbols (. and -) & maps timing (ms)
      ↓
[TransmissionEngine] ──> Manages loops, pauses, and delays
      ↓
[TorchService] / [AudioService] ──> Toggles flashlight API & writes/plays temp WAV beep files
```

### Camera YUV Processing Pipeline
```
[Camera Image Stream (YUV420)]
      ↓
[CameraService] ──> Extracts central crop luminance (Y-plane average)
      ↓
[Hysteresis / Ambient Check] ──> Adaptive baseline (slow EMA) & thresholds (ON: baseline + 22; OFF: baseline - 22)
      ↓
[CameraSignalSource] ──> Converts ON/OFF state transitions into completed [SignalSample]s
      ↓
[AdaptiveMorseDecoder] ──> Performs dot/dash boundary classification & compiles characters/words
      ↓
[ReceiverBloc] ──> Updates Immutable State ──> [ReceiverScreen] UI
```

### Microphone PCM & Goertzel Pipeline
```
[Microphone Audio Stream]
      ↓
[MicrophoneService] ──> Configures 16-bit Mono PCM at 44.1 kHz
      ↓
[AudioDecoderService] ──> Accumulates chunks, extracts downsampled waveform, tracks OFF-state RMS noise floor
      ↓
[GoertzelProcessor] ──> Runs O(N) single-frequency filter at 700 Hz (checks power and spectral ratio)
      ↓
[Debounce State Filter] ──> Requires 2 consecutive ON windows to flip high; 3 consecutive OFF to flip low
      ↓
[SignalSample Output] ──> Sends completed transition blocks to [AdaptiveMorseDecoder] ──> [ReceiverBloc] ──> UI
```

---

## 🔒 Permissions & Hardware Requirements

MorseOS requests permissions dynamically at runtime. The required tags are configured in `android/app/src/main/AndroidManifest.xml` with fallback rules ensuring the app runs on devices lacking specific components:

| Permission | Feature Hook | Purpose | Mandatory |
| :--- | :--- | :--- | :--- |
| `android.permission.CAMERA` | `android.hardware.camera` | Access camera frames for light scanning | No (depends on scan selection) |
| `android.permission.FLASHLIGHT` | `android.hardware.camera.flash` | Toggles device flash during transmitter | No (depends on transmitter mode) |
| `android.permission.RECORD_AUDIO` | `android.hardware.microphone` | Streams mic PCM samples for audio receiver | No (depends on scan selection) |

*Important:* All `uses-feature` entries declare `android:required="false"`. If a device lacks a camera or a microphone, the app remains installable, and the user can still use the opposite features (e.g., audio beep transmitter or flashlight scanning).

---

## 🔧 Available Scripts

Use these standard commands during development:

| Command | Action | Purpose |
| :--- | :--- | :--- |
| `flutter pub get` | Package Resolve | Resolves, downloads, and links external libraries. |
| `flutter run` | Debug Compile | Compiles the app in JIT debug mode and launches it. |
| `flutter analyze` | Static Analysis | Runs Dart analyzer checks on formatting, types, and lints. |
| `flutter test` | Test Suite | Executes all unit and widget tests defined in the `test/` directory. |
| `flutter build apk --release` | Release Build | Compiles a highly-optimized release version of the APK. |
| `flutter clean` | Cache Purge | Deletes build artifacts, temporary directories, and dependencies caches. |

---

## 🧪 Testing

To run the Dart unit tests, verify dependencies are installed and execute:
```bash
flutter test
```
Test files live under `test/`:

| Path | Coverage |
| :--- | :--- |
| `test/morse_test.dart` | Baseline timings, converter smoke, decoder smoke |
| `test/unit/` | Goertzel, mutex class, converter, decoder VVV, confidence emit, mic start results, state models |
| `test/bloc/` | `TransmitterBloc` state transitions via a fake `TransmissionController` |
| `test/integration/` | TX↔RX audio interlock: engine locks mutex during beep; mic returns `mutexHeld` when locked |

Hardware-bound services (camera, mic, torch plugins) stay out of unit tests where possible; inject fakes through the `TransmissionController` seam and lazy audio/mic handles.

---

## 📦 Deployment & Compilation

To compile a production-ready package, clean your workspace first to avoid cache issues:
```bash
flutter clean
flutter pub get
```

### Build APK (splits into CPU architectures: arm64, armeabi-v7a, x86_64)
```bash
flutter build apk --release --split-per-abi
```
The generated split APKs are written to:
* `build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk`
* `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
* `build/app/outputs/flutter-apk/app-x86_64-release.apk`

### Build App Bundle (AAB for Google Play Store upload)
```bash
flutter build appbundle --release
```
The output bundle is written to:
`build/app/outputs/bundle/release/app-release.aab`

---

## 🔍 Troubleshooting & Calibration

### Camera Light Scanning Fails or Flickers
* **Cause:** Harsh ambient light changes or shadows can confuse the light detector.
* **Correction:** Keep your phone steady. The camera uses a central crop region (80×80 pixels). Center the target light source inside the viewfinder reticle.
* **Adaptive Calibration:** Tap the **Calibrate** button while scanning and transmit the VVV sequence (···─ ···─ ···─) to automatically configure timing limits to the sender's speed.

### Sound Tone Receiver Picks Up Ambient Noise
* **Cause:** High background noise (fans, voices, static) raises the broadband energy level.
* **Correction:** Adjust the **Noise Sensitivity Slider** in Audio Mode. Moving it to the right increases the spectral ratio threshold, forcing the Goertzel processor to reject broadband sound and require a cleaner 700 Hz peak.
* **Activity Timeout:** If the room is silent for more than 5 seconds, the receiver enters a low-power mode, skipping 4 out of every 5 processing windows. It automatically resumes full execution (100%) when sound is detected.

### Microphone Scanner Fails to Activate
* **Cause:** The audio resource lock is active, or microphone permission was denied.
* **Correction:** While a **beep** or **combined** tone is active, TX holds the audio mutex — opening the audio receiver returns `mutexHeld`. While the **mic is scanning**, reverse interlock blocks beep/combined TX (status banner: stop RX first); torch-only TX still works. Leaving the RX tab dispatches `ScanStopped` so the mic does not keep running under the TX tab. Permission denial is a separate error message.

---

## 🤝 Contributing

We welcome contributions! Please follow these guidelines:

1. Fork the repository.
2. Create a clean feature branch: `git checkout -b feature/your-awesome-feature`
3. Commit changes with clear, semantic descriptions.
4. Ensure code passes local analysis checks: `flutter analyze`
5. Push to your branch and open a Pull Request.

---

## 📄 License

This project is licensed under the MIT License. See the `LICENSE` file for details.
