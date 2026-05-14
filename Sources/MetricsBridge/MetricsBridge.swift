// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// Apple swift-metrics MetricsFactory that emits OTLP metric records
/// with automatic exemplar correlation via swift-distributed-tracing.
///
/// Mirrors swift-log-bridge's factory + flush pattern. See
/// ``OTLPMetricsFactory`` for the public surface.
public enum MetricsBridge: Sendable {}
