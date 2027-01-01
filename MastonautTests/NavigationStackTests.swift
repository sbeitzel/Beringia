//
//  NavigationStackTests.swift
//  MastonautTests
//
//  Created by Bruno Philipe on 06.10.19.
//  Mastonaut - Mastodon Client for Mac
//  Copyright © 2019 Bruno Philipe.
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//
//  This program is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of
//  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//  GNU General Public License for more details.
//

import XCTest
import CoreTootin
import MastodonKit
@testable import Mastonaut

class NavigationStackTests: XCTestCase
{
	private var navigationStack: NavigationStack<MockItem>!

	override func setUp()
	{
		navigationStack = NavigationStack<MockItem>(currentItem: "1")
	}

	func testBasicSetup()
	{
		XCTAssertEqual(navigationStack.currentItem, "1")
	}

	func testPushingNewItems()
	{
		navigationStack.set(currentItem: "2")
		XCTAssertEqual(navigationStack.currentItem, "2")
		navigationStack.set(currentItem: "3")
		XCTAssertEqual(navigationStack.currentItem, "3")
		navigationStack.set(currentItem: "4")
		XCTAssertEqual(navigationStack.currentItem, "4")
		navigationStack.set(currentItem: "5")
		XCTAssertEqual(navigationStack.currentItem, "5")
		XCTAssertTrue(navigationStack.canGoBackward)
	}

	func testBackwardNavigation()
	{
		navigationStack.set(currentItem: "2")
		navigationStack.set(currentItem: "3")
		navigationStack.set(currentItem: "4")
		navigationStack.set(currentItem: "5")
		XCTAssertEqual(navigationStack.currentItem, "5")
		XCTAssertEqual(navigationStack.goBack(), "4")
		XCTAssertEqual(navigationStack.currentItem, "4")
		XCTAssertEqual(navigationStack.goBack(), "3")
		XCTAssertEqual(navigationStack.currentItem, "3")
		XCTAssertEqual(navigationStack.goBack(), "2")
		XCTAssertEqual(navigationStack.currentItem, "2")
		XCTAssertEqual(navigationStack.goBack(), "1")
		XCTAssertEqual(navigationStack.currentItem, "1")
		XCTAssertFalse(navigationStack.canGoBackward)
	}

	func testForwardNavigation()
	{
		navigationStack.set(currentItem: "2")
		navigationStack.set(currentItem: "3")
		navigationStack.set(currentItem: "4")
		navigationStack.set(currentItem: "5")
		_ = navigationStack.goBack()
		_ = navigationStack.goBack()
		_ = navigationStack.goBack()
		_ = navigationStack.goBack()
		XCTAssertTrue(navigationStack.canGoForward)
		XCTAssertEqual(navigationStack.goForward(), "2")
		XCTAssertEqual(navigationStack.currentItem, "2")
		XCTAssertEqual(navigationStack.goForward(), "3")
		XCTAssertEqual(navigationStack.currentItem, "3")
		XCTAssertEqual(navigationStack.goForward(), "4")
		XCTAssertEqual(navigationStack.currentItem, "4")
		XCTAssertEqual(navigationStack.goForward(), "5")
		XCTAssertEqual(navigationStack.currentItem, "5")
	}

	func testForwardAndBackwardNavigation()
	{
		navigationStack.set(currentItem: "2")
		navigationStack.set(currentItem: "3")
		navigationStack.set(currentItem: "4")
		navigationStack.set(currentItem: "5")
		XCTAssertTrue(navigationStack.canGoBackward)
		_ = navigationStack.goBack()
		XCTAssertTrue(navigationStack.canGoForward)
		navigationStack.set(currentItem: "4")
		XCTAssertFalse(navigationStack.canGoForward)
		navigationStack.set(currentItem: "6")
		XCTAssertFalse(navigationStack.canGoForward)
		XCTAssertTrue(navigationStack.canGoBackward)
		_ = navigationStack.goBack()
		XCTAssertTrue(navigationStack.canGoForward)
		XCTAssertEqual(navigationStack.currentItem, "4")
		_ = navigationStack.goForward()
		XCTAssertFalse(navigationStack.canGoForward)
		XCTAssertEqual(navigationStack.currentItem, "6")
	}

