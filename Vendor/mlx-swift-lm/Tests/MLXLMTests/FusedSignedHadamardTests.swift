import Foundation
import MLX
import XCTest

@testable import MLXLMCommon

/// The fused kernel must give what the stock three-op path gives, for every type and block size
/// it accepts, and step aside for what it does not.
final class FusedSignedHadamardTests: XCTestCase {

    private static func stock(_ x: MLXArray, signs: MLXArray, blockSize: Int) -> MLXArray {
        let scale = 1 / Float(blockSize).squareRoot()
        let rotated = hadamardTransform((x.asType(.float32) * signs).reshaped(-1, blockSize), scale: scale)
        return rotated.reshaped(x.shape).asType(x.dtype)
    }

    func testMatchesTheStockPathForEachTypeAndBlock() {
        MLXRandom.seed(6)
        for (blockSize, rows) in [(32, 3), (256, 1), (1024, 2)] {
            let columns = blockSize * 2
            let signs = sign(MLXRandom.normal([columns]) + 0.01)
            for dtype in [DType.float32, .float16] {
                let x = MLXRandom.normal([rows, columns]).asType(dtype)
                let fused = FusedSignedHadamard.forward(
                    x, signs: signs, blockSize: blockSize, scale: 1 / Float(blockSize).squareRoot())
                let expected = Self.stock(x, signs: signs, blockSize: blockSize)
                let tolerance = dtype == .float32 ? 1e-5 : 2e-3
                XCTAssertEqual(fused?.dtype, dtype)
                XCTAssertTrue(
                    fused?.allClose(expected, rtol: tolerance, atol: tolerance).item(Bool.self) ?? false,
                    "block \(blockSize) \(dtype): \(fused.map { "\($0)" } ?? "nil") vs \(expected)")
            }
        }
    }

    func testLeavesWhatItDoesNotCoverToTheStockPath() {
        let x = MLXRandom.normal([2, 64])
        XCTAssertNil(FusedSignedHadamard.forward(x, signs: MLXArray.ones([64], dtype: .float16), blockSize: 32, scale: 1))
        XCTAssertNil(FusedSignedHadamard.forward(x.asType(.bfloat16), signs: MLXArray.ones([64]), blockSize: 32, scale: 1))
        XCTAssertNil(FusedSignedHadamard.forward(x, signs: MLXArray.ones([64]), blockSize: 2048, scale: 1))
        XCTAssertNil(FusedSignedHadamard.forward(x, signs: MLXArray.ones([64]), blockSize: 16, scale: 1))
        XCTAssertNil(FusedSignedHadamard.forward(x, signs: MLXArray.ones([32]), blockSize: 32, scale: 1))
    }
}
