# ``MetricsBridge``

Apple swift-metrics MetricsFactory that emits OTLP metric records with automatic exemplar correlation. Sendable, Foundation-free.

## Overview

`MetricsBridge` bridges Apple's [`swift-metrics`](https://github.com/apple/swift-metrics)
into [`swift-otlp-exporter`](https://github.com/bare-swift/swift-otlp-exporter).
Bootstrap once at startup with `OTLPMetricsFactory`; standard `Counter` /
`Recorder` / `Timer` / `Meter` measurements accumulate into an in-memory
registry; the caller drains via ``OTLPMetricsFactory/flushExport()`` to
get OTLP-encoded `Bytes` ready for `HTTP POST /v1/metrics`.

When the active swift-distributed-tracing `ServiceContext` has trace IDs
set (typically by the `OTLPTracer` from
[`swift-distributed-tracing-bridge`](https://github.com/bare-swift/swift-distributed-tracing-bridge)),
every measurement attaches an `OTLP.Exemplar` carrying the trace+span IDs —
no per-call-site plumbing required.

```swift
import Metrics
import MetricsBridge
import OTLPExporter

let factory = OTLPMetricsFactory(
    resource: OTLP.Resource(attributes: [
        OTLP.KeyValue(key: "service.name", value: .string("api"))
    ]),
    scope: OTLP.InstrumentationScope(name: "myapp", version: "1.0")
)
MetricsSystem.bootstrap(factory)

let counter = Counter(label: "requests_total", dimensions: [("status", "200")])
counter.increment()

let payload = factory.flushExport()
// HTTP POST /v1/metrics, Content-Type: application/x-protobuf
```

Per [RFC-0022](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0022-phase-17-anchor-swift-metrics-bridge.md),
this is Tranche 17A of Phase 17. Completes the Apple-frontend →
bare-swift-OTLP adapter trinity (traces, logs, metrics).

## Topics

### Metrics Factory

- ``OTLPMetricsFactory``

### Configuration

- ``Configuration``

### Errors

- ``MetricsBridgeError``

### Top-level

- ``MetricsBridge``
