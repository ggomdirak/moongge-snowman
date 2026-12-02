import AppKit

// v1.2 sound (off until you turn it on in the menu). Everything is made
// right here in code: a music-box / bell voice playing old public-domain
// carol melodies (no lyrics), and a short "ding". No sound files from
// anywhere, no network. Volume and songs live in Config.swift (SoundConfig).

/// One note: MIDI number (0 = rest) and length in beats.
struct Note { let midi: Int; let beats: Double }

struct Carol {
    let id: String
    let title: String
    let bpm: Double
    let notes: [Note]
}

enum Synth {
    static let rate = 22_050.0

    /// Music-box voice: a quick attack, a long fading tail, a few partials.
    static func addNote(_ buf: inout [Float], at start: Int, midi: Int, seconds: Double, gain: Float) {
        guard midi > 0 else { return }
        let f = 440 * pow(2, Double(midi - 69) / 12)
        let tail = seconds + 0.9
        let n = Int(tail * rate)
        let partials: [(Double, Double, Double)] = [(1, 1.0, 1.0), (2, 0.32, 1.8), (3, 0.12, 2.6), (4.2, 0.05, 4.0)]
        for i in 0..<n where start + i < buf.count {
            let t = Double(i) / rate
            let attack = min(1, t / 0.004)
            var v = 0.0
            for (mul, amp, fast) in partials {
                v += amp * exp(-t * 2.4 * fast) * sin(2 * .pi * f * mul * t)
            }
            buf[start + i] += Float(v * attack) * gain
        }
    }

    /// The melody alone, in the music-box voice.
    static func render(_ c: Carol) -> [Float] {
        let beat = 60 / c.bpm
        let total = c.notes.reduce(0) { $0 + $1.beats } * beat + 1.2
        var buf = [Float](repeating: 0, count: Int(total * rate))
        var t = 0.0
        for n in c.notes {
            addNote(&buf, at: Int(t * rate), midi: n.midi, seconds: n.beats * beat, gain: 0.5)
            t += n.beats * beat
        }
        normalize(&buf, peak: 0.8)
        return buf
    }

    /// A short bell "ding": two notes a fifth apart.
    static func ding() -> [Float] {
        var buf = [Float](repeating: 0, count: Int(0.9 * rate))
        addNote(&buf, at: 0, midi: 88, seconds: 0.1, gain: 0.5)
        addNote(&buf, at: Int(0.07 * rate), midi: 95, seconds: 0.1, gain: 0.35)
        normalize(&buf, peak: 0.7)
        return buf
    }

    static func normalize(_ buf: inout [Float], peak: Float) {
        let m = buf.reduce(Float(0)) { max($0, abs($1)) }
        guard m > 0 else { return }
        let k = peak / m
        for i in buf.indices { buf[i] *= k }
    }

    /// 16-bit mono WAV in memory.
    static func wav(_ buf: [Float]) -> Data {
        var d = Data()
        func u32(_ v: UInt32) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 4)) }
        func u16(_ v: UInt16) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 2)) }
        let bytes = UInt32(buf.count * 2)
        d.append(contentsOf: Array("RIFF".utf8)); u32(36 + bytes)
        d.append(contentsOf: Array("WAVEfmt ".utf8)); u32(16); u16(1); u16(1)
        u32(UInt32(rate)); u32(UInt32(rate) * 2); u16(2); u16(16)
        d.append(contentsOf: Array("data".utf8)); u32(bytes)
        var pcm = [Int16](repeating: 0, count: buf.count)
        for (i, v) in buf.enumerated() { pcm[i] = Int16(max(-1, min(1, v)) * 32_000) }
        pcm.withUnsafeBufferPointer { d.append(Data(buffer: $0)) }
        return d
    }
}

/// Plays the ding and the carols. Off unless `on`.
final class SoundPlayer: NSObject, NSSoundDelegate {
    var on = false { didSet { if !on { stopCarol() } } }
    private(set) var playing: String?
    private var carol: NSSound?
    private var dingSound: NSSound?
    private var queue: [Carol] = []
    private var cache: [String: Data] = [:]

    func ding() {
        guard on else { return }
        if dingSound == nil { dingSound = NSSound(data: Synth.wav(Synth.ding())) }
        dingSound?.volume = Float(SoundConfig.dingVolume)
        dingSound?.stop()
        dingSound?.play()
    }

