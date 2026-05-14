// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Bytes
import DistributedTracingBridge
import OTLPExporter
import ServiceContextModule
import Testing
import Time
@testable import MetricsBridge

@Suite("Exemplars")
struct ExemplarsTests {
    private static let fixedClock: @Sendable () -> Time.Instant = {
        Time.Instant(nanosecondsSinceEpoch: 1_700_000_000_000_000_000)
    }

    private static let traceID = Bytes([
        0x4b, 0xf9, 0x2f, 0x35, 0x77, 0xb3, 0x4d, 0xa6,
        0xa3, 0xce, 0x92, 0x9d, 0x0e, 0x0e, 0x47, 0x36
    ])
    private static let spanID = Bytes([
        0x00, 0xf0, 0x67, 0xaa, 0x0b, 0xa9, 0x02, 0xb7
    ])

    @Test("counter inside active context attaches exemplar")
    func counterWithContext() async {
        let c = OTLPCounter(label: "x", dimensions: [], nextWallInstant: Self.fixedClock)
        var ctx = ServiceContext.topLevel
        ctx.otlpTraceIDs = OTLPTraceIDs(traceID: Self.traceID, spanID: Self.spanID)
        await ServiceContext.withValue(ctx) {
            c.increment(by: 1)
        }
        let metric = c.snapshot(at: 0)
        guard case .sum(let sum) = metric.data else { Issue.record("shape"); return }
        #expect(sum.dataPoints[0].exemplars.count == 1)
        #expect(sum.dataPoints[0].exemplars[0].traceID == Self.traceID)
        #expect(sum.dataPoints[0].exemplars[0].spanID == Self.spanID)
    }

    @Test("counter outside active context attaches no exemplar")
    func counterNoContext() {
        let c = OTLPCounter(label: "x", dimensions: [], nextWallInstant: Self.fixedClock)
        c.increment(by: 1)
        let metric = c.snapshot(at: 0)
        guard case .sum(let sum) = metric.data else { Issue.record("shape"); return }
        #expect(sum.dataPoints[0].exemplars.isEmpty)
    }

    @Test("histogram inside active context attaches exemplar on data point")
    func histogramWithContext() async {
        let r = OTLPHistogramRecorder(label: "h", dimensions: [],
                                      buckets: [1.0, 10.0],
                                      nextWallInstant: Self.fixedClock)
        var ctx = ServiceContext.topLevel
        ctx.otlpTraceIDs = OTLPTraceIDs(traceID: Self.traceID, spanID: Self.spanID)
        await ServiceContext.withValue(ctx) {
            r.record(5.0)
        }
        let metric = r.snapshot(at: 0)
        guard case .histogram(let h) = metric.data else { Issue.record("shape"); return }
        #expect(h.dataPoints[0].exemplars.count == 1)
        #expect(h.dataPoints[0].exemplars[0].traceID == Self.traceID)
    }

    @Test("subsequent measurement overwrites prior exemplar (most-recent only)")
    func mostRecentOnly() async {
        let c = OTLPCounter(label: "x", dimensions: [], nextWallInstant: Self.fixedClock)

        var ctx1 = ServiceContext.topLevel
        ctx1.otlpTraceIDs = OTLPTraceIDs(traceID: Self.traceID, spanID: Self.spanID)
        await ServiceContext.withValue(ctx1) { c.increment(by: 1) }

        let otherSpan = Bytes([0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF])
        var ctx2 = ServiceContext.topLevel
        ctx2.otlpTraceIDs = OTLPTraceIDs(traceID: Self.traceID, spanID: otherSpan)
        await ServiceContext.withValue(ctx2) { c.increment(by: 1) }

        let metric = c.snapshot(at: 0)
        guard case .sum(let sum) = metric.data else { Issue.record("shape"); return }
        #expect(sum.dataPoints[0].exemplars.count == 1)
        #expect(sum.dataPoints[0].exemplars[0].spanID == otherSpan)
    }
}
