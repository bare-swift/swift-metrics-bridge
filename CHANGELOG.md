# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/).

## [0.3.0] - 2026-12-25

### Changed

- Depends on swift-otlp-exporter 1.0 (was 0.x), so the package can share a build with the rest of the ecosystem (RFC-0054). In SwiftPM, `from: "0.1.0"` stops below 1.0.0. The 1.0 APIs match the last 0.x, so nothing else changes. Also moves to swift-distributed-tracing-bridge 0.4, which is on the same 1.0 dependency.

## [0.2.0] - 2026-12-20

### Changed
- Depends on swift-bytes 1.0 (was 0.x), so the package can share a build with the rest of the ecosystem (RFC-0054). In SwiftPM, `from: "0.1.0"` stops below 1.0.0. The 1.0 APIs match the last 0.x, so nothing else changes. Also raises the floors to swift-otlp-exporter 0.2 and swift-distributed-tracing-bridge 0.3, which are on the same 1.0 dependencies.
- Minimum toolchain raised to Swift 6.4 (`swift-tools-version: 6.4`), per [RFC-0044](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0044-swift-6.4-toolchain-floor.md). CI now builds and tests on Swift 6.4 on macOS and Linux. No source or API changes.

### Fixed

- Handlers lock with a `pthread_mutex_t` wrapper instead of `Synchronization.Mutex`. On Linux, `Mutex` uses futex calls that ThreadSanitizer cannot see, so the sanitizer job reported a race in `OTLPCounter.increment` on every run (main has been red since 2026-12-18). Behaviour is unchanged.

## [0.1.0] - 2026-05-14

### Added
- `OTLPMetricsFactory` — Apple swift-metrics `MetricsFactory` that routes measurements into an in-process registry of OTLP handlers.
- 6 internal handler classes implementing all swift-metrics handler protocols: `OTLPCounter`, `OTLPFloatingPointCounter`, `OTLPHistogramRecorder`, `OTLPGaugeRecorder`, `OTLPTimer`, `OTLPMeter`.
- `OTLPMetricsFactory.flushExport() -> Bytes` — drains registered handler snapshots, packs into an `OTLP.ExportMetricsServiceRequest`, and encodes via `OTLP.encode(_:)` (HTTP/protobuf body for `POST /v1/metrics`).
- `OTLPMetricsFactory.takeBufferedMetrics() -> [OTLP.Metric]` — drains without encoding (custom transport).
- `OTLPMetricsFactory.registeredHandlerCount: Int` — observability.
- `Configuration` struct with `defaultHistogramBuckets` + `defaultTimerBuckets` (Prometheus-standard log-spaced 5ms → 10s).
- **Cross-signal exemplar auto-attach.** Every measurement reads `ServiceContext.current?.otlpTraceIDs` (from swift-distributed-tracing-bridge); if present, builds an `OTLP.Exemplar` carrying the trace+span IDs and stores it on the handler. Snapshot attaches the most-recent exemplar to the emitted data point.
- `defaultWallClock` — POSIX `clock_gettime(CLOCK_REALTIME)` wrapper via `Darwin` / `Glibc`. Injectable via `nextWallInstant:` on `OTLPMetricsFactory` init.
- `MetricsBridgeError` typed-throws enum (no cases in v0.1).
- 36 tests across 9 suites.

### Mapping (swift-metrics → OTLP)
- `Counter` → `OTLP.Sum` (cumulative, `isMonotonic: true`), `NumberDataPoint.value = .asInt(_:)`.
- `FloatingPointCounter` → `OTLP.Sum`, `value = .asDouble(_:)`.
- `Recorder(aggregate: true)` → `OTLP.Histogram` (cumulative). Cumulative bucket counts with implicit `+Inf`. Sum + count populated.
- `Recorder(aggregate: false)` → `OTLP.Gauge` (most-recent value).
- `Timer` → `OTLP.Histogram` (in seconds; `unit = "s"`). `recordNanoseconds(_:)` divided by 1e9.
- `Meter` → `OTLP.Gauge` (supports set / increment / decrement).
- Dimensions `[(String, String)]` → `[OTLP.KeyValue]` (`.string` values).

### Dependencies
- Apple swift-metrics 2.4.0+
- Apple swift-distributed-tracing 1.0.0+
- bare-swift: swift-bytes, swift-time, swift-otlp-exporter, swift-distributed-tracing-bridge

### Limitations (out of scope for v0.1)
- No HTTP transport (caller wires).
- No gRPC.
- No delta aggregation temporality.
- No reservoir sampling for exemplars (most-recent only).
- No per-metric bucket override.
- No aggregation views.
- No periodic auto-flush.

### Phase 17
- Tranche 17A of [RFC-0022](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0022-phase-17-anchor-swift-metrics-bridge.md). Completes the Apple-frontend → bare-swift-OTLP adapter trinity (traces + logs + metrics).
