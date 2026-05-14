// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import CoreMetrics
import OTLPExporter
import Testing
import Time
@testable import MetricsBridge

@Suite("OTLPMetricsFactory")
struct OTLPMetricsFactoryTests {
    private static let fixedClock: @Sendable () -> Time.Instant = {
        Time.Instant(nanosecondsSinceEpoch: 1_700_000_000_000_000_000)
    }

    private static func makeFactory() -> OTLPMetricsFactory {
        OTLPMetricsFactory(
            resource: OTLP.Resource(attributes: [
                OTLP.KeyValue(key: "service.name", value: .string("api"))
            ]),
            scope: OTLP.InstrumentationScope(name: "myapp"),
            nextWallInstant: Self.fixedClock
        )
    }

    @Test("makeCounter returns a CounterHandler")
    func makeCounterKind() {
        let f = Self.makeFactory()
        let h = f.makeCounter(label: "x", dimensions: [])
        _ = h as CounterHandler
        #expect(f.registeredHandlerCount == 1)
    }

    @Test("makeFloatingPointCounter returns a FloatingPointCounterHandler")
    func makeFPCounterKind() {
        let f = Self.makeFactory()
        let h = f.makeFloatingPointCounter(label: "x", dimensions: [])
        _ = h as FloatingPointCounterHandler
        #expect(f.registeredHandlerCount == 1)
    }

    @Test("makeRecorder(aggregate: true) → histogram-shaped handler")
    func makeHistogramRecorder() {
        let f = Self.makeFactory()
        let h = f.makeRecorder(label: "x", dimensions: [], aggregate: true)
        h.record(1.0)
        let metrics = f.takeBufferedMetrics()
        guard case .histogram = metrics[0].data else { Issue.record("expected histogram"); return }
    }

    @Test("makeRecorder(aggregate: false) → gauge-shaped handler")
    func makeGaugeRecorder() {
        let f = Self.makeFactory()
        let h = f.makeRecorder(label: "x", dimensions: [], aggregate: false)
        h.record(1.0)
        let metrics = f.takeBufferedMetrics()
        guard case .gauge = metrics[0].data else { Issue.record("expected gauge"); return }
    }

    @Test("makeMeter returns a MeterHandler")
    func makeMeterKind() {
        let f = Self.makeFactory()
        let h = f.makeMeter(label: "x", dimensions: [])
        _ = h as MeterHandler
        #expect(f.registeredHandlerCount == 1)
    }

    @Test("makeTimer returns a TimerHandler")
    func makeTimerKind() {
        let f = Self.makeFactory()
        let h = f.makeTimer(label: "x", dimensions: [])
        _ = h as TimerHandler
        #expect(f.registeredHandlerCount == 1)
    }

    @Test("destroyCounter removes from registry")
    func destroyRemoves() {
        let f = Self.makeFactory()
        let h = f.makeCounter(label: "x", dimensions: [])
        #expect(f.registeredHandlerCount == 1)
        f.destroyCounter(h)
        #expect(f.registeredHandlerCount == 0)
    }

    @Test("registeredHandlerCount tracks state across kinds")
    func registryCount() {
        let f = Self.makeFactory()
        _ = f.makeCounter(label: "a", dimensions: [])
        _ = f.makeMeter(label: "b", dimensions: [])
        _ = f.makeTimer(label: "c", dimensions: [])
        #expect(f.registeredHandlerCount == 3)
    }

    @Test("flushExport on empty factory returns empty Bytes")
    func emptyFlush() {
        let f = Self.makeFactory()
        let bytes = f.flushExport()
        #expect(bytes.count == 0)
    }

    @Test("flushExport on non-empty factory returns non-empty Bytes")
    func nonEmptyFlush() {
        let f = Self.makeFactory()
        let c = f.makeCounter(label: "calls", dimensions: [])
        c.increment(by: 1)
        let bytes = f.flushExport()
        #expect(bytes.count > 0)
    }
}
