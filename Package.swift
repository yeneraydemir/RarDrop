// swift-tools-version: 6.0
import PackageDescription

// UnRAR translation units, as listed in unrar/makefile (OBJECTS + LIB_OBJ).
// Other .cpp files in that folder are #included by these and must not be compiled on their own.
let unrarSources = [
    "rar", "strlist", "strfn", "pathfn", "smallfn", "global", "file", "filefn", "filcreat",
    "archive", "arcread", "unicode", "system", "crypt", "crc", "rawread", "encname",
    "resource", "match", "timefn", "rdwrfn", "consio", "options", "errhnd", "rarvm", "secpassword",
    "rijndael", "getbits", "sha1", "sha256", "blake2s", "hash", "extinfo", "extract", "volume",
    "list", "find", "unpack", "headers", "threadpool", "rs16", "cmddata", "ui", "largepage",
    "filestr", "scantree", "dll", "qopen",
].map { "unrar/\($0).cpp" }

let package = Package(
    name: "Unpackly",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Unpackly", targets: ["Unpackly"]),
        .library(name: "RarKit", targets: ["RarKit"]),
    ],
    targets: [
        .target(
            name: "CUnrar",
            path: "Sources/CUnrar",
            sources: unrarSources + ["bridge.cpp"],
            publicHeadersPath: "include",
            cxxSettings: [
                .define("RARDLL"),
                .define("RAR_SMP"),
                .define("_FILE_OFFSET_BITS", to: "64"),
                .define("_LARGEFILE_SOURCE"),
                .unsafeFlags([
                    "-O2", "-w",
                    "-Wno-logical-op-parentheses", "-Wno-switch", "-Wno-dangling-else",
                    "-Wno-unused-parameter", "-Wno-unused-variable", "-Wno-deprecated-declarations",
                ]),
            ],
            linkerSettings: [.linkedLibrary("c++")]
        ),
        .target(
            name: "RarKit",
            dependencies: ["CUnrar"],
            path: "Sources/RarKit"
        ),
        .executableTarget(
            name: "Unpackly",
            dependencies: ["RarKit"],
            path: "Sources/Unpackly"
        ),
        .testTarget(
            name: "RarKitTests",
            dependencies: ["RarKit"],
            path: "Tests/RarKitTests",
            resources: [.copy("Fixtures")]
        ),
    ],
    cxxLanguageStandard: .cxx17
)
