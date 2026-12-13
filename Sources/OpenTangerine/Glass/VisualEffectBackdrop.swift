//
//  VisualEffectBackdrop.swift
//  OpenTangerine
//
//  NSVisualEffectView shaped by any SwiftUI Shape. Behind-window blur ignores
//  SwiftUI clipping, so the shape is applied through maskImage instead.
//

import AppKit
import SwiftUI

struct VisualEffectBackdrop<S: Shape>: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    var blending: NSVisualEffectView.BlendingMode
    var shape: S

    func makeNSView(context: Context) -> ShapedVisualEffectView {
        let view = ShapedVisualEffectView()
        view.state = .active
        view.blendingMode = blending
        view.material = material
        let shape = self.shape
        view.maskPath = { rect in shape.path(in: rect).cgPath }
        return view
    }

    func updateNSView(_ view: ShapedVisualEffectView, context: Context) {
        if view.material != material { view.material = material }
        if view.blendingMode != blending { view.blendingMode = blending }
        let shape = self.shape
        view.maskPath = { rect in shape.path(in: rect).cgPath }
        view.refreshMask()
    }
}

final class ShapedVisualEffectView: NSVisualEffectView {
    var maskPath: ((CGRect) -> CGPath)?
    private var maskedSize: CGSize = .zero

    override func layout() {
        super.layout()
        if bounds.size != maskedSize { refreshMask() }
    }

    func refreshMask() {
        let size = bounds.size
        maskedSize = size
        guard size.width > 0, size.height > 0, let maskPath else {
            maskImage = nil
            return
        }
        let path = maskPath(CGRect(origin: .zero, size: size))
        maskImage = NSImage(size: size, flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.addPath(path)
            context.setFillColor(NSColor.black.cgColor)
            context.fillPath()
            return true
        }
    }
}
