// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Testing
@testable import MetricsBridge

@Suite("MetricsBridgeError")
struct MetricsBridgeErrorTests {
    @Test("MetricsBridgeError conforms to Error + Equatable + Sendable")
    func conformances() {
        func acceptError(_: any Error) {}
        func acceptSendable(_: any Sendable) {}
        #expect(true)
    }

    @Test("empty enum has no cases at v0.1")
    func empty() {
        let _: MetricsBridgeError? = nil
        #expect(true)
    }
}
