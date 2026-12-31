// swift-tools-version:5.9
import PackageDescription

// QSO Studio - dziennik łączności dla macOS z obsługą wielu radiostacji (Yaesu, Kenwood/Elecraft, Icom CI-V,
// Hamlib rigctld), DX Cluster, POTA, QRZ/HamQTH, LoTW, eQSL, QRZ Logbook, Club Log, HRDLog, Cloudlog.
// Wydzielony z FT710Control: audio USB, FT8/FT4, CW, RTTY, PSK, SSTV, zawody i skop RF działają z każdym radiem;
// bez panelu sterowania FT-710 i pracy zdalnej.
let package = Package(
    name: "QSOStudio",
    platforms: [.macOS(.v13)],
    targets: [
        // RNNoise v0.1.1 (Xiph, licencja BSD) - sieć neuronowa do redukcji szumu w odsłuchu.
        .target(
            name: "RNNoise",
            path: "Sources/RNNoise",
            exclude: ["COPYING", "README.txt"],
            sources: ["src"],
            publicHeadersPath: "include",
            cSettings: [
                .headerSearchPath("src"),
                .unsafeFlags(["-O2"], .when(configuration: .debug))
            ]
        ),
        // libspecbleach v0.5.0 (Luciano Dato, licencja LGPL 2.1) z PFFFT - poziom NR4 redukcji szumu w odsłuchu.
        .target(
            name: "SpecBleach",
            path: "Sources/SpecBleach",
            exclude: ["COPYING", "README.txt", "pffft/LICENSE.txt"],
            sources: ["src", "pffft"],
            publicHeadersPath: "include",
            cSettings: [
                .headerSearchPath("src"),
                .headerSearchPath("pffft"),
                .define("SPECBLEACH_STATIC"),
                .define("PFFFT_STATIC_DEFINE"),
                .unsafeFlags(["-Wno-shorten-64-to-32", "-Wno-#pragma-messages"]),
                .unsafeFlags(["-O2"], .when(configuration: .debug))
            ]
        ),
        // ft8_lib (Kārlis Goba YL3JG, licencja MIT) + warstwa ftxw.c - kodowanie i dekodowanie FT8/FT4.
        .target(
            name: "FTX",
            path: "Sources/FTX",
            exclude: ["LICENSE", "README.txt"],
            sources: ["src"],
            publicHeadersPath: "include",
            cSettings: [
                .headerSearchPath("src"),
                .unsafeFlags(["-Wno-shorten-64-to-32"]),
                .unsafeFlags(["-O2"], .when(configuration: .debug))
            ]
        ),
        // JS8: dekoder i koder emisji JS8Call (na podstawie JS8Call, licencja GPL-3.0); FFT z modułu FTX.
        .target(
            name: "JS8",
            dependencies: ["FTX"],
            path: "Sources/JS8",
            exclude: ["README.txt"],
            sources: ["src"],
            publicHeadersPath: "include",
            cSettings: [
                .headerSearchPath("src"),
                .headerSearchPath("../FTX/src"),
                .unsafeFlags(["-Wno-shorten-64-to-32"]),
                .unsafeFlags(["-O2"], .when(configuration: .debug))
            ]
        ),
        // Wywołania AVAudioEngine, których wyjątki Objective-C zamykałyby program - zamieniane na błędy.
        .target(
            name: "AudioGuard",
            path: "Sources/AudioGuard",
            publicHeadersPath: "include",
            linkerSettings: [.linkedFramework("AVFoundation"), .linkedFramework("AudioToolbox"), .linkedFramework("CoreAudio")]
        ),
        .executableTarget(
            name: "QSOStudio",
            dependencies: ["AudioGuard", "RNNoise", "SpecBleach", "FTX", "JS8"],
            path: "Sources/QSOStudio",
            resources: [.process("Resources")],                 // ikona aplikacji (AppIcon.png)
            swiftSettings: [
                // DSP (FFT, wodospad, dekodery) bez optymalizacji jest 10-50× wolniejsze - także w Debug
                .unsafeFlags(["-O"], .when(configuration: .debug))
            ]
        )
    ]
)
