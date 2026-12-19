import Foundation

/// Joins the microphone and the Mac's own sound into one stereo track.
/// Two separate tracks would be simpler, but most players and websites play only the first one.
/// Times are counted in samples from the start of the video. Used only on the recorder's queue.
final class Mixer {
    static let rate = 48_000
    enum Source: Int { case mic = 0, mac = 1 }

    private var left: [Float] = [], right: [Float] = []
    /// The sample number of the first sample that is still waiting here.
    private(set) var base = 0
    private var next: [Int?] = [nil, nil]
    private(set) var late = 0, jumps = 0

    /// Adds sound that belongs at `wanted`. `l` and `r` may be the same.
    func add(_ source: Source, _ l: [Float], _ r: [Float], at wanted: Int) {
        var count = min(l.count, r.count)
        guard count > 2 else { return }
        var at = wanted
        var extra = 0
        if let expected = next[source.rawValue] {
            let off = wanted - expected
            if abs(off) > 4_800 { jumps += 1 } else {
                // Pieces from one source follow each other without a gap. Two clocks never run equally fast,
                // so one sample is added or left out now and then. That cannot be heard.
                at = expected
                if off > 48 { extra = 1 } else if off < -48 { count -= 1 }
            }
        }
        let end = at + count + extra
        next[source.rawValue] = end
        guard end > base else { late += count; return }
        // A wrong time must never fill the memory.
        guard end - base < Mixer.rate * 20 else { return }
        if end - base > left.count {
            let more = end - base - left.count
            left.append(contentsOf: repeatElement(0, count: more))
            right.append(contentsOf: repeatElement(0, count: more))
        }
        let from = max(0, base - at)
        late += from
        for i in from..<(end - at) {
            let k = min(i, count - 1), p = at + i - base
            left[p] += l[k]
            right[p] += r[k]
        }
    }

    /// Everything up to `end`, as left, right, left, right. Silence where nothing came in.
    func take(upTo end: Int) -> [Int16] {
        let n = end - base
        guard n > 0 else { return [] }
        var out = [Int16](repeating: 0, count: n * 2)
        let have = min(n, left.count)
        for i in 0..<have {
            out[2 * i] = Mixer.soft(left[i])
            out[2 * i + 1] = Mixer.soft(right[i])
        }
        left.removeFirst(have)
        right.removeFirst(have)
        base = end
        return out
    }

    /// Two loud sounds together can be too loud. This rounds the top off instead of cutting it.
    private static func soft(_ x: Float) -> Int16 {
        let a = abs(x)
        let y: Float = a <= 0.8 ? a : 0.8 + 0.19 * Float(tanh(Double((a - 0.8) / 0.19)))
        return Int16((x < 0 ? -y : y) * 32_767)
    }
}
