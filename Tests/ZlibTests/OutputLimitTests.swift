// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Bytes
import Deflate
import Zlib
import Testing

/// RFC-0056 D10: decoding with an output limit (S7).
@Suite("Output limit")
struct OutputLimitTests {
    /// 8 MiB of zeros, which zlib squeezes into about 8 KB.
    static let bomb: Bytes = Zlib.encode(Bytes(ContiguousArray(repeating: 0, count: 8 * 1024 * 1024)))

    @Test("a small input that expands past the limit throws")
    func bombThrows() {
        #expect(Self.bomb.count < 64 * 1024)
        #expect(throws: ZlibError.malformedDeflate(.outputTooLarge)) {
            try Zlib.decode(Self.bomb, maxOutput: 1024 * 1024)
        }
        var decoder = Zlib.Streaming.Decoder(maxOutput: 1024 * 1024)
        decoder.update(Self.bomb)
        #expect(throws: ZlibError.malformedDeflate(.outputTooLarge)) { try decoder.finish() }
    }

    @Test("output at or under the limit decodes, and matches decode without one")
    func underLimit() throws(ZlibError) {
        let plain = Bytes(Array("hello, bounded world. ".utf8) + Array(repeating: 0x41, count: 5000))
        let wire = Zlib.encode(plain)
        #expect(try Zlib.decode(wire, maxOutput: plain.count) == plain)
        #expect(try Zlib.decode(wire, maxOutput: plain.count + 1) == Zlib.decode(wire))
        var decoder = Zlib.Streaming.Decoder(maxOutput: plain.count)
        decoder.update(wire)
        #expect(try decoder.finish() == plain)
        #expect(throws: ZlibError.malformedDeflate(.outputTooLarge)) {
            try Zlib.decode(wire, maxOutput: plain.count - 1)
        }
    }

    @Test("the other checks still run with a limit")
    func checksStillRun() {
        var wire = Zlib.encode(Bytes(Array("abc".utf8))).storage
        wire[wire.count - 1] ^= 0xFF  // ADLER32
        #expect(throws: ZlibError.adler32Mismatch) { try Zlib.decode(Bytes(wire), maxOutput: 100) }
        #expect(throws: ZlibError.headerCheckFailed) { try Zlib.decode(Bytes([0x78, 0x00, 0, 0, 0, 0, 0, 0]), maxOutput: 100) }
    }
}
