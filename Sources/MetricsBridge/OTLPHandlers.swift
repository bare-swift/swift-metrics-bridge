// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Bytes
import CoreMetrics
import DistributedTracingBridge
import OTLPExporter
import ServiceContextModule
import Synchronization
import Time

/// Internal protocol every handler conforms to for uniform flush iteration.

internal protocol Snapshottable: AnyObject, Sendable {
    func snapshot(at timeUnixNano: UInt64) -> OTLP.Metric
}

/// Build an OTLP.Exemplar from the active ServiceContext if it carries
/// `otlpTraceIDs`. Returns nil otherwise. Most-recent-only semantics:
/// callers overwrite their stored exemplar on each measurement.

internal func captureExemplar(value: Double, timeUnixNano: UInt64) -> OTLP.Exemplar? {
    guard let ids = ServiceContext.current?.otlpTraceIDs else { return nil }
    return OTLP.Exemplar(
        filteredAttributes: [],
        timeUnixNano: timeUnixNano,
        value: .asDouble(value),
        spanID: ids.spanID,
        traceID: ids.traceID
    )
}

// MARK: - OTLPCounter


internal final class OTLPCounter: CounterHandler, Snapshottable, @unchecked Sendable {
    
    internal struct State {
        var value: Int64
        var exemplar: OTLP.Exemplar?
    }

    let label: String
    let attributes: [OTLP.KeyValue]
    private let nextWallInstant: @Sendable () -> Time.Instant
    private let state: Mutex<State>

    init(
        label: String,
        dimensions: [(String, String)],
        nextWallInstant: @escaping @Sendable () -> Time.Instant
    ) {
        self.label = label
        self.attributes = toKeyValues(dimensions)
        self.nextWallInstant = nextWallInstant
        self.state = Mutex(State(value: 0, exemplar: nil))
    }

    func increment(by amount: Int64) {
        let now = UInt64(max(nextWallInstant().nanosecondsSinceEpoch, 0))
        let exemplar = captureExemplar(value: Double(amount), timeUnixNano: now)
        state.withLock { s in
            s.value &+= amount
            if exemplar != nil { s.exemplar = exemplar }
        }
    }

    func reset() {
        state.withLock { s in
            s.value = 0
            s.exemplar = nil
        }
    }

    
    internal func snapshot(at timeUnixNano: UInt64) -> OTLP.Metric {
        let snap = state.withLock { $0 }
        let dataPoint = OTLP.NumberDataPoint(
            attributes: attributes,
            timeUnixNano: timeUnixNano,
            value: .asInt(snap.value),
            exemplars: snap.exemplar.map { [$0] } ?? []
        )
        return OTLP.Metric(
            name: label,
            data: .sum(OTLP.Sum(
                dataPoints: [dataPoint],
                aggregationTemporality: .cumulative,
                isMonotonic: true
            ))
        )
    }
}

// MARK: - OTLPFloatingPointCounter


internal final class OTLPFloatingPointCounter: FloatingPointCounterHandler, Snapshottable, @unchecked Sendable {
    
    internal struct State {
        var value: Double
        var exemplar: OTLP.Exemplar?
    }

    let label: String
    let attributes: [OTLP.KeyValue]
    private let nextWallInstant: @Sendable () -> Time.Instant
    private let state: Mutex<State>

    init(label: String, dimensions: [(String, String)],
         nextWallInstant: @escaping @Sendable () -> Time.Instant) {
        self.label = label
        self.attributes = toKeyValues(dimensions)
        self.nextWallInstant = nextWallInstant
        self.state = Mutex(State(value: 0, exemplar: nil))
    }

    func increment(by amount: Double) {
        let now = UInt64(max(nextWallInstant().nanosecondsSinceEpoch, 0))
        let exemplar = captureExemplar(value: amount, timeUnixNano: now)
        state.withLock { s in
            s.value += amount
            if exemplar != nil { s.exemplar = exemplar }
        }
    }

    func reset() {
        state.withLock { s in
            s.value = 0
            s.exemplar = nil
        }
    }

    
    internal func snapshot(at timeUnixNano: UInt64) -> OTLP.Metric {
        let snap = state.withLock { $0 }
        let dataPoint = OTLP.NumberDataPoint(
            attributes: attributes,
            timeUnixNano: timeUnixNano,
            value: .asDouble(snap.value),
            exemplars: snap.exemplar.map { [$0] } ?? []
        )
        return OTLP.Metric(
            name: label,
            data: .sum(OTLP.Sum(
                dataPoints: [dataPoint],
                aggregationTemporality: .cumulative,
                isMonotonic: true
            ))
        )
    }
}

