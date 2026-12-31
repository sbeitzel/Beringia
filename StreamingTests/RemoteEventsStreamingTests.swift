//
//  RemoteEventsStreamingTests.swift
//  StreamingTests
//
//  Mastonaut - Mastodon Client for Mac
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

class RemoteEventsStreamingTests: XCTestCase
{
	private var server: LocalWebSocketServer!
	private var delegate: RecordingDelegate!
	private var listener: RemoteEventsListener!

	override func setUpWithError() throws
	{
		let ready = expectation(description: "server is ready")
		server = try LocalWebSocketServer { ready.fulfill() }
		wait(for: [ready], timeout: 5)
		delegate = RecordingDelegate()
	}

	override func tearDown()
	{
		listener?.disconnect()
		listener = nil
		server.stop()
		server = nil
	}

	// MARK: Listener

	func testConnectsToRequestedStream()
	{
		connect()

		XCTAssertTrue(listener.isSocketConnected)
		XCTAssertEqual(server.requests.count, 1)
		XCTAssertTrue(server.requests[0].hasPrefix("GET /api/v1/streaming?access_token=secret&stream=hashtag&tag=cats "),
		              server.requests[0])
	}

	func testReceivesMessagesInOrder()
	{
		connect()

		for id in 1 ... 20 { server.send(text: #"{"event":"delete","payload":"\#(id)"}"#) }

		waitUntil { self.delegate.deletedStatusIDs.count == 20 }
		XCTAssertEqual(delegate.deletedStatusIDs, (1 ... 20).map(String.init))
	}

	func testReceivesMessageOverOneMebibyte()
	{
		connect()

		let id = String(repeating: "x", count: 2 * 1024 * 1024)
		server.send(text: #"{"event":"delete","payload":"\#(id)"}"#)

		waitUntil { self.delegate.deletedStatusIDs.count == 1 }
		XCTAssertEqual(delegate.deletedStatusIDs.first?.count, id.count)
	}

	func testIgnoresHeartbeatAndReportsMalformedMessage()
	{
		connect()

		server.send(text: "")
		server.send(text: "nonsense")

		waitUntil { self.delegate.parserErrorCount > 0 }
		XCTAssertEqual(delegate.parserErrorCount, 1)
		XCTAssertTrue(listener.isSocketConnected)
	}

	func testReportsRejectedHandshakeOnce()
	{
		server.handshake = .reject(statusCode: 404)
		startListener()

		waitUntil { !self.delegate.disconnections.isEmpty }
		pause(0.3)

		XCTAssertEqual(delegate.connectCount, 0)
		XCTAssertEqual(delegate.disconnections.count, 1)

		guard case .handshakeRejected(statusCode: 404) = delegate.disconnections[0] as? StreamingSocket.SocketError
		else
		{
			return XCTFail("Unexpected error: \(String(describing: delegate.disconnections[0]))")
		}
	}

	func testReportsDroppedConnectionOnce()
	{
		connect()
		server.dropConnections()
		assertDisconnectsOnce()
	}

	func testReportsCloseByServerOnce()
	{
		connect()
		server.sendClose()
		assertDisconnectsOnce()
	}

	func testConnectTimesOut()
	{
		server.handshake = .ignore
		startListener(timing: .init(connectTimeout: 0.5))
		assertDisconnectsOnce()
	}

	func testQuietConnectionOutlivesConnectTimeout()
	{
		connect(timing: .init(connectTimeout: 0.5))
		server.send(text: "")
		pause(2)

		XCTAssertTrue(listener.isSocketConnected)
		XCTAssertTrue(delegate.disconnections.isEmpty)
	}

	func testPongKeepsConnectionAlive()
	{
		connect(timing: .init(watchdogInterval: 0.2, pongTimeout: 0.5))

		waitUntil { self.server.pingCount >= 4 }
		XCTAssertTrue(listener.isSocketConnected)
		XCTAssertTrue(delegate.disconnections.isEmpty)
	}

	func testMissedPongDisconnects()
	{
		server.answersPings = false
		connect(timing: .init(watchdogInterval: 0.2, pongTimeout: 0.3))

		assertDisconnectsOnce()
		XCTAssertEqual(server.pingCount, 1)
		waitUntil { self.server.connections.isEmpty }
	}

	func testReconnectsAfterDrop()
	{
		connect()
		delegate.onDisconnect = { $0.reconnect(); $0.reconnect() }
		server.dropConnections()

		waitUntil { self.delegate.connectCount == 2 }
		server.send(text: #"{"event":"delete","payload":"1"}"#)
		waitUntil { self.delegate.deletedStatusIDs == ["1"] }

		XCTAssertEqual(server.requests.count, 2)
		XCTAssertEqual(server.requests[0].prefix { $0 != "\r\n" }, server.requests[1].prefix { $0 != "\r\n" })
	}

	func testReconnectDelayGrowsWhileFailing()
	{
		server.handshake = .reject(statusCode: 503)
		delegate.onDisconnect = { $0.reconnect() }
		startListener(timing: .init(initialReconnectDelay: 0.1, maximumReconnectDelay: 0.4))

		waitUntil { self.delegate.disconnectDates.count >= 5 }

		// Doubled on each failure up to the maximum: 0.2, 0.4, 0.4, 0.4
		let dates = delegate.disconnectDates
		let delays = zip(dates.dropFirst(), dates).map { $0.timeIntervalSince($1) }
		for (delay, minimum) in zip(delays, [0.2, 0.4, 0.4, 0.4])
		{
			XCTAssertGreaterThanOrEqual(delay, minimum - 0.01)
		}
	}

	func testReconnectRequestedWhileConnectingKeepsNewConnection()
	{
		startListener(timing: .init(initialReconnectDelay: 0.3))
		listener.reconnect()

		waitUntil { self.delegate.connectCount == 1 }
		pause(0.6)

		XCTAssertEqual(server.requests.count, 1)
		XCTAssertTrue(listener.isSocketConnected)
	}

	func testDisconnectClosesQuietlyAndCancelsReconnect()
	{
		connect()
		delegate.onDisconnect = { $0.reconnect(); $0.disconnect() }
		server.dropConnections()
		waitUntil { self.delegate.disconnections.count == 1 }
		pause(1.3)
		XCTAssertEqual(server.requests.count, 1)

		delegate.onDisconnect = nil
		listener.set(stream: .user)
		waitUntil { self.delegate.connectCount == 2 }
		listener.disconnect()
		waitUntil { self.server.connections.isEmpty }

		XCTAssertFalse(listener.isSocketConnected)
		XCTAssertEqual(delegate.disconnections.count, 1)
	}

	func testReplacedSocketReportsNothing()
	{
		connect()
		listener.set(stream: .user)
		waitUntil { self.delegate.connectCount == 2 && self.server.connections.count == 1 }
		pause(0.2)

		XCTAssertTrue(listener.isSocketConnected)
		XCTAssertTrue(delegate.disconnections.isEmpty)
	}

	func testReleasedListenerClosesConnection()
	{
		weak var releasedListener: RemoteEventsListener?

		autoreleasepool
		{
			connect()
			releasedListener = listener
			listener = nil
		}

		waitUntil { releasedListener == nil && self.server.connections.isEmpty }
	}

	// MARK: Coordinator

	func testCoordinatorIgnoresInstanceWithoutStreaming()
	{
		server.handshake = .reject(statusCode: 404)
		XCTAssertEqual(coordinatorDisconnectCount(), 0)
	}

	func testCoordinatorReportsOtherRejections()
	{
		server.handshake = .reject(statusCode: 503)
		XCTAssertEqual(coordinatorDisconnectCount(), 1)
	}

	private func coordinatorDisconnectCount() -> Int
	{
		let coordinator = RemoteEventsCoordinator()
		let receiver = RecordingReceiver()
		let reference = coordinator.add(receiver: receiver, for: .init(baseURL: server.baseURL,
		                                                              accessToken: "secret",
		                                                              stream: .user))
		waitUntil { self.server.requests.count == 1 }
		pause(0.5)
		coordinator.remove(receiver: reference)
		return receiver.disconnectCount
	}

	// MARK: Helpers

	private func startListener(timing: RemoteEventsListener.Timing = .init())
	{
		listener = RemoteEventsListener(baseUrl: server.baseURL, accessToken: "secret", timing: timing, delegate: delegate)
		listener.set(stream: .hashtag("cats"))
	}

	private func connect(timing: RemoteEventsListener.Timing = .init(), file: StaticString = #filePath, line: UInt = #line)
	{
		startListener(timing: timing)
		waitUntil(file: file, line: line) { self.delegate.connectCount == 1 }
	}

	private func assertDisconnectsOnce(file: StaticString = #filePath, line: UInt = #line)
	{
		waitUntil(file: file, line: line) { !self.delegate.disconnections.isEmpty }
		pause(0.3)
		XCTAssertEqual(delegate.disconnections.count, 1, file: file, line: line)
		XCTAssertFalse(listener.isSocketConnected, file: file, line: line)
	}

	private func waitUntil(timeout: TimeInterval = 5, file: StaticString = #filePath, line: UInt = #line,
	                       _ condition: () -> Bool)
	{
		let deadline = Date(timeIntervalSinceNow: timeout)

		while !condition()
		{
			guard Date() < deadline else { return XCTFail("Timed out", file: file, line: line) }
			pause(0.01)
		}
	}

	private func pause(_ duration: TimeInterval)
	{
		RunLoop.main.run(until: Date(timeIntervalSinceNow: duration))
	}
}

private class RecordingDelegate: RemoteEventsListenerDelegate
{
	var connectCount = 0
	var disconnections: [Error?] = []
	var disconnectDates: [Date] = []
	var deletedStatusIDs: [String] = []
	var parserErrorCount = 0
	var onDisconnect: ((RemoteEventsListener) -> Void)?

	func remoteEventsListenerDidConnect(_ remoteEventsListener: RemoteEventsListener)
	{
		XCTAssertTrue(Thread.isMainThread)
		connectCount += 1
	}

	func remoteEventsListenerDidDisconnect(_ remoteEventsListener: RemoteEventsListener, error: Error?)
	{
		XCTAssertTrue(Thread.isMainThread)
		disconnections.append(error)
		disconnectDates.append(Date())
		onDisconnect?(remoteEventsListener)
	}

	func remoteEventsListener(_ remoteEventsListener: RemoteEventsListener, didHandleEvent event: ClientEvent)
	{
		XCTAssertTrue(Thread.isMainThread)
		if case .delete(let statusID) = event { deletedStatusIDs.append(statusID) }
	}

	func remoteEventsListener(_ remoteEventsListener: RemoteEventsListener, parserProducedError: Error)
	{
		parserErrorCount += 1
	}
}

private class RecordingReceiver: NSObject, RemoteEventsReceiver
{
	var disconnectCount = 0

	func remoteEventsCoordinator(streamIdentifierDidConnect: StreamIdentifier) {}
	func remoteEventsCoordinator(streamIdentifierDidDisconnect: StreamIdentifier) { disconnectCount += 1 }
	func remoteEventsCoordinator(streamIdentifier: StreamIdentifier, didHandleEvent: ClientEvent) {}
	func remoteEventsCoordinator(streamIdentifier: StreamIdentifier, parserProducedError: Error) {}
}
