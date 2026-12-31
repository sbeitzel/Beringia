//
//  RemoteEventsListener.swift
//  Mastonaut
//
//  Created by Bruno Philipe on 07.03.19.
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

import CoreTootin
import Foundation
import MastodonKit
import os

/// Its methods can be called from any queue. The work, and all calls to the delegate, happen on the main queue.
class RemoteEventsListener: NSObject
{
	struct Timing
	{
		var connectTimeout: TimeInterval = 15

		/// How long a connection may be quiet before it is checked with a ping.
		var watchdogInterval: TimeInterval = 60
		var pongTimeout: TimeInterval = 5

		var initialReconnectDelay: TimeInterval = 0.5
		var maximumReconnectDelay: TimeInterval = 15
	}

	private let socketUrl: URL
	private let accessToken: String
	private let timing: Timing
	private var lastResolvedURL: URL?

	private var socket: StreamingSocket?

	private var isReconnecting: Bool = false
	private var reconnectDelay: TimeInterval
	private var pendingReconnect: DispatchWorkItem?
	private var pendingWatchdog: DispatchWorkItem?

	weak var delegate: RemoteEventsListenerDelegate?

	/// The coordinator reads this from its own queue.
	private let connectionState = OSAllocatedUnfairLock(initialState: false)

	var isSocketConnected: Bool
	{
		return connectionState.withLock { $0 }
	}

	init(baseUrl: URL, accessToken: String, timing: Timing = Timing(), delegate: RemoteEventsListenerDelegate? = nil)
	{
		self.socketUrl = baseUrl.appendingPathComponent("/api/v1/streaming")
		self.accessToken = accessToken
		self.timing = timing
		self.reconnectDelay = timing.initialReconnectDelay
		self.delegate = delegate
		super.init()
	}

	deinit
	{
		pendingReconnect?.cancel()
		pendingWatchdog?.cancel()
	}

	func set(stream: Stream)
	{
		var components = URLComponents(url: socketUrl, resolvingAgainstBaseURL: false)!
		components.queryItems = stream.makeQueryItems(accessToken: accessToken)
		let url = components.url!

		DispatchQueue.main.async
		{
			self.set(resolvedSocketURL: url)
		}
	}

	private func set(resolvedSocketURL: URL)
	{
		closeSocket()
		lastResolvedURL = resolvedSocketURL

		// The old socket reports nothing once it's closed, so events are always from the current one.
		let socket = StreamingSocket(url: resolvedSocketURL, connectTimeout: timing.connectTimeout)
		{
			[weak self] event in self?.handle(event)
		}

		self.socket = socket
		socket.connect()
	}

	private func closeSocket()
	{
		pendingWatchdog?.cancel()
		connectionState.withLock { $0 = false }
		socket?.disconnect()
		socket = nil
	}

	func disconnect()
	{
		DispatchQueue.main.async
		{
			self.pendingReconnect?.cancel()
			self.pendingReconnect = nil
			self.closeSocket()
			self.resetReconnectState()
		}
	}

	/// This method is idempotent. It does nothing if the socket is connected.
	func reconnect()
	{
		DispatchQueue.main.async
		{
			self.performReconnect()
			self.debugLog("Reconnect")
		}
	}

	private func performReconnect()
	{
		guard let url = lastResolvedURL, !isReconnecting, !isSocketConnected
		else
		{
			return
		}

		isReconnecting = true

		let reconnect = DispatchWorkItem
		{
			[weak self] in

			guard let self else { return }

			self.pendingReconnect = nil
			self.set(resolvedSocketURL: url)
			self.debugLog("Reconnecting")
		}

		pendingReconnect = reconnect
		DispatchQueue.main.asyncAfter(deadline: .now() + reconnectDelay, execute: reconnect)
	}

	private func resetReconnectState()
	{
		isReconnecting = false
		reconnectDelay = timing.initialReconnectDelay
	}

	private func resetWatchdog()
	{
		scheduleWatchdog(after: timing.watchdogInterval) { $0.releaseWatchdog() }
		debugLog("Watchdog was reset")
	}

	private func releaseWatchdog()
	{
		scheduleWatchdog(after: timing.pongTimeout) { $0.watchdogBarked() }
		socket?.sendPing()
		debugLog("Watchdog was released!")
	}

	private func watchdogBarked()
	{
		debugLog("Watchdog barked!!!")
		closeSocket()
		socketDidDisconnect(error: nil)
	}