    /// Play one carol over and over, or (id "all") each in turn, over and over.
    func play(_ id: String) {
        guard on else { return }
        stopCarol()
        queue = id == SoundConfig.allId ? SoundConfig.carols : SoundConfig.carols.filter { $0.id == id }
        guard !queue.isEmpty else { return }
        playing = id
        next(0)
    }

    private func next(_ i: Int) {
        guard on, playing != nil, !queue.isEmpty else { return }
        let c = queue[i % queue.count]
        let data = cache[c.id] ?? Synth.wav(Synth.render(c))
        cache[c.id] = data
        let s = NSSound(data: data)
        s?.volume = Float(SoundConfig.carolVolume)
        s?.delegate = self
        carol = s
        index = i
        s?.play()
    }

    private var index = 0

    func sound(_ sound: NSSound, didFinishPlaying ok: Bool) {
        guard ok, sound === carol, playing != nil else { return }
        // a short breath between songs, then the next (or the same) one
        DispatchQueue.main.asyncAfter(deadline: .now() + SoundConfig.gapSeconds) { [weak self] in
            guard let self, self.carol === sound, self.playing != nil else { return }
            self.next(self.index + 1)
        }
    }

    func stopCarol() {
        playing = nil
        carol?.delegate = nil
        carol?.stop()
        carol = nil
    }
}

#if DEVTOOLS
/// Developer: --sound-check (numbers only, plays nothing) and
/// --render-sound <folder> (writes the ding and each carol as .wav to listen to).
enum SoundDev {
    static func run(_ args: [String]) -> Int32? {
        if args.contains("--sound-check") { return check() }
        if let i = args.firstIndex(of: "--render-sound"), i + 1 < args.count {
            let dir = URL(fileURLWithPath: args[i + 1], isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            var files: [(String, [Float])] = [("ding", Synth.ding())]
            files += SoundConfig.carols.map { ($0.id, Synth.render($0)) }
            for (name, buf) in files {
                let url = dir.appendingPathComponent("\(name).wav")
                try? Synth.wav(buf).write(to: url)
                print("\(url.lastPathComponent)  \(String(format: "%.1f", Double(buf.count) / Synth.rate)) s")
            }
            return 0
        }
        return nil
    }

    static func check() -> Int32 {
        var bad = 0, n = 0
        func ok(_ c: Bool, _ what: String) { n += 1; if !c { bad += 1; print("BAD \(what)") } else { print("ok   \(what)") } }
        ok(!SoundPlayer().on, "sound starts off")
        ok(SoundConfig.carolVolume <= 0.5 && SoundConfig.dingVolume <= 0.5, "volume 0.5 or less (carols \(SoundConfig.carolVolume), ding \(SoundConfig.dingVolume))")
        let p = SoundPlayer()
        p.play("jingle")
        ok(p.playing == nil, "with sound off a carol does not start")
        ok(SoundConfig.carols.count >= 3 && Set(SoundConfig.carols.map(\.id)).count == SoundConfig.carols.count, "\(SoundConfig.carols.count) carols")
        for c in SoundConfig.carols {
            let buf = Synth.render(c)
            let secs = Double(buf.count) / Synth.rate
            let peak = buf.reduce(Float(0)) { max($0, abs($1)) }
            ok(buf.allSatisfy { $0.isFinite } && peak <= 0.81 && peak > 0.5, "\(c.title): clean level (peak \(String(format: "%.2f", peak)))")
            ok(secs > 8 && secs < 60, "\(c.title): \(String(format: "%.1f", secs)) s")
            ok(c.notes.allSatisfy { $0.midi == 0 || (55...96).contains($0.midi) } && c.notes.allSatisfy { $0.beats > 0 }, "\(c.title): notes in a music-box range")
        }
        let d = Synth.ding()
        ok(Double(d.count) / Synth.rate < 1, "ding is short")
        let w = Synth.wav(d)
        ok(w.count == 44 + d.count * 2 && String(data: w.prefix(4), encoding: .ascii) == "RIFF", "wav is well formed")
        print(bad == 0 ? "ok: \(n) checks" : "\(bad) of \(n) problems")
        return bad == 0 ? 0 : 1
    }
}
#endif
