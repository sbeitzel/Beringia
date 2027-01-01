//
//  NSAttributedString+Differences.swift
//  Mastonaut
//

import Foundation

extension NSAttributedString {
    /// Builds a string that shows how `oldText` became `newText`: unchanged, deleted and inserted text in reading
    /// order, with deletions before the insertions that replace them.
    ///
    /// Compares whole characters, so an emoji or accented letter is never split.
    ///
    /// - Parameters:
    ///   - attributes: Applied to all of the text.
    ///   - insertedAttributes: Added to text that is only in `newText`.
    ///   - deletedAttributes: Added to text that is only in `oldText`.
    convenience init(differencesFrom oldText: String,
                     to newText: String,
                     attributes: [Key: Any] = [:],
                     insertedAttributes: [Key: Any],
                     deletedAttributes: [Key: Any])
    {
        let old = Array(oldText)
        let new = Array(newText)
        var deletedOffsets = Set<Int>()
        var insertedOffsets = Set<Int>()

        for change in new.difference(from: old) {
            switch change {
            case let .remove(offset, _, _): deletedOffsets.insert(offset)
            case let .insert(offset, _, _): insertedOffsets.insert(offset)
            }
        }

        let result = NSMutableAttributedString()
        var oldIndex = 0
        var newIndex = 0

        func append(_ characters: ArraySlice<Character>, adding extraAttributes: [Key: Any] = [:]) {
            guard !characters.isEmpty else { return }
            result.append(NSAttributedString(string: String(characters),
                                             attributes: attributes.merging(extraAttributes) { $1 }))
        }

        while oldIndex < old.count || newIndex < new.count {
            let deletionStart = oldIndex
            while deletedOffsets.contains(oldIndex) { oldIndex += 1 }
            append(old[deletionStart ..< oldIndex], adding: deletedAttributes)

            let insertionStart = newIndex
            while insertedOffsets.contains(newIndex) { newIndex += 1 }
            append(new[insertionStart ..< newIndex], adding: insertedAttributes)

            let unchangedStart = newIndex
            while oldIndex < old.count, newIndex < new.count,
                  !deletedOffsets.contains(oldIndex), !insertedOffsets.contains(newIndex)
            {
                oldIndex += 1
                newIndex += 1
            }
            append(new[unchangedStart ..< newIndex])
        }

        self.init(attributedString: result)
    }
}
