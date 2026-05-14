// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// Factory-level configuration for histogram + timer bucket boundaries.
///
/// Defaults match Prometheus / swift-prometheus-metrics: 5ms → 10s,
/// log-spaced. v0.1 ships per-factory (not per-metric) bucket layouts;
/// per-metric override is deferred to v0.2.
public struct Configuration: Sendable {
    /// Buckets used for `Recorder(aggregate: true)`. Values are bucket
    /// upper bounds (inclusive); the implicit `+Inf` bucket is appended.
    public var defaultHistogramBuckets: [Double]

    /// Buckets used for `Timer` (in seconds). `recordNanoseconds(_:)` is
    /// divided by 1e9 before observation.
    public var defaultTimerBuckets: [Double]

    public init(
        defaultHistogramBuckets: [Double] = Configuration.defaultHistogramBuckets,
        defaultTimerBuckets: [Double] = Configuration.defaultTimerBuckets
    ) {
        self.defaultHistogramBuckets = defaultHistogramBuckets
        self.defaultTimerBuckets = defaultTimerBuckets
    }

    /// Prometheus-standard log-spaced histogram buckets: 5ms → 10s.
    public static let defaultHistogramBuckets: [Double] = [
        0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10
    ]

    /// Timer buckets in seconds. Same log-spaced shape as histogram.
    public static let defaultTimerBuckets: [Double] = [
        0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10
    ]
}
