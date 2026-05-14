// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import OTLPExporter
import Testing
import Time
@testable import MetricsBridge

@Suite("OTLPFloatingPointCounter")
struct OTLPFloatingPointCounterTests {
    private static let fixedClock: @Sendable () -> Time.Instant = {
        Time.Instant(nanosecondsSinceEpoch: 1_700_000_000_000_000_000)
    }

    @Test("increment by Double accumulates")
    func incrementAccumulates() {
        let c = OTLPFloatingPointCounter(label: "x", dimensions: [],
                                         nextWallInstant: Self.fixedClock)
        c.increment(by: 1.5)
        c.increment(by: 2.5)
        let metric = c.snapshot(at: 0)
        guard case .sum(let sum) = metric.data,
              case .asDouble(let v) = sum.dataPoints[0].value
        else { Issue.record("shape"); return }
        #expect(v == 4.0)
    }

    @Test("snapshot emits Sum with cumulative + isMonotonic true")
    func snapshotShape() {
        let c = OTLPFloatingPointCounter(label: "x", dimensions: [],
                                         nextWallInstant: Self.fixedClock)
        c.increment(by: 1.0)
        let metric = c.snapshot(at: 0)
        guard case .sum(let sum) = metric.data else { Issue.record("expected sum"); return }
        #expect(sum.aggregationTemporality == .cumulative)
        #expect(sum.isMonotonic == true)
    }

    @Test("multiple increments accumulate")
    func multipleIncrements() {
        let c = OTLPFloatingPointCounter(label: "x", dimensions: [],
                                         nextWallInstant: Self.fixedClock)
        for _ in 0..<10 { c.increment(by: 0.1) }
        let metric = c.snapshot(at: 0)
        guard case .sum(let sum) = metric.data,
              case .asDouble(let v) = sum.dataPoints[0].value
        else { Issue.record("shape"); return }
        #expect(abs(v - 1.0) < 1e-9)
    }
}
