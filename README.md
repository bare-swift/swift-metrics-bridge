# swift-metrics-bridge

Apple [`swift-metrics`](https://github.com/apple/swift-metrics) `MetricsFactory` that emits OTLP metric records with automatic exemplar correlation. Sendable, Foundation-free.

Mirrors [`swift-log-bridge`](https://github.com/bare-swift/swift-log-bridge)'s shape: Apple frontend → bare-swift backend, factory class with caller-driven flush.

Completes the Apple-frontend → bare-swift-OTLP adapter trinity (traces via [swift-distributed-tracing-bridge](https://github.com/bare-swift/swift-distributed-tracing-bridge), logs via [swift-log-bridge](https://github.com/bare-swift/swift-log-bridge), metrics via this package).

Part of the [bare-swift](https://github.com/bare-swift) ecosystem. Phase 17 Tranche 17A.

## Install

```swift
.package(url: "https://github.com/bare-swift/swift-metrics-bridge.git", from: "0.3.0")
```

```swift
.product(name: "MetricsBridge", package: "swift-metrics-bridge")
```

## Usage

```swift
import Metrics                            // Apple swift-metrics
import MetricsBridge                      // this package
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

When called inside a swift-distributed-tracing span, measurements auto-attach a most-recent exemplar carrying the trace+span IDs.

## Documentation

Full DocC documentation: <https://bare-swift.github.io/swift-metrics-bridge/>

## License

Apache 2.0 with LLVM exception. See [LICENSE](./LICENSE) and [NOTICE](./NOTICE).
