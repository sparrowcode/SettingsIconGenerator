import CoreGraphics
import SwiftUI
import XCTest
#if canImport(UIKit) && !os(watchOS)
import UIKit
#endif
@testable import SettingsIconGenerator

/* Своя картинка на плашке: та же плашка, что у символьной иконки. */
final class CustomImageTests: XCTestCase {

    func testLayoutWithoutGlyph() {
        let iOS = SettingsIconLayout(systemName: nil, size: .standard, metrics: .iOS)
        XCTAssertEqual(iOS.plateSide, 27.9, accuracy: 0.0001)
        XCTAssertEqual(iOS.frameSide, 31)
        let macOS = SettingsIconLayout(systemName: nil, size: .standard, metrics: .macOS)
        XCTAssertEqual(macOS.plateSide, 20, accuracy: 0.0001)
        XCTAssertEqual(macOS.frameSide, 20, accuracy: 0.0001)
        XCTAssertEqual(macOS.rim, SettingsIconLayout(systemName: "gear", size: .standard, metrics: .macOS).rim)
    }

    #if canImport(UIKit) && !os(watchOS)
    /* Картинка 2:1 заливает плашку целиком: канвас — ровно плашка, по форме совпадает с плашкой символьной иконки. */
    func testImageFillsSymbolPlate() throws {
        let source = UIGraphicsImageRenderer(size: CGSize(width: 200, height: 100)).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 200, height: 100))
        }
        for size in [SettingsIconSize.standard, .custom(26), .custom(40)] {
            let symbol = try XCTUnwrap(UIImage.generateSettingsIcon("bell.fill", backgroundColor: .systemBlue, size: size))
            let custom = try XCTUnwrap(UIImage.generateSettingsIcon(image: source, size: size))
            let layout = SettingsIconLayout(systemName: nil, size: size)
            XCTAssertEqual(custom.size.width, layout.plateSide, accuracy: 1 / custom.scale)
            XCTAssertEqual(custom.size.height, layout.plateSide, accuracy: 1 / custom.scale)
            /* По центру канваса символьной иконки картинка ложится ровно на её плашку. */
            let format = UIGraphicsImageRendererFormat()
            format.scale = symbol.scale
            let centered = UIGraphicsImageRenderer(size: symbol.size, format: format).image { _ in
                custom.draw(at: CGPoint(x: (symbol.size.width - custom.size.width) / 2, y: (symbol.size.height - custom.size.height) / 2))
            }
            let symbolMask = try opaqueMask(symbol)
            let customMask = try opaqueMask(centered)
            XCTAssertEqual(symbolMask.count, customMask.count)
            let differing = zip(symbolMask, customMask).filter { $0 != $1 }.count
            let covered = symbolMask.filter { $0 }.count
            /* Расходиться могут только пиксели сглаженного края. */
            XCTAssertLessThan(Double(differing) / Double(covered), 0.03, "\(size)")
        }
    }

    /* В SwiftUI картинка встаёт в ту же рамку и ту же плашку, что символьная иконка. */
    @MainActor
    func testSwiftUIImageFillsSymbolPlate() throws {
        guard #available(iOS 16, *) else { throw XCTSkip("ImageRenderer с iOS 16") }
        let source = Image(uiImage: UIGraphicsImageRenderer(size: CGSize(width: 100, height: 200)).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 100, height: 200))
        })
        func render(_ view: some View) throws -> CGImage {
            let renderer = ImageRenderer(content: view)
            renderer.scale = 3
            return try XCTUnwrap(renderer.cgImage)
        }
        let symbol = try render(SettingsIcon(systemName: "bell.fill", backgroundColor: .blue))
        let custom = try render(SettingsIcon(image: source))
        XCTAssertEqual(custom.width, symbol.width)
        XCTAssertEqual(custom.height, symbol.height)
        let symbolMask = try opaqueMask(symbol)
        let customMask = try opaqueMask(custom)
        let differing = zip(symbolMask, customMask).filter { $0 != $1 }.count
        XCTAssertLessThan(Double(differing) / Double(symbolMask.filter { $0 }.count), 0.03)
    }

    private func opaqueMask(_ image: UIImage) throws -> [Bool] {
        try opaqueMask(XCTUnwrap(image.cgImage))
    }

    private func opaqueMask(_ cgImage: CGImage) throws -> [Bool] {
        let width = cgImage.width, height = cgImage.height
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        let data = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        return (0..<(width * height)).map { data[$0 * 4 + 3] > 127 }
    }
    #endif
}
