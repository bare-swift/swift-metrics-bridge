// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import PackageDescription

let package = Package(
    name: "swift-metrics-bridge",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "MetricsBridge", targets: ["MetricsBridge"])
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-docc-plugin.git", from: "1.4.0"),
        .package(url: "https://github.com/apple/swift-metrics.git", from: "2.4.0"),
        .package(url: "https://github.com/apple/swift-distributed-tracing.git", from: "1.0.0"),
        .package(url: "https://github.com/bare-swift/swift-bytes.git", from: "1.0.0"),
        .package(url: "https://github.com/bare-swift/swift-time.git", from: "0.1.0"),
        .package(url: "https://github.com/bare-swift/swift-otlp-exporter.git", from: "1.0.0"),
        .package(url: "https://github.com/bare-swift/swift-distributed-tracing-bridge.git", from: "0.4.0")
    ],
    targets: [
        .target(
            name: "MetricsBridge",
            dependencies: [
                .product(name: "CoreMetrics", package: "swift-metrics"),
                .product(name: "Tracing", package: "swift-distributed-tracing"),
                .product(name: "Bytes", package: "swift-bytes"),
                .product(name: "Time", package: "swift-time"),
                .product(name: "OTLPExporter", package: "swift-otlp-exporter"),
                .product(name: "DistributedTracingBridge", package: "swift-distributed-tracing-bridge")
            ]
        ),
        .testTarget(
            name: "MetricsBridgeTests",
            dependencies: [
                "MetricsBridge",
                .product(name: "Metrics", package: "swift-metrics")
            ]
        )
    ]
)
