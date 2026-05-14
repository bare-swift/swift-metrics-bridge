// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import OTLPExporter

/// Map swift-metrics `[(String, String)]` dimensions to OTLP `[KeyValue]`
/// attributes. Each dimension becomes a `.string(_:)` attribute value.
@usableFromInline
internal func toKeyValues(_ dimensions: [(String, String)]) -> [OTLP.KeyValue] {
    dimensions.map { OTLP.KeyValue(key: $0.0, value: .string($0.1)) }
}
