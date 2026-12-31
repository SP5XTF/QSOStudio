import Foundation

// Zamiennik Accelerate: tylko funkcje używane przez tor odsłuchu, te same wyniki co vDSP (pakowanie i skale zrop).
typealias vDSP_Length = UInt
typealias vDSP_Stride = Int
struct DSPComplex { var real: Float; var imag: Float }
struct DSPSplitComplex { var realp: UnsafeMutablePointer<Float>; var imagp: UnsafeMutablePointer<Float> }

func vDSP_ctoz(_ c: UnsafePointer<DSPComplex>, _: Int, _ z: UnsafePointer<DSPSplitComplex>, _: Int, _ n: UInt) {
    for i in 0..<Int(n) { z.pointee.realp[i] = c[i].real; z.pointee.imagp[i] = c[i].imag }
}
func vDSP_ztoc(_ z: UnsafePointer<DSPSplitComplex>, _: Int, _ c: UnsafeMutablePointer<DSPComplex>, _: Int, _ n: UInt) {
    for i in 0..<Int(n) { c[i] = DSPComplex(real: z.pointee.realp[i], imag: z.pointee.imagp[i]) }
}
func vDSP_vmul(_ a: UnsafePointer<Float>, _: Int, _ b: UnsafePointer<Float>, _: Int, _ c: UnsafeMutablePointer<Float>, _: Int, _ n: UInt) {
    for i in 0..<Int(n) { c[i] = a[i] * b[i] }
}
func vDSP_dotpr(_ a: UnsafePointer<Float>, _: Int, _ b: UnsafePointer<Float>, _: Int, _ c: UnsafeMutablePointer<Float>, _ n: UInt) {
    var v = SIMD8<Float>.zero, i = 0
    let count = Int(n)
    while i + 8 <= count {
        v += UnsafeRawPointer(a + i).loadUnaligned(as: SIMD8<Float>.self) * UnsafeRawPointer(b + i).loadUnaligned(as: SIMD8<Float>.self)
        i += 8
    }
    var s = v.sum()
    while i < count { s += a[i] * b[i]; i += 1 }
    c.pointee = s
}
func vDSP_vsmul(_ a: UnsafePointer<Float>, _: Int, _ b: UnsafePointer<Float>, _ c: UnsafeMutablePointer<Float>, _: Int, _ n: UInt) {
    let k = b.pointee
    for i in 0..<Int(n) { c[i] = a[i] * k }
}
func vDSP_vsma(_ a: UnsafePointer<Float>, _: Int, _ b: UnsafePointer<Float>, _ c: UnsafePointer<Float>, _: Int, _ d: UnsafeMutablePointer<Float>, _: Int, _ n: UInt) {
    let k = b.pointee
    for i in 0..<Int(n) { d[i] = a[i] * k + c[i] }
}
func vDSP_measqv(_ a: UnsafePointer<Float>, _: Int, _ c: UnsafeMutablePointer<Float>, _ n: UInt) {
    var s: Float = 0
    for i in 0..<Int(n) { s += a[i] * a[i] }
    c.pointee = s / Float(n)
}
func vDSP_conv(_ a: UnsafePointer<Float>, _: Int, _ f: UnsafePointer<Float>, _: Int, _ c: UnsafeMutablePointer<Float>, _: Int, _ n: UInt, _ p: UInt) {
    for i in 0..<Int(n) { vDSP_dotpr(a + i, 1, f, 1, c + i, p) }
}
enum vDSP {
    static func multiply(_ k: Float, _ v: [Float]) -> [Float] { v.map { $0 * k } }
    static func multiply(_ a: [Float], _ b: [Float]) -> [Float] { zip(a, b).map { $0 * $1 } }
    static func add(_ a: [Float], _ b: [Float]) -> [Float] { zip(a, b).map { $0 + $1 } }
}

enum vDSP_DFT_Direction { case FORWARD, INVERSE }
final class DFTSetup {
    let n: Int, forward: Bool, wr: [Double], wi: [Double]
    init(_ n: Int, _ forward: Bool) {
        self.n = n; self.forward = forward
        wr = (0..<n / 2).map { cos(2 * .pi * Double($0) / Double(n)) }
        wi = (0..<n / 2).map { -sin(2 * .pi * Double($0) / Double(n)) }
    }
    func fft(_ re: inout [Double], _ im: inout [Double], inverse: Bool) {
        var j = 0
        for i in 1..<n {
            var bit = n >> 1
            while j & bit != 0 { j ^= bit; bit >>= 1 }
            j ^= bit
            if i < j { re.swapAt(i, j); im.swapAt(i, j) }
        }
        var len = 2
        while len <= n {
            for start in stride(from: 0, to: n, by: len) {
                for k in 0..<len / 2 {
                    let w = k * (n / len), c = wr[w], s = inverse ? -wi[w] : wi[w]
                    let a = start + k, b = a + len / 2
                    let x = re[b] * c - im[b] * s, y = re[b] * s + im[b] * c
                    re[b] = re[a] - x; im[b] = im[a] - y; re[a] += x; im[a] += y
                }
            }
            len *= 2
        }
    }
}
typealias vDSP_DFT_Setup = DFTSetup
func vDSP_DFT_zrop_CreateSetup(_: vDSP_DFT_Setup?, _ n: UInt, _ d: vDSP_DFT_Direction) -> vDSP_DFT_Setup? { DFTSetup(Int(n), d == .FORWARD) }
func vDSP_DFT_DestroySetup(_: vDSP_DFT_Setup) {}
func vDSP_DFT_Execute(_ s: vDSP_DFT_Setup, _ ir: [Float], _ ii: [Float], _ or: inout [Float], _ oi: inout [Float]) {
    let n = s.n, h = n / 2
    var re = [Double](repeating: 0, count: n), im = re
    if s.forward {
        for i in 0..<h { re[2 * i] = Double(ir[i]); re[2 * i + 1] = Double(ii[i]) }
        s.fft(&re, &im, inverse: false)
        or[0] = Float(2 * re[0]); oi[0] = Float(2 * re[h])
        for k in 1..<h { or[k] = Float(2 * re[k]); oi[k] = Float(2 * im[k]) }
    } else {
        re[0] = Double(ir[0]); re[h] = Double(ii[0])
        for k in 1..<h { re[k] = Double(ir[k]); im[k] = Double(ii[k]); re[n - k] = re[k]; im[n - k] = -im[k] }
        s.fft(&re, &im, inverse: true)
        for i in 0..<h { or[i] = Float(re[2 * i]); oi[i] = Float(re[2 * i + 1]) }
    }
}