// MARK: - OTLPHistogramRecorder


internal final class OTLPHistogramRecorder: RecorderHandler, Snapshottable, @unchecked Sendable {
    
    internal struct State {
        var bucketCounts: [UInt64]
        var sum: Double
        var count: UInt64
        var exemplar: OTLP.Exemplar?
    }

    let label: String
    let attributes: [OTLP.KeyValue]
    let buckets: [Double]
    private let nextWallInstant: @Sendable () -> Time.Instant
    private let state: Mutex<State>

    init(label: String, dimensions: [(String, String)],
         buckets: [Double],
         nextWallInstant: @escaping @Sendable () -> Time.Instant) {
        self.label = label
        self.attributes = toKeyValues(dimensions)
        self.buckets = buckets
        self.nextWallInstant = nextWallInstant
        self.state = Mutex(State(
            bucketCounts: Array(repeating: 0, count: buckets.count + 1),
            sum: 0,
            count: 0,
            exemplar: nil
        ))
    }

    func record(_ value: Int64) { observe(Double(value)) }
    func record(_ value: Double) { observe(value) }

    private func observe(_ value: Double) {
        let now = UInt64(max(nextWallInstant().nanosecondsSinceEpoch, 0))
        let exemplar = captureExemplar(value: value, timeUnixNano: now)
        state.withLock { s in
            for i in 0..<buckets.count {
                if value <= buckets[i] { s.bucketCounts[i] &+= 1 }
            }
            s.bucketCounts[buckets.count] &+= 1
            s.sum += value
            s.count &+= 1
            if exemplar != nil { s.exemplar = exemplar }
        }
    }

    
    internal func snapshot(at timeUnixNano: UInt64) -> OTLP.Metric {
        let snap = state.withLock { $0 }
        let dp = OTLP.HistogramDataPoint(
            attributes: attributes,
            timeUnixNano: timeUnixNano,
            count: snap.count,
            sum: snap.sum,
            bucketCounts: snap.bucketCounts,
            explicitBounds: buckets,
            exemplars: snap.exemplar.map { [$0] } ?? []
        )
        return OTLP.Metric(
            name: label,
            data: .histogram(OTLP.Histogram(
                dataPoints: [dp],
                aggregationTemporality: .cumulative
            ))
        )
    }
}

// MARK: - OTLPGaugeRecorder


internal final class OTLPGaugeRecorder: RecorderHandler, Snapshottable, @unchecked Sendable {
    
    internal struct State {
        var value: Double
        var exemplar: OTLP.Exemplar?
    }

    let label: String
    let attributes: [OTLP.KeyValue]
    private let nextWallInstant: @Sendable () -> Time.Instant
    private let state: Mutex<State>

    init(label: String, dimensions: [(String, String)],
         nextWallInstant: @escaping @Sendable () -> Time.Instant) {
        self.label = label
        self.attributes = toKeyValues(dimensions)
        self.nextWallInstant = nextWallInstant
        self.state = Mutex(State(value: 0, exemplar: nil))
    }

    func record(_ value: Int64) { observe(Double(value)) }
    func record(_ value: Double) { observe(value) }

    private func observe(_ value: Double) {
        let now = UInt64(max(nextWallInstant().nanosecondsSinceEpoch, 0))
        let exemplar = captureExemplar(value: value, timeUnixNano: now)
        state.withLock { s in
            s.value = value
            if exemplar != nil { s.exemplar = exemplar }
        }
    }

    
    internal func snapshot(at timeUnixNano: UInt64) -> OTLP.Metric {
        let snap = state.withLock { $0 }
        let dp = OTLP.NumberDataPoint(
            attributes: attributes,
            timeUnixNano: timeUnixNano,
            value: .asDouble(snap.value),
            exemplars: snap.exemplar.map { [$0] } ?? []
        )
        return OTLP.Metric(
            name: label,
            data: .gauge(OTLP.Gauge(dataPoints: [dp]))
        )
    }
}

// MARK: - OTLPTimer


internal final class OTLPTimer: TimerHandler, Snapshottable, @unchecked Sendable {
    