	func testNavigatingRepeatedlyThroughEdits()
	{
		let stack = NavigationStack<SidebarMode>(currentItem: .edits(statusId: "42", status: nil, edits: nil))
		stack.set(currentItem: .tag("swift"))

		for _ in 0..<2
		{
			XCTAssertEqual(stack.goBack().rawValue, "edits\n42")
			XCTAssertEqual(stack.goForward(), .tag("swift"))
		}
	}

	func testSidebarModeRawValuesRoundTrip()
	{
		let modes: [SidebarMode] = [
			.profile(uri: "user@example.com"),
			.tag("swift"),
			.status(uri: "https://example.com/1", status: nil),
			.favorites,
			.edits(statusId: "42", status: nil, edits: nil),
			.profilesForStatus(whoInteractedWithStatusId: "42", purpose: .reblog),
			.profilesForProfile(whoRelateToOtherProfileId: "42", relationship: .follower),
		]

		for mode in modes
		{
			XCTAssertEqual(SidebarMode(rawValue: mode.rawValue)?.rawValue, mode.rawValue)
		}

		guard case .profilesForProfile("42", .following)? = SidebarMode(rawValue: "profilesForProfile\n42\nfollowing")
		else { return XCTFail("Expected the plain profile ID") }

		XCTAssertEqual(modes.last?.rawValue, "profilesForProfile\n42\nfollower")
	}

	func testDecodingDropsUnparseableItems() throws
	{
		let saved = NavigationStack<MockItem>(currentItem: "tag\nfirst")
		saved.set(currentItem: "unknown\nitem")
		saved.set(currentItem: "tag\nlast")

		let archiver = NSKeyedArchiver(requiringSecureCoding: false)
		saved.encode(with: archiver)
		let unarchiver = try NSKeyedUnarchiver(forReadingFrom: archiver.encodedData)
		unarchiver.requiresSecureCoding = false

		let restored = try XCTUnwrap(NavigationStack<SidebarMode>(coder: unarchiver))
		XCTAssertEqual(restored.goBack(), .tag("first"))
		XCTAssertFalse(restored.canGoBackward)
	}
}

class EditHistoryViewControllerTests: XCTestCase
{
	@MainActor
	func testFetchesMissingStatusAndEdits() async throws
	{
		let configuration = URLSessionConfiguration.ephemeral
		configuration.protocolClasses = [EditHistoryStub.self]
		let client = Client(baseURL: "https://example.invalid", accessToken: nil,
		                    session: URLSession(configuration: configuration), delegate: nil)

		let controller = EditHistoryViewController(statusId: "42", status: nil, edits: nil)
		_ = controller.view
		controller.client = client

		for _ in 0..<100 where controller.status == nil
		{
			try await Task.sleep(nanoseconds: 50_000_000)
		}

		XCTAssertEqual(controller.status?.id, "42")
		// Newest first, like when the history is opened from a status.
		XCTAssertEqual(controller.statusHistory?.map(\.content), ["new", "old"])
		XCTAssertEqual(controller.tableView.numberOfRows, 2)
	}
}

