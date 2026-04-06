//
//  image.swift
//  Beigel Bake
//
//  Created by Native on 30/06/2025.
//

import SwiftUI

struct image: View {
    var body: some View {
        Text(/*@START_MENU_TOKEN@*/"Hello, World!"/*@END_MENU_TOKEN@*/)
    }
}

struct CanvasImageItem: Identifiable {
    let id: UUID
    var imageURL: String
    var localImage: UIImage? = nil
    var offset: CGSize = .zero
    var scale: CGFloat = 1.0
    var angle: Angle = .zero
    var isFullWidth: Bool = false // NEW
}


