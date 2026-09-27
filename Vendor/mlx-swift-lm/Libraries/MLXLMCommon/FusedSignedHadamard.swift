// BEGIN local addition 6
import Foundation
import MLX

/// One Metal kernel for ``SignedBlockHadamard/forward(_:signs:)``: flips the signs, transforms
/// each block and casts back. The stock path is three launches (a fused cast·multiply, the
/// Hadamard kernel, a cast); with about 400 rotated linears per token, decode on an M1 Max spent
/// 5 ms of every 50 ms token in them; one launch instead of three returns 3 ms (20.1 → 21.4 tok/s).
enum FusedSignedHadamard {
    /// A block of N = A × 32 elements is a 32-column table of A rows: first H₃₂ along each row
    /// (the 32 lanes of a SIMD group, exchanging with `simd_shuffle_xor`), one transpose through
    /// threadgroup memory, then H_A along each column the same way. One barrier instead of
    /// log₂(N). Each SIMD group holds A / G rows, G groups per block.
    static func threads(blockSize: Int) -> Int { 32 * max(1, blockSize / 128) }

    /// The body MLX wraps into a kernel. `x` is row-contiguous with the block size dividing its
    /// last axis, `signs` one float per column (`signs_shape[0]` columns), `out` has x's type.
    /// Templates: `T` (x and out element type), `N` (block size, 32…1024), `ScaleBits` (the bits
    /// of the float scale, so the kernel multiplies by exactly the value the stock path uses).
    static let source = """
        constexpr uint B = 32;
        constexpr uint A = uint(N) / B;
        constexpr uint G = A >= 4 ? A / 4 : 1;
        constexpr uint R = A / G;
        constexpr uint RC = B / G;
        const uint g = simdgroup_index_in_threadgroup;
        const uint l = thread_index_in_simdgroup;
        const uint base = threadgroup_position_in_grid.x * uint(N);
        const uint column = base % uint(signs_shape[0]);
        const float scale = as_type<float>(uint(ScaleBits));
        float v[R];
        for (uint k = 0; k < R; k++) {
            const uint i = (g + G * k) * B + l;
            v[k] = float(x[base + i]) * signs[column + i];
            for (uint h = 1; h < B; h <<= 1) {
                const float partner = simd_shuffle_xor(v[k], h);
                v[k] = (l & h) ? partner - v[k] : v[k] + partner;
            }
        }
        if (A == 1) {
            out[base + l] = T(v[0] * scale);
        } else {
            threadgroup float buf[N];
            for (uint k = 0; k < R; k++) {
                buf[(g + G * k) * B + l] = v[k];
            }
            threadgroup_barrier(mem_flags::mem_threadgroup);
            float u[RC];
            for (uint k = 0; k < RC; k++) {
                const uint c = g + G * k;
                u[k] = l < A ? buf[l * B + c] : 0.0f;
                for (uint h = 1; h < A; h <<= 1) {
                    const float partner = simd_shuffle_xor(u[k], h);
                    u[k] = (l & h) ? partner - u[k] : u[k] + partner;
                }
                if (l < A) {
                    out[base + l * B + c] = T(u[k] * scale);
                }
            }
        }
        """

    private static let kernel = MLXFast.metalKernel(
        name: "signed_block_hadamard", inputNames: ["x", "signs"], outputNames: ["out"],
        source: source, ensureRowContiguous: true)

    /// `scale · H·(signs ⊙ x)` per block along the last axis, or nil when the kernel does not
    /// cover the case and the caller takes the stock path: x float16 or float32 and not empty,
    /// signs float32 with one entry per column, the block size a power of two from 32 to 1024
    /// that divides the columns.
    static func forward(_ x: MLXArray, signs: MLXArray, blockSize: Int, scale: Float) -> MLXArray? {
        guard x.dtype == .float16 || x.dtype == .float32, signs.dtype == .float32,
            signs.ndim == 1, x.ndim >= 1, x.dim(-1) == signs.dim(0), x.size > 0,
            blockSize >= 32, blockSize <= 1024, blockSize & (blockSize - 1) == 0,
            x.dim(-1) % blockSize == 0
        else { return nil }
        let blocks = x.size / blockSize
        let threads = threads(blockSize: blockSize)
        return kernel(
            [x, signs],
            template: [("T", x.dtype), ("N", blockSize), ("ScaleBits", Int(scale.bitPattern))],
            grid: (threads * blocks, 1, 1), threadGroup: (threads, 1, 1),
            outputShapes: [x.shape], outputDTypes: [x.dtype])[0]
    }
}
// END local addition 6
