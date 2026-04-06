//
//  text.swift
//  Beigel Bake
//
//  Created by Native on 30/06/2025.
//

import SwiftUI

struct text: View {
    var body: some View {
        Text(/*@START_MENU_TOKEN@*/"Hello, World!"/*@END_MENU_TOKEN@*/)
    }
}

struct CanvasTextItem: Identifiable {
    let id: UUID
    var content: String
    var font: String
    var color: Color
    var alignment: TextAlignment
    var offset: CGSize = .zero
    var scale: CGFloat = 1.0
    var angle: Angle = .zero
    var finalHeight: CGFloat? = nil
    var isEditing: Bool = false
    var isBold: Bool = false // ✅ NEW
}

func estimatedTextHeight(_ text: String, font: String, scale: CGFloat) -> CGFloat {
    let fontSize: CGFloat = 24 * scale
    let uiFont = UIFont(name: font == "System" ? UIFont.systemFont(ofSize: fontSize).fontName : font, size: fontSize) ?? .systemFont(ofSize: fontSize)
    let paragraphStyle = NSMutableParagraphStyle()
    paragraphStyle.lineBreakMode = .byWordWrapping

    let attributes: [NSAttributedString.Key: Any] = [
        .font: uiFont,
        .paragraphStyle: paragraphStyle
    ]
    
    let width = UIScreen.main.bounds.width * 0.9
    let boundingBox = NSString(string: text).boundingRect(
        with: CGSize(width: width, height: .greatestFiniteMagnitude),
        options: [.usesLineFragmentOrigin, .usesFontLeading],
        attributes: attributes,
        context: nil
    )

    return max(boundingBox.height + 24, 50) // ensure minimum 50
}

struct CanvasText: Identifiable {
    let id: UUID
    var content: String
    var font: String
    var color: Color
    var alignment: TextAlignment
    var offset: CGSize = .zero
    var scale: CGFloat = 1.0
    var angle: Angle = .zero

    init(
        id: UUID = UUID(),
        content: String,
        font: String,
        color: Color,
        alignment: TextAlignment,
        offset: CGSize = .zero,
        scale: CGFloat = 1.0,
        angle: Angle = .zero
    ) {
        self.id = id
        self.content = content
        self.font = font
        self.color = color
        self.alignment = alignment
        self.offset = offset
        self.scale = scale
        self.angle = angle
    }
}


func estimatedTextWidth(_ text: String, fontName: String, fontSize: CGFloat, scale: CGFloat) -> CGFloat {
    let font = UIFont(name: fontName == "System" ? UIFont.systemFont(ofSize: fontSize).fontName : fontName, size: fontSize * scale) ?? UIFont.systemFont(ofSize: fontSize)
    let attributes = [NSAttributedString.Key.font: font]
    let size = (text as NSString).size(withAttributes: attributes)
    return size.width
}
