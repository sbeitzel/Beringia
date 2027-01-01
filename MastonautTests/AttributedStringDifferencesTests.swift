//
//  AttributedStringDifferencesTests.swift
//  MastonautTests
//

import AppKit
@testable import Mastonaut
import XCTest

class AttributedStringDifferencesTests: XCTestCase {
    private static let change = NSAttributedString.Key("change")

    /// Marks deletions as `[-text-]` and insertions as `{+text+}`.
    private func markedDifferences(from oldText: String, to newText: String) -> String {
        let differences = NSAttributedString(differencesFrom: oldText,
                                             to: newText,
                                             insertedAttributes: [Self.change: "insert"],
                                             deletedAttributes: [Self.change: "delete"])
        var result = ""

        differences.enumerateAttribute(Self.change, in: NSRange(location: 0, length: differences.length)) { value, range, _ in
            let text = differences.attributedSubstring(from: range).string

            switch value as? String {
            case "insert": result += "{+\(text)+}"
            case "delete": result += "[-\(text)-]"
            default: result += text
            }
        }

        return result
    }

    func testInsertions() {
        XCTAssertEqual(markedDifferences(from: "bd", to: "abcde"), "{+a+}b{+c+}d{+e+}")
    }

    func testDeletions() {
        XCTAssertEqual(markedDifferences(from: "abcde", to: "bd"), "[-a-]b[-c-]d[-e-]")
    }

    func testReplacementShowsDeletionFirst() {
        XCTAssertEqual(markedDifferences(from: "I like cats.", to: "I like dogs."), "I like [-cat-]{+dog+}s.")
    }

    func testReplacingEverything() {
        XCTAssertEqual(markedDifferences(from: "abc", to: "xyz"), "[-abc-]{+xyz+}")
    }

    func testIdenticalText() {
        XCTAssertEqual(markedDifferences(from: "Same\ntext", to: "Same\ntext"), "Same\ntext")
    }

    func testEmptyText() {
        XCTAssertEqual(markedDifferences(from: "", to: ""), "")
        XCTAssertEqual(markedDifferences(from: "", to: "new"), "{+new+}")
        XCTAssertEqual(markedDifferences(from: "old", to: ""), "[-old-]")
    }

    func testMultiPartCharactersAreNotSplit() {
        // These pairs share some of their Unicode scalars.
        XCTAssertEqual(markedDifferences(from: "a👍🏻b", to: "a👍🏿b"), "a[-👍🏻-]{+👍🏿+}b")
        XCTAssertEqual(markedDifferences(from: "👨‍👩‍👧", to: "👨‍👩‍👧‍👦"), "[-👨‍👩‍👧-]{+👨‍👩‍👧‍👦+}")
        XCTAssertEqual(markedDifferences(from: "🇩🇪", to: "🇩🇰"), "[-🇩🇪-]{+🇩🇰+}")
        XCTAssertEqual(markedDifferences(from: "cafe", to: "cafe\u{301}"), "caf[-e-]{+e\u{301}+}")
    }

    func testAttributesAreCombined() {
        let base = NSAttributedString.Key("base")
        let differences = NSAttributedString(differencesFrom: "ab",
                                             to: "ac",
                                             attributes: [base: "base", Self.change: "none"],
                                             insertedAttributes: [Self.change: "insert"],
                                             deletedAttributes: [Self.change: "delete"])

        XCTAssertEqual(differences.string, "abc")

        for (index, change) in ["none", "delete", "insert"].enumerated() {
            let attributes = differences.attributes(at: index, effectiveRange: nil)
            XCTAssertEqual(attributes[base] as? String, "base")
            XCTAssertEqual(attributes[Self.change] as? String, change)
        }
    }
}
