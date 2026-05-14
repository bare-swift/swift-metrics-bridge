// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import OTLPExporter
import Testing
import Time
@testable import MetricsBridge

@Suite("OTLPTimer")
struct OTLPTimerTests {
    private static let fixedClock: @Sendable () -> Time.Instant = {
        Time.Instant(nanosecondsSinceEpoch: 1_700_000_000_000_000_000)
    }

    @Test("recordNanoseconds divides by 1e9 to seconds")
    func nanosToSeconds() {
        let t = OTLPTimer(label: "t", dimensions: [],
                          buckets: [0.001, 0.01, 0.1],
                          nextWallInstant: Self.fixedClock)
        t.recordNanoseconds(5_000_000)
        let metric = t.snapshot(at: 0)
        guard case .histogram(let h) = metric.data else { Issue.record("shape"); return }
        #expect(h.dataPoints[0].bucketCounts == [0, 1, 1, 1])
        #expect(h.dataPoints[0].sum == 0.005)
    }

    @Test("snapshot emits Histogram with unit=s")
    func unitSeconds() {
        let t = OTLPTimer(label: "t", dimensions: [],
                          buckets: [1.0], nextWallInstant: Self.fixedClock)
        t.recordNanoseconds(500_000_000)
        let metric = t.snapshot(at: 0)
        #expect(metric.unit == "s")
        guard case .histogram = metric.data else { Issue.record("expected histogram"); return }
    }

    @Test("multiple records accumulate count + sum")
    func accumulate() {
        let t = OTLPTimer(label: "t", dimensions: [],
                          buckets: [1.0, 10.0], nextWallInstant: Self.fixedClock)
        t.recordNanoseconds(1_000_000_000)
        t.recordNanoseconds(2_000_000_000)
        t.recordNanoseconds(3_000_000_000)
        let metric = t.snapshot(at: 0)
        guard case .histogram(let h) = metric.data else { Issue.record("shape"); return }
        #expect(h.dataPoints[0].count == 3)
        #expect(h.dataPoints[0].sum == 6.0)
    }
}
