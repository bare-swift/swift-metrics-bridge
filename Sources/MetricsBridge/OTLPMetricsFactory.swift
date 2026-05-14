// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Bytes
import CoreMetrics
import OTLPExporter
import Synchronization
import Time

/// Apple swift-metrics `MetricsFactory` that routes measurements into an
/// internal registry of OTLP handlers and emits OTLP/HTTP/protobuf bodies
/// via ``flushExport()``.
///
/// ```swift
/// let factory = OTLPMetricsFactory(resource: ..., scope: ...)
/// MetricsSystem.bootstrap(factory)
/// ```
public final class OTLPMetricsFactory: MetricsFactory, @unchecked Sendable {
    let resource: OTLP.Resource
    let scope: OTLP.InstrumentationScope
    let configuration: Configuration
    private let nextWallInstant: @Sendable () -> Time.Instant
    private let registry: Mutex<[ObjectIdentifier: any Snapshottable]>

    public init(
        resource: OTLP.Resource = OTLP.Resource(),
        scope: OTLP.InstrumentationScope = OTLP.InstrumentationScope(),
        configuration: Configuration = Configuration(),
        nextWallInstant: @escaping @Sendable () -> Time.Instant = defaultWallClock
    ) {
        self.resource = resource
        self.scope = scope
        self.configuration = configuration
        self.nextWallInstant = nextWallInstant
        self.registry = Mutex([:])
    }

    // MARK: - MetricsFactory protocol

    public func makeCounter(label: String, dimensions: [(String, String)]) -> CounterHandler {
        let h = OTLPCounter(label: label, dimensions: dimensions, nextWallInstant: nextWallInstant)
        registry.withLock { $0[ObjectIdentifier(h)] = h }
        return h
    }

    public func makeFloatingPointCounter(label: String, dimensions: [(String, String)]) -> FloatingPointCounterHandler {
        let h = OTLPFloatingPointCounter(label: label, dimensions: dimensions, nextWallInstant: nextWallInstant)
        registry.withLock { $0[ObjectIdentifier(h)] = h }
        return h
    }

    public func makeRecorder(label: String, dimensions: [(String, String)], aggregate: Bool) -> RecorderHandler {
        if aggregate {
            let h = OTLPHistogramRecorder(
                label: label, dimensions: dimensions,
                buckets: configuration.defaultHistogramBuckets,
                nextWallInstant: nextWallInstant
            )
            registry.withLock { $0[ObjectIdentifier(h)] = h }
            return h
        } else {
            let h = OTLPGaugeRecorder(label: label, dimensions: dimensions, nextWallInstant: nextWallInstant)
            registry.withLock { $0[ObjectIdentifier(h)] = h }
            return h
        }
    }

    public func makeMeter(label: String, dimensions: [(String, String)]) -> MeterHandler {
        let h = OTLPMeter(label: label, dimensions: dimensions, nextWallInstant: nextWallInstant)
        registry.withLock { $0[ObjectIdentifier(h)] = h }
        return h
    }

    public func makeTimer(label: String, dimensions: [(String, String)]) -> TimerHandler {
        let h = OTLPTimer(
            label: label, dimensions: dimensions,
            buckets: configuration.defaultTimerBuckets,
            nextWallInstant: nextWallInstant
        )
        registry.withLock { $0[ObjectIdentifier(h)] = h }
        return h
    }

    public func destroyCounter(_ handler: CounterHandler) {
        if let h = handler as? OTLPCounter {
            registry.withLock { _ = $0.removeValue(forKey: ObjectIdentifier(h)) }
        }
    }

    public func destroyFloatingPointCounter(_ handler: FloatingPointCounterHandler) {
        if let h = handler as? OTLPFloatingPointCounter {
            registry.withLock { _ = $0.removeValue(forKey: ObjectIdentifier(h)) }
        }
    }

    public func destroyRecorder(_ handler: RecorderHandler) {
        if let h = handler as? OTLPHistogramRecorder {
            registry.withLock { _ = $0.removeValue(forKey: ObjectIdentifier(h)) }
        } else if let h = handler as? OTLPGaugeRecorder {
            registry.withLock { _ = $0.removeValue(forKey: ObjectIdentifier(h)) }
        }
    }

    public func destroyMeter(_ handler: MeterHandler) {
        if let h = handler as? OTLPMeter {
            registry.withLock { _ = $0.removeValue(forKey: ObjectIdentifier(h)) }
        }
    }

    public func destroyTimer(_ handler: TimerHandler) {
        if let h = handler as? OTLPTimer {
            registry.withLock { _ = $0.removeValue(forKey: ObjectIdentifier(h)) }
        }
    }

    // MARK: - Bridge-specific

    /// Count of currently-registered handlers.
    public var registeredHandlerCount: Int {
        registry.withLock { $0.count }
    }

    /// Drain snapshots without encoding (for custom transport / inspection).
    public func takeBufferedMetrics() -> [OTLP.Metric] {
        let now = UInt64(max(nextWallInstant().nanosecondsSinceEpoch, 0))
        return registry.withLock { reg in
            reg.values.map { $0.snapshot(at: now) }
        }
    }

    /// Drain + encode to OTLP/HTTP/protobuf body bytes.
    public func flushExport() -> Bytes {
        let metrics = takeBufferedMetrics()
        if metrics.isEmpty { return Bytes() }
        let req = OTLP.ExportMetricsServiceRequest(resourceMetrics: [
            OTLP.ResourceMetrics(
                resource: resource,
                scopeMetrics: [
                    OTLP.ScopeMetrics(scope: scope, metrics: metrics)
                ]
            )
        ])
        return OTLP.encode(req)
    }
}
