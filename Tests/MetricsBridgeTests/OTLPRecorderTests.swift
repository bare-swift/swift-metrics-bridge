// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import OTLPExporter
import Testing
import Time
@testable import MetricsBridge

@Suite("OTLPRecorder")
struct OTLPRecorderTests {
    private static let fixedClock: @Sendable () -> Time.Instant = {
        Time.Instant(nanosecondsSinceEpoch: 1_700_000_000_000_000_000)
    }

    @Test("histogram aggregates buckets correctly")
    func histogramBuckets() {
        let buckets: [Double] = [1.0, 5.0, 10.0]
        let r = OTLPHistogramRecorder(label: "h", dimensions: [],
                                      buckets: buckets, nextWallInstant: Self.fixedClock)
        r.record(0.5)
        r.record(3.0)
        r.record(7.0)
        r.record(20.0)
        let metric = r.snapshot(at: 0)
        guard case .histogram(let h) = metric.data else { Issue.record("shape"); return }
        #expect(h.dataPoints[0].bucketCounts == [1, 2, 3, 4])
    }

    @Test("histogram populates count + sum")
    func histogramCountSum() {
        let r = OTLPHistogramRecorder(label: "h", dimensions: [],
                                      buckets: [1.0, 10.0],
                                      nextWallInstant: Self.fixedClock)
        r.record(2.0)
        r.record(3.0)
        r.record(4.0)
        let metric = r.snapshot(at: 0)
        guard case .histogram(let h) = metric.data else { Issue.record("shape"); return }
        #expect(h.dataPoints[0].count == 3)
        #expect(h.dataPoints[0].sum == 9.0)
        #expect(h.aggregationTemporality == .cumulative)
        #expect(h.dataPoints[0].explicitBounds == [1.0, 10.0])
    }

    @Test("gauge snapshot emits last value")
    func gaugeLastValue() {
        let g = OTLPGaugeRecorder(label: "x", dimensions: [],
                                  nextWallInstant: Self.fixedClock)
        g.record(1.0)
        g.record(5.0)
        g.record(3.0)
        let metric = g.snapshot(at: 0)
        guard case .gauge(let gauge) = metric.data,
              case .asDouble(let v) = gauge.dataPoints[0].value
        else { Issue.record("shape"); return }
        #expect(v == 3.0)
    }

    @Test("custom buckets honored")
    func customBuckets() {
        let r = OTLPHistogramRecorder(label: "h", dimensions: [],
                                      buckets: [0.001, 0.01, 0.1],
                                      nextWallInstant: Self.fixedClock)
        r.record(0.005)
        let metric = r.snapshot(at: 0)
        guard case .histogram(let h) = metric.data else { Issue.record("shape"); return }
        #expect(h.dataPoints[0].explicitBounds == [0.001, 0.01, 0.1])
    }

    @Test("Int64 record converts to Double")
    func intRecord() {
        let r = OTLPHistogramRecorder(label: "h", dimensions: [],
                                      buckets: [10.0, 100.0],
                                      nextWallInstant: Self.fixedClock)
        r.record(Int64(50))
        let metric = r.snapshot(at: 0)
        guard case .histogram(let h) = metric.data else { Issue.record("shape"); return }
        #expect(h.dataPoints[0].sum == 50.0)
        #expect(h.dataPoints[0].count == 1)
    }
}
