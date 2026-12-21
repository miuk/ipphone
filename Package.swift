// swift-tools-version: 6.2

import PackageDescription
import Foundation

let pjLibraryDirectory = "/opt/homebrew/opt/pjproject/lib"

// Homebrew's archive names include the Darwin version used to build PJSIP.
// Read that suffix from the installed pjsua archive instead of pinning an OS version.
func installedPJLibraries() -> [String] {
    let files: [String]
    do {
        files = try FileManager.default.contentsOfDirectory(atPath: pjLibraryDirectory)
    } catch {
        fatalError("Cannot read PJSIP libraries at \(pjLibraryDirectory). Run `brew install pjproject`. \(error)")
    }
    let archives = files.filter { $0.hasPrefix("libpjsua-") && $0.hasSuffix(".a") }.sorted()
    guard archives.count == 1, let archive = archives.first else {
        fatalError("Expected one libpjsua-*.a in \(pjLibraryDirectory), found: \(archives)")
    }
    let suffix = String(archive.dropFirst("libpjsua".count).dropLast(".a".count))
    let libraries = [
        "pjsua", "pjsip-ua", "pjsip-simple", "pjsip",
        "pjmedia-codec", "pjmedia-videodev", "pjmedia-audiodev", "pjmedia",
        "pjnath", "pjlib-util", "pj", "srtp", "resample", "gsmcodec",
        "speex", "ilbccodec", "g7221codec", "yuv", "webrtc",
    ].map { $0 + suffix }
    let installedFiles = Set(files)
    let missing = libraries.filter { !installedFiles.contains("lib\($0).a") }
    guard missing.isEmpty else {
        fatalError("Missing PJSIP archives in \(pjLibraryDirectory): \(missing). Reinstall pjproject.")
    }
    return libraries + ["ssl", "crypto"]
}

let pjLibraries = installedPJLibraries()

let package = Package(
    name: "IPPhone",
    platforms: [.macOS("27.0")],
    products: [
        .executable(name: "IPPhoneApp", targets: ["IPPhoneApp"]),
        .library(name: "IPPhoneCore", targets: ["IPPhoneCore"]),
    ],
    targets: [
        .target(
            name: "CPJSIPBridge",
            path: "Sources/CPJSIPBridge",
            publicHeadersPath: "include",
            cSettings: [
                .unsafeFlags([
                    "-I/opt/homebrew/opt/pjproject/include",
                    "-I/opt/homebrew/opt/opus/include",
                    "-DPJMEDIA_HAS_OPUS_CODEC=1",
                    "-DPJ_AUTOCONF=1",
                    "-DPJ_IS_BIG_ENDIAN=0",
                    "-DPJ_IS_LITTLE_ENDIAN=1",
                ]),
            ],
            linkerSettings: [
                .unsafeFlags([
                    "-L\(pjLibraryDirectory)",
                    "-L/opt/homebrew/opt/openssl@4/lib",
                ]),
                .unsafeFlags(["/opt/homebrew/opt/opus/lib/libopus.a"]),
            ] + pjLibraries.map { .linkedLibrary($0) } + [
                .linkedFramework("CoreAudio"),
                .linkedFramework("CoreServices"),
                .linkedFramework("AudioUnit"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("Foundation"),
                .linkedFramework("Security"),
                .linkedFramework("AppKit"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("CoreVideo"),
                .linkedFramework("CoreMedia"),
                .linkedFramework("Metal"),
                .linkedFramework("MetalKit"),
                .linkedFramework("VideoToolbox"),
            ]
        ),
        .target(
            name: "IPPhoneCore",
            dependencies: ["CPJSIPBridge"],
            resources: [.copy("menuette.wav")]
        ),
        .executableTarget(
            name: "IPPhoneApp",
            dependencies: ["IPPhoneCore"],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "Distribution/Info.plist",
                ]),
            ]
        ),
        .testTarget(
            name: "IPPhoneCoreTests",
            dependencies: ["IPPhoneCore"]
        ),
    ]
)
