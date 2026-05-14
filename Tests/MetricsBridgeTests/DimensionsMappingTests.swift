// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import OTLPExporter
import Testing
@testable import MetricsBridge

@Suite("Dimensions mapping")
struct DimensionsMappingTests {
    @Test("[(String,String)] maps to [OTLP.KeyValue] with .string values")
    func twoDimensions() {
        let kvs = toKeyValues([("a", "1"), ("b", "2")])
        #expect(kvs.count == 2)
        #expect(kvs[0].key == "a")
        #expect(kvs[0].value == .string("1"))
        #expect(kvs[1].key == "b")
        #expect(kvs[1].value == .string("2"))
    }

    @Test("empty dimensions yield empty attributes")
    func emptyDimensions() {
        #expect(toKeyValues([]).isEmpty)
    }
}
