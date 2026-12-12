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
        .executableTarget(
            name: "QSOStudio",
            dependencies: ["RNNoise", "FTX"],
            path: "Sources/QSOStudio",
            resources: [.process("Resources")],                 // ikona aplikacji (AppIcon.png)
            swiftSettings: [
                // DSP (FFT, wodospad, dekodery) bez optymalizacji jest 10-50× wolniejsze - także w Debug
                .unsafeFlags(["-O"], .when(configuration: .debug))
            ]
        )
    ]
)
