//
//  EditedStatusTableCellView.swift
//  Mastonaut
//
//  Created by Sören Kuklau on 07.01.23.
//  Copyright © 2023 Bruno Philipe. All rights reserved.
//

import Cocoa
import CoreTootin
import MastodonKit

class EditedStatusTableCellView: NSTableCellView {
    @IBOutlet private unowned var authorNameButton: NSButton!
    @IBOutlet private unowned var authorAccountLabel: NSTextField!
    @IBOutlet private unowned var statusLabel: AttributedLabel!
    @IBOutlet private unowned var timeLabel: NSTextField!

    @IBOutlet var contentWarningContainer: BorderView!
    @IBOutlet var contentWarningLabel: AttributedLabel!

    override func awakeFromNib() {
        super.awakeFromNib()

        /// BUG: outlets will be `nil` if window has been restored (e.g., after app relaunch) (see #88)
        if let timeLabel {
            timeLabel.formatter = RelativeDateFormatter.shared
        }
    }

    @objc internal private(set) dynamic
    var cellModel: StatusEditCellModel?

    func set(forStatus status: Status, displayedStatusEdit statusEdit: StatusEdit, previousStatusEdit: StatusEdit?, activeInstance: Instance) {
        let cellModel = StatusEditCellModel(statusEdit: statusEdit)
        self.cellModel = cellModel

        authorNameButton.set(stringValue: status.authorName,
                             applyingAttributes: fontService().authorAttributes(),
                             applyingEmojis: status.account.cacheableEmojis)

        authorAccountLabel.stringValue = status.account.uri(in: activeInstance)
        timeLabel.objectValue = statusEdit.createdAt
        timeLabel.toolTip = DateFormatter.longDateFormatter.string(from: statusEdit.createdAt)

        contentWarningContainer.isHidden = true

        // https://github.com/chucker/Mastonaut/issues/79 unclear why needed (otherwise set to pink)
        contentWarningLabel.backgroundColor = NSColor.clear
        statusLabel.backgroundColor = NSColor.clear

        if let previousStatusEdit {
            let previousContent = previousStatusEdit.attributedContent.string
            let content = statusEdit.attributedContent.string

            statusLabel.attributedStringValue = NSAttributedString(differencesFrom: previousContent,
                                                                   to: content,
                                                                   attributes: fontService().statusAttributes(),
                                                                   insertedAttributes: Self.insertedAttributes,
                                                                   deletedAttributes: Self.deletedAttributes)
        }
        else {
            statusLabel.attributedStringValue = NSAttributedString(string: statusEdit.attributedContent.string,
                                                                   attributes: fontService().statusAttributes())
        }
    }

    // Translucent, so that the label color stays readable on top in both light and dark mode.
    private static let insertedAttributes: [NSAttributedString.Key: Any] =
        [.backgroundColor: NSColor.systemGreen.withAlphaComponent(0.35)]
    private static let deletedAttributes: [NSAttributedString.Key: Any] =
        [.backgroundColor: NSColor.systemRed.withAlphaComponent(0.35)]

    private func fontService() -> FontService {
        return FontService(font: MastonautPreferences.instance.statusFont)
    }
}
