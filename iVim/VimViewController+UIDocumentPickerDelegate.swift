//
//  VimViewController+UIDocumentPickerDelegate.swift
//  iVim
//
//  Created by Terry on 7/1/17.
//  Copyright © 2017 Boogaloo. All rights reserved.
//

import UIKit
import UniformTypeIdentifiers

private final class VimDocumentPicker: UIDocumentPickerViewController {
    /// what to do with the picked documents
    var urlMode = VimURLMode.open
}

extension VimViewController: UIDocumentPickerDelegate {
    private func showPicker(for types: [UTType], mode: VimURLMode) {
        let picker = VimDocumentPicker(forOpeningContentTypes: types,
                                       asCopy: mode == .copy)
        picker.urlMode = mode
        picker.allowsMultipleSelection = true
        picker.delegate = self
        self.switchExtendedBarTemporarily(hide: true)
        self.present(picker, animated: true, completion: nil)
    }
    
    private func switchExtendedBarTemporarily(hide: Bool) {
        guard #available(iOS 11.0, *),
            self.extendedBarTemporarilyHidden != hide else { return }
        self.extendedBarTemporarilyHidden = self.shouldShowExtendedBar
        self.shouldShowExtendedBar = !hide
        self.reloadInputViews()
    }
    
    @objc func pickDocument() {
        self.showPicker(for: [.item, .folder, .directory], mode: .open)
    }
    
    @objc func importDocument() {
        self.showPicker(for: [.item, .folder, .directory], mode: .copy)
    }
    
    @objc func openDir() {
        self.showPicker(for: [.folder], mode: .open)
    }
    
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        self.switchExtendedBarTemporarily(hide: false)
        let mode = (controller as? VimDocumentPicker)?.urlMode
        for url in urls {
            _ = VimURLHandler(url: url, nonLocalMode: mode)?.open()
        }
    }
    
    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        self.switchExtendedBarTemporarily(hide: false)
//        NSLog("document picker cancelled")
    }
}
