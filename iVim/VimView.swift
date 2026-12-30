//
//  VimView.swift
//  iVim
//
//  Created by Lars Kindler on 31/10/15.
//  Refactored by Terry Chou on 20/07/17
//  Rewritten by Terry Chou on 18/09/18
//  Copyright © 2015 Boogaloo. All rights reserved.
//

import UIKit
import CoreText


final class VimView: UIView {
    private var dirtyRect: CGRect = .zero
    var fgColor: VimColor = 0
    var bgColor: VimColor = 0
    var spColor: VimColor = 0
    var font: CTFont?
    var fontCache = [CTFontSymbolicTraits.RawValue: CTFont]()
    @objc var char_ascent: CGFloat = 0
    var char_descent: CGFloat = 0
    @objc var char_width: CGFloat = 0
    @objc var char_height: CGFloat = 0
    /// what vim has drawn, as large as the window: 15 MB on a big iPhone,
    /// so there is none in the background
    private var buffer: CGContext?
    private(set) var bufferBounds: CGRect = .zero
    private var isBufferReleased = false
}

extension VimView {
    /// make the buffer if there is none or the window has another size now
    /// (rotation); returns whether something drawn earlier is lost
    private func updateBuffer() -> Bool {
        let size = (self.window?.bounds ?? UIScreen.main.bounds).size
        guard !self.isBufferReleased,
            self.buffer == nil || size != self.bufferBounds.size else { return false }
        let isLost = self.buffer != nil
        self.buffer = nil // before making the new one
        UIGraphicsBeginImageContextWithOptions(size, true, 0)
        let ctx = UIGraphicsGetCurrentContext()
        UIGraphicsEndImageContext()
        ctx?.translateBy(x: 0.0, y: size.height)
        ctx?.scaleBy(x: 1.0, y: -1.0)
        self.buffer = ctx
        self.bufferBounds = CGRect(origin: .zero, size: size)
        
        return isLost
    }
    
    /// nil in the background: what vim draws then is skipped, as the whole
    /// screen is drawn by `restoreBuffer()`
    var ctx: CGContext? {
        if self.buffer == nil {
            _ = self.updateBuffer()
        }
        
        return self.buffer
    }
    
    func releaseBuffer() {
        self.isBufferReleased = true
        self.buffer = nil
    }
    
    func restoreBuffer() {
        guard self.isBufferReleased else { return }
        self.isBufferReleased = false
        ivim_redraw_screen()
    }
}

extension Thread {
    static func runOnMainThread(_ task: @escaping () -> Void) {
        if self.isMainThread {
            task()
        } else {
            DispatchQueue.main.async(execute: task)
        }
    }
}

private extension CGRect {
    mutating func safeFormUnion(_ rect: CGRect) {
        // "safe" means not to union with .zero
        // whose result doesn't make sense here
        self = self == .zero ? rect : self.union(rect)
    }
}

extension VimView {    
    private func redrawImmediately() {
        // force the redraw happen immediately
//        RunLoop.main.run(mode: .tracking, before: Date())
    }
    
    func markRectNeedsDisplay(_ rect: CGRect) {
//        NSLog("dirty rect \(self.dirtyRect) new rect \(rect)")
        self.dirtyRect.safeFormUnion(rect)
//        self.markNeedsDisplay()
    }
    
    func markNeedsDisplay() {
        Thread.runOnMainThread {
            self.setNeedsDisplay(self.dirtyRect)
            self.dirtyRect = .zero
        }
    }
    
    func flush(_ redrawImmediately: Bool) {
        self.markNeedsDisplay()
        if redrawImmediately {
            self.redrawImmediately()
        }
//        if self.dirtyRect != .zero {
//            self.redrawImmediately()
//            self.dirtyRect = .zero
//        }
//        NSLog("\(#function)")
    }
    
    @objc func initFont(_ fontInfo: String?) -> CTFont {
        let (f, a, d, w, h) = gFM.initializeFont(fontInfo)
        self.char_ascent = a
        self.char_descent = d
        self.char_width = w
        self.char_height = h
        self.font = f
        self.fontCache.removeAll()
        
        return f
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        self.resizeShell()
    }
    
    @objc func resizeShell() {
        let f = self.frame
//        print("resize shell", f)
        let isLost = self.updateBuffer()
        ivim_resize_shell(CInt(f.width), CInt(f.height))
        if isLost {
            ivim_redraw_screen()
        }
    }
    
    override func draw(_ rect: CGRect) {
        guard let img = self.ctx?.makeImage(),
            let ctx = UIGraphicsGetCurrentContext()
            else { return }
        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.draw(img, in: self.bufferBounds)
        ctx.restoreGState()
    }
}