    internal struct State {
        var bucketCounts: [UInt64]
        var sum: Double
        var count: UInt64
        var exemplar: OTLP.Exemplar?
    }

    let label: String
    let attributes: [OTLP.KeyValue]
    let buckets: [Double]
    private let nextWallInstant: @Sendable () -> Time.Instant
    private let state: Mutex<State>

    init(label: String, dimensions: [(String, String)],
         buckets: [Double],
         nextWallInstant: @escaping @Sendable () -> Time.Instant) {
        self.label = label
        self.attributes = toKeyValues(dimensions)
        self.buckets = buckets
        self.nextWallInstant = nextWallInstant
        self.state = Mutex(State(
            bucketCounts: Array(repeating: 0, count: buckets.count + 1),
            sum: 0,
            count: 0,
            exemplar: nil
        ))
    }

    func recordNanoseconds(_ duration: Int64) {
        let seconds = Double(duration) / 1_000_000_000.0
        let now = UInt64(max(nextWallInstant().nanosecondsSinceEpoch, 0))
        let exemplar = captureExemplar(value: seconds, timeUnixNano: now)
        state.withLock { s in
            for i in 0..<buckets.count {
                if seconds <= buckets[i] { s.bucketCounts[i] &+= 1 }
            }
            s.bucketCounts[buckets.count] &+= 1
            s.sum += seconds
            s.count &+= 1
            if exemplar != nil { s.exemplar = exemplar }
        }
    }

    
    internal func snapshot(at timeUnixNano: UInt64) -> OTLP.Metric {
        let snap = state.withLock { $0 }
        let dp = OTLP.HistogramDataPoint(
            attributes: attributes,
            timeUnixNano: timeUnixNano,
            count: snap.count,
            sum: snap.sum,
            bucketCounts: snap.bucketCounts,
            explicitBounds: buckets,
            exemplars: snap.exemplar.map { [$0] } ?? []
        )
        return OTLP.Metric(
            name: label,
            unit: "s",
            data: .histogram(OTLP.Histogram(
                dataPoints: [dp],
                aggregationTemporality: .cumulative
            ))
        )
    }
}

// MARK: - OTLPMeter


internal final class OTLPMeter: MeterHandler, Snapshottable, @unchecked Sendable {
    
    internal struct State {
        var value: Double
        var exemplar: OTLP.Exemplar?
    }

    let label: String
    let attributes: [OTLP.KeyValue]
    private let nextWallInstant: @Sendable () -> Time.Instant
    private let state: Mutex<State>

    init(label: String, dimensions: [(String, String)],
         nextWallInstant: @escaping @Sendable () -> Time.Instant) {
        self.label = label
        self.attributes = toKeyValues(dimensions)
        self.nextWallInstant = nextWallInstant
        self.state = Mutex(State(value: 0, exemplar: nil))
    }

    func set(_ value: Int64) { setValue(Double(value)) }
    func set(_ value: Double) { setValue(value) }

    func increment(by amount: Double) {
        let now = UInt64(max(nextWallInstant().nanosecondsSinceEpoch, 0))
        let exemplar = captureExemplar(value: amount, timeUnixNano: now)
        state.withLock { s in
            s.value += amount
            if exemplar != nil { s.exemplar = exemplar }
        }
    }

    func decrement(by amount: Double) {
        let now = UInt64(max(nextWallInstant().nanosecondsSinceEpoch, 0))
        let exemplar = captureExemplar(value: -amount, timeUnixNano: now)
        state.withLock { s in
            s.value -= amount
            if exemplar != nil { s.exemplar = exemplar }
        }
    }

    private func setValue(_ value: Double) {
        let now = UInt64(max(nextWallInstant().nanosecondsSinceEpoch, 0))
        let exemplar = captureExemplar(value: value, timeUnixNano: now)
        state.withLock { s in
            s.value = value
            if exemplar != nil { s.exemplar = exemplar }
        }
    }

    
    internal func snapshot(at timeUnixNano: UInt64) -> OTLP.Metric {
        let snap = state.withLock { $0 }
        let dp = OTLP.NumberDataPoint(
            attributes: attributes,
            timeUnixNano: timeUnixNano,
            value: .asDouble(snap.value),
            exemplars: snap.exemplar.map { [$0] } ?? []
        )
        return OTLP.Metric(
            name: label,
            data: .gauge(OTLP.Gauge(dataPoints: [dp]))
        )
    }
}