	private func scheduleWatchdog(after delay: TimeInterval, action: @escaping (RemoteEventsListener) -> Void)
	{
		pendingWatchdog?.cancel()

		let watchdog = DispatchWorkItem
		{
			[weak self] in self.map(action)
		}

		pendingWatchdog = watchdog
		DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: watchdog)
	}

	private func debugLog(_ message: String)
	{
		#if DEBUG
		NSLog("[SOCKET \(addressAsString(self))] \(message)")
		#endif
	}

	enum Stream: Hashable
	{
		case user
		case `public`
		case publicLocal
		case hashtag(String)
		case hashtagLocal(String)

		case favorites

		case list(FollowedList)
		case direct

		var name: String
		{
			switch self
			{
			case .user: return "user"
			case .public: return "public"
			case .publicLocal: return "public:local"
			case .hashtag: return "hashtag"
			case .hashtagLocal: return "hashtag:local"

			case .favorites: return "favorites"

			case .list: return "list"
			case .direct: return "direct"
			}
		}

		func makeQueryItems(accessToken: String) -> [URLQueryItem]
		{
			var items: [URLQueryItem] = [
				URLQueryItem(name: "access_token", value: accessToken),
				URLQueryItem(name: "stream", value: name)
			]

			switch self
			{
			case .hashtag(let tag), .hashtagLocal(let tag):
				items.append(URLQueryItem(name: "tag", value: tag))

			case .list(let list):
				items.append(URLQueryItem(name: "list", value: list.id))

			case .user, .public, .publicLocal, .direct, .favorites:
				break
			}

			return items
		}
	}
}

protocol RemoteEventsListenerDelegate: AnyObject
{
	func remoteEventsListenerDidConnect(_ remoteEventsListener: RemoteEventsListener)
	func remoteEventsListenerDidDisconnect(_ remoteEventsListener: RemoteEventsListener, error: Error?)
	func remoteEventsListener(_ remoteEventsListener: RemoteEventsListener, didHandleEvent: ClientEvent)
	func remoteEventsListener(_ remoteEventsListener: RemoteEventsListener, parserProducedError: Error)
}

private extension RemoteEventsListener
{
	func handle(_ event: StreamingSocket.Event)
	{
		switch event
		{
		case .connected:
			socketDidConnect()

		case .message(let data):
			parseMastodonEvent(with: data)
			resetReconnectState()
			resetWatchdog()

		case .pong:
			resetWatchdog()

		case .disconnected(let error):
			closeSocket()
			socketDidDisconnect(error: error)
		}
	}

	func socketDidConnect()
	{
		debugLog("WebSocket connected!")

		// A reconnect may have been requested while this socket was still connecting.
		pendingReconnect?.cancel()
		pendingReconnect = nil

		connectionState.withLock { $0 = true }
		resetReconnectState()
		resetWatchdog()

		delegate?.remoteEventsListenerDidConnect(self)
	}

	func socketDidDisconnect(error: Error?)
	{
		debugLog("WebSocket disconnected!")

		// If a reconnect is already scheduled, it stays in charge.
		isReconnecting = pendingReconnect != nil
		reconnectDelay = min(reconnectDelay * 2, timing.maximumReconnectDelay)

		delegate?.remoteEventsListenerDidDisconnect(self, error: error)
	}

	func parseMastodonEvent(with data: Data)
	{
		guard data.isEmpty == false
		else
		{
			// This is a heartbeat message. Ignoring it…
			return
		}

		do
		{
			let payload = try JSONDecoder().decode(StreamPayload.self, from: data)
			delegate?.remoteEventsListener(self, didHandleEvent: try payload.parsedEvent())
		}
		catch
		{
			delegate?.remoteEventsListener(self, parserProducedError: error)
		}
	}
}

private struct StreamPayload: Decodable
{
	let event: String
	let payload: String?

	func parsedEvent() throws -> ClientEvent
	{
		guard let type = EventType(rawValue: event)
		else
		{
			throw ParseErrors.unknownEventType(event)
		}

		let decoder = JSONDecoder()
		decoder.dateDecodingStrategy = .formatted(DateFormatter.mastodonFormatter)

		switch (type, payload)
		{
		case (.update, .some(let payload)):
			return .update(try decoder.decode(Status.self, from: Data(payload.utf8)))

		case (.notification, .some(let payload)):
			return .notification(try decoder.decode(MastodonKit.Notification.self, from: Data(payload.utf8)))

		case (.delete, .some(let payload)):
			return .delete(statusID: payload)

		case (.filtersChanged, _):
			return .keywordFiltersChanged

		default:
			throw ParseErrors.missingPayload
		}
	}

	enum EventType: String
	{
		case update
		case notification
		case delete
		case filtersChanged = "filters_changed"
	}

	enum ParseErrors: Error
	{
		case unknownEventType(String)
		case missingPayload
	}
}

enum ClientEvent
{
	case update(Status)
	case notification(MastodonKit.Notification)
	case delete(statusID: String)
	case keywordFiltersChanged
}
