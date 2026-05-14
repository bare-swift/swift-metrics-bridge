// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import OTLPExporter
import Testing
import Time
@testable import MetricsBridge

@Suite("OTLPMeter")
struct OTLPMeterTests {
    private static let fixedClock: @Sendable () -> Time.Instant = {
        Time.Instant(nanosecondsSinceEpoch: 1_700_000_000_000_000_000)
    }

    @Test("set + increment + decrement track state")
    func stateOps() {
        let m = OTLPMeter(label: "x", dimensions: [], nextWallInstant: Self.fixedClock)
        m.set(10.0)
        m.increment(by: 5.0)
        m.decrement(by: 3.0)
        let metric = m.snapshot(at: 0)
        guard case .gauge(let g) = metric.data,
              case .asDouble(let v) = g.dataPoints[0].value
        else { Issue.record("shape"); return }
        #expect(v == 12.0)
    }

    @Test("snapshot emits Gauge")
    func snapshotShape() {
        let m = OTLPMeter(label: "x", dimensions: [], nextWallInstant: Self.fixedClock)
        m.set(42.0)
        let metric = m.snapshot(at: 0)
        guard case .gauge = metric.data else { Issue.record("expected gauge"); return }
    }
}
