#if canImport(UIKit) && !os(watchOS)
import UIKit

extension UIImage {

    /* Генерирует иконку в стиле Apple Settings: цветной фон (squircle или circle) с белым SF Symbol по центру.
     Рендерит фон в натуральном размере SF Symbol — без масштабирования, без канвас-ограничений.
     Корректный layout в UIListContentConfiguration обеспечивается через reservedLayoutSize и maximumSize
     на стороне потребителя, а не через размер изображения. Числа берутся из SettingsIconLayout, как в SwiftUI. */
    public static func generateSettingsIcon(
        _ systemName: String,
        backgroundColor: UIColor,
        shape: SettingsIconShape = .platformDefault,
        size: SettingsIconSize = .standard
    ) -> UIImage? {
        let layout = SettingsIconLayout(systemName: systemName, size: size, shape: shape)
        let backgroundColor = layout.usesLightColor
            ? backgroundColor.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
            : backgroundColor

        let backgroundConfig = UIImage.SymbolConfiguration(pointSize: layout.backgroundPoints, weight: .regular)
        guard let background = UIImage(systemName: shape.backgroundSymbolName, withConfiguration: backgroundConfig)?
            .withTintColor(backgroundColor, renderingMode: .alwaysOriginal) else { return nil }

        let gradient = gradientFill(size: background.size, color: backgroundColor, layout: layout)

        /* Фон собирается на непрозрачном слое и обрезается формой в конце, как в SwiftUI:
         градиент прямо по сглаженному краю символа давал тёмную кайму. */
        let backgroundLayer = UIGraphicsImageRenderer(size: background.size).image { context in
            backgroundColor.setFill()
            context.fill(CGRect(origin: .zero, size: background.size))
            gradient?.draw(at: .zero)
            background.draw(at: .zero, blendMode: .destinationIn, alpha: 1)
        }

        let iconConfig = UIImage.SymbolConfiguration(pointSize: layout.glyphPoints, weight: .regular)
        let icon = UIImage(systemName: systemName, withConfiguration: iconConfig)?
            .withTintColor(.white, renderingMode: .alwaysOriginal)

        /* Канвас = натуральный размер фона. Квадрат по большей стороне. */
        let naturalSize = background.size
        let canvasDimension = max(naturalSize.width, naturalSize.height)
        let canvasSize = CGSize(width: canvasDimension, height: canvasDimension)
        let renderer = UIGraphicsImageRenderer(size: canvasSize)

        return renderer.image { context in
            let backgroundOrigin = CGPoint(
                x: (canvasDimension - naturalSize.width) / 2,
                y: (canvasDimension - naturalSize.height) / 2
            )
            backgroundLayer.draw(at: backgroundOrigin)

            if let icon {
                let iconSize = icon.size
                let iconOrigin = CGPoint(
                    x: (canvasDimension - iconSize.width) / 2,
                    y: (canvasDimension - iconSize.height) / 2 + layout.glyphOffset
                )
                context.cgContext.setShadow(
                    offset: CGSize(width: 0, height: layout.shadow.offset),
                    blur: layout.shadow.radius * 2,
                    color: UIColor.black.withAlphaComponent(layout.shadow.opacity).cgColor
                )
                icon.draw(at: iconOrigin)
            }
        }
    }

    /* Своя картинка (логотип, иконка приложения) на плашке того же размера и формы, что у `generateSettingsIcon(_:backgroundColor:)`.
     Картинка заливает плашку целиком, как scaledToFill, и обрезается её формой.
     Канвас — ровно плашка, без полей символа фона: так картинку ставят в ячейку, как иконку приложения в сайдбаре
     Настроек. Чтобы в одном списке встать вровень с символьными иконками, дайте строкам общий reservedLayoutSize. */
    public static func generateSettingsIcon(
        image: UIImage,
        shape: SettingsIconShape = .platformDefault,
        size: SettingsIconSize = .standard
    ) -> UIImage? {
        let layout = SettingsIconLayout(systemName: nil, size: size, shape: shape)
        /* Цвет маски не важен, нужна только альфа. Без alwaysOriginal шаблонный символ рисуется заливкой формы,
         и destinationIn не очищает углы за плашкой. */
        let backgroundConfig = UIImage.SymbolConfiguration(pointSize: layout.backgroundPoints, weight: .regular)
        guard let background = UIImage(systemName: shape.backgroundSymbolName, withConfiguration: backgroundConfig)?
            .withTintColor(.black, renderingMode: .alwaysOriginal),
              image.size.width > 0, image.size.height > 0 else { return nil }

        /* Плашка стоит по центру символа фона: символ сдвигается так, чтобы его центр лёг в центр канваса. */
        let side = layout.plateSide
        let backgroundOrigin = CGPoint(
            x: (side - background.size.width) / 2,
            y: (side - background.size.height) / 2
        )
        /* Заливка: картинка вписывается по меньшей стороне и выходит за плашку по большей. */
        let scale = max(side / image.size.width, side / image.size.height)
        let filled = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let imageRect = CGRect(x: (side - filled.width) / 2, y: (side - filled.height) / 2, width: filled.width, height: filled.height)

        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { _ in
            image.draw(in: imageRect)
            background.draw(at: backgroundOrigin, blendMode: .destinationIn, alpha: 1)
        }
    }

    /* Верх фона светлее низа: цвета градиента стоят на тех же высотах, где замерены, за ними продолжаются. Как в SwiftUI-версии. */
    private static func gradientFill(size: CGSize, color: UIColor, layout: SettingsIconLayout) -> UIImage? {
        guard layout.hasGradient,
              let sRGB = CGColorSpace(name: CGColorSpace.sRGB),
              let components = SettingsIconColor(color.cgColor),
              let gradient = layout.fill(for: components) else { return nil }
        let alpha = color.cgColor.alpha

        func cgColor(_ value: SettingsIconColor) -> CGColor {
            CGColor(colorSpace: sRGB, components: [value.red, value.green, value.blue, alpha])!
        }
        guard let fill = CGGradient(
            colorsSpace: sRGB,
            colors: [cgColor(gradient.top), cgColor(gradient.bottom)] as CFArray,
            locations: [gradient.topLocation, gradient.bottomLocation]
        ) else { return nil }

        return UIGraphicsImageRenderer(size: size).image { context in
            context.cgContext.drawLinearGradient(
                fill,
                start: .zero,
                end: CGPoint(x: 0, y: size.height),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }
    }
}
#endif