class SidebarSubcontrollerTests: XCTestCase
{
	@MainActor
	func testInstallingRestoredItemKeepsHistory() throws
	{
		let stack = NavigationStack<SidebarMode>(currentItem: .tag("first"))
		stack.set(currentItem: .edits(statusId: "42", status: nil, edits: nil))
		stack.set(currentItem: .tag("last"))
		_ = stack.goBack()

		let container = MockSidebarContainer()
		let control = NSSegmentedControl(labels: ["<", ">"], trackingMode: .momentary, target: nil, action: nil)
		let subcontroller = SidebarSubcontroller(sidebarContainer: container, navigationControl: control,
		                                         navigationStack: stack)
		XCTAssertNil(container.sidebarViewController)

		let json = #"{"uri":"example.invalid","title":"","description":"","email":""}"#
		container.currentInstance = try JSONDecoder().decode(Instance.self, from: Data(json.utf8))
		subcontroller.installCurrentItemIfNeeded()

		XCTAssertTrue(container.sidebarViewController is EditHistoryViewController)
		XCTAssertTrue(control.isEnabled(forSegment: 0))
		XCTAssertTrue(control.isEnabled(forSegment: 1))
		XCTAssertEqual(stack.goForward(), .tag("last"))
		XCTAssertFalse(stack.canGoForward)
		XCTAssertEqual(stack.goBack().rawValue, "edits\n42")
		XCTAssertEqual(stack.goBack(), .tag("first"))
		XCTAssertFalse(stack.canGoBackward)
	}
}

private class MockSidebarContainer: SidebarContainer
{
	let client: ClientType? =
	{
		let configuration = URLSessionConfiguration.ephemeral
		configuration.protocolClasses = [EditHistoryStub.self]
		return Client(baseURL: "https://example.invalid", accessToken: nil,
		              session: URLSession(configuration: configuration), delegate: nil)
	}()

	var currentAccount: AuthorizedAccount?
	var currentInstance: Instance?
	var sidebarViewController: SidebarViewController?

	func willInstallSidebar(viewController: NSViewController) {}
	func didInstallSidebar(viewController: NSViewController, with mode: SidebarMode) {}
	func didUpdateSidebar(viewController: NSViewController, previousViewController: NSViewController, with mode: SidebarMode) {}
	func willUninstallSidebar(viewController: NSViewController) {}
	func didUninstallSidebar(viewController: NSViewController) {}
}

private class EditHistoryStub: URLProtocol
{
	override class func canInit(with request: URLRequest) -> Bool { return true }
	override class func canonicalRequest(for request: URLRequest) -> URLRequest { return request }
	override func stopLoading() {}

	override func startLoading()
	{
		let account = """
		{"id":"1","username":"a","acct":"a","display_name":"A","note":"","url":"https://example.invalid/@a",
		"avatar":"https://example.invalid/a.png","avatar_static":"https://example.invalid/a.png",
		"header":"https://example.invalid/h.png","header_static":"https://example.invalid/h.png",
		"locked":false,"created_at":"2026-01-01T00:00:00.000Z","followers_count":0,"following_count":0,
		"statuses_count":1,"emojis":[],"fields":[]}
		"""
		let common = """
		"spoiler_text":"","sensitive":false,"created_at":"2026-01-01T00:00:00.000Z","account":\(account),
		"media_attachments":[],"emojis":[]
		"""
		let bodies = [
			"/api/v1/statuses/42": """
			{"id":"42","uri":"https://example.invalid/42","content":"new","visibility":"public",
			"reblogs_count":0,"favourites_count":0,"mentions":[],"tags":[],\(common)}
			""",
			"/api/v1/statuses/42/history": "[{\"content\":\"old\",\(common)},{\"content\":\"new\",\(common)}]",
		]
		let body = bodies[request.url!.path]
		let response = HTTPURLResponse(url: request.url!, statusCode: body == nil ? 404 : 200,
		                               httpVersion: nil, headerFields: nil)!

		client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
		client?.urlProtocol(self, didLoad: Data((body ?? "{}").utf8))
		client?.urlProtocolDidFinishLoading(self)
	}
}

private struct MockItem: RawRepresentable, ExpressibleByStringLiteral, Equatable
{
	typealias RawValue = String
	typealias StringLiteralType = String

	let value: String

	var rawValue: String
	{
		return value
	}

	init?(rawValue: Self.RawValue)
	{
		self.value = rawValue
	}

	init(stringLiteral value: Self.StringLiteralType)
	{
		self.value = value
	}
}
