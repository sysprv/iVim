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
    
    /// without this iOS takes the one of the presenting controller, and
    /// iVim's extended bar covers the picker
    override var inputAccessoryView: UIView? {
        return nil
    }
}

extension VimViewController: UIDocumentPickerDelegate {
    private func showPicker(for types: [UTType], mode: VimURLMode) {
        let picker = VimDocumentPicker(forOpeningContentTypes: types,
                                       asCopy: mode == .copy)
        picker.urlMode = mode
        picker.allowsMultipleSelection = true
        picker.delegate = self
        self.present(picker, animated: true, completion: nil)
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
        let mode = (controller as? VimDocumentPicker)?.urlMode
        for url in urls {
            _ = VimURLHandler(url: url, nonLocalMode: mode)?.open()
        }
    }
}
