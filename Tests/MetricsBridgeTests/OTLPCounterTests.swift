// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import OTLPExporter
import Testing
import Time
@testable import MetricsBridge

@Suite("OTLPCounter")
struct OTLPCounterTests {
    private static let fixedClock: @Sendable () -> Time.Instant = {
        Time.Instant(nanosecondsSinceEpoch: 1_700_000_000_000_000_000)
    }

    @Test("increment by Int64 accumulates value")
    func incrementAccumulates() {
        let c = OTLPCounter(label: "calls", dimensions: [], nextWallInstant: Self.fixedClock)
        c.increment(by: 1)
        c.increment(by: 2)
        c.increment(by: 7)
        let metric = c.snapshot(at: 1_700_000_000_000_000_000)
        guard case .sum(let sum) = metric.data else { Issue.record("expected .sum"); return }
        guard case .asInt(let v) = sum.dataPoints[0].value else { Issue.record("expected .asInt"); return }
        #expect(v == 10)
    }

    @Test("snapshot emits Sum with cumulative + isMonotonic true")
    func snapshotShape() {
        let c = OTLPCounter(label: "x", dimensions: [], nextWallInstant: Self.fixedClock)
        c.increment(by: 1)
        let metric = c.snapshot(at: 0)
        guard case .sum(let sum) = metric.data else { Issue.record("expected .sum"); return }
        #expect(sum.aggregationTemporality == .cumulative)
        #expect(sum.isMonotonic == true)
    }

    @Test("dimensions are attached as attributes")
    func dimensionsAsAttributes() {
        let c = OTLPCounter(label: "x", dimensions: [("status", "200"), ("method", "GET")],
                            nextWallInstant: Self.fixedClock)
        c.increment(by: 1)
        let metric = c.snapshot(at: 0)
        guard case .sum(let sum) = metric.data else { Issue.record("expected .sum"); return }
        let attrs = Dictionary(uniqueKeysWithValues: sum.dataPoints[0].attributes.map { ($0.key, $0.value) })
        #expect(attrs["status"] == .string("200"))
        #expect(attrs["method"] == .string("GET"))
    }

    @Test("reset zeroes value + exemplar")
    func resetClears() {
        let c = OTLPCounter(label: "x", dimensions: [], nextWallInstant: Self.fixedClock)
        c.increment(by: 42)
        c.reset()
        let metric = c.snapshot(at: 0)
        guard case .sum(let sum) = metric.data,
              case .asInt(let v) = sum.dataPoints[0].value
        else { Issue.record("shape"); return }
        #expect(v == 0)
        #expect(sum.dataPoints[0].exemplars.isEmpty)
    }

    @Test("concurrent increments are thread-safe")
    func concurrent() async {
        let c = OTLPCounter(label: "x", dimensions: [], nextWallInstant: Self.fixedClock)
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<100 {
                group.addTask { c.increment(by: 1) }
            }
        }
        let metric = c.snapshot(at: 0)
        guard case .sum(let sum) = metric.data,
              case .asInt(let v) = sum.dataPoints[0].value
        else { Issue.record("shape"); return }
        #expect(v == 100)
    }
}
