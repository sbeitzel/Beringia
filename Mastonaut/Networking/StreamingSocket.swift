//
//  StreamingSocket.swift
//  Mastonaut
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

import Foundation

/// A single WebSocket connection. It can't be reopened: create a new one to reconnect.
///
/// Use it on the main queue only. Events are also reported there.
class StreamingSocket: NSObject
{
	enum Event
	{
		case connected
		case message(Data)
		case pong

		/// Reported at most once, and always last. Not reported after calling `disconnect()`.
		case disconnected(Error?)
	}

	enum SocketError: Error
	{
		/// The server answered the request with something other than a WebSocket upgrade.
		case handshakeRejected(statusCode: Int)
	}

	/// `URLSessionWebSocketTask` fails on messages over 1 MiB by default.
	private static let maximumMessageSize = 16 * 1024 * 1024

	private let session: URLSession
	private let task: URLSessionWebSocketTask
	private let sessionDelegate: SessionDelegate
	private var eventHandler: ((Event) -> Void)?

	/// - Parameter connectTimeout: Only limits the handshake. An open connection may stay quiet for longer.
	init(url: URL, connectTimeout: TimeInterval, eventHandler: @escaping (Event) -> Void)
	{
		let configuration = URLSessionConfiguration.ephemeral
		configuration.timeoutIntervalForRequest = connectTimeout

		// The session retains its delegate until it is invalidated, so that must not be this object.
		sessionDelegate = SessionDelegate()
		session = URLSession(configuration: configuration, delegate: sessionDelegate, delegateQueue: .main)
		task = session.webSocketTask(with: StreamingSocket.webSocketURL(for: url))
		task.maximumMessageSize = StreamingSocket.maximumMessageSize
		self.eventHandler = eventHandler

		super.init()

		sessionDelegate.socket = self
	}

	deinit
	{
		session.invalidateAndCancel()
	}

	func connect()
	{
		task.resume()
	}

	/// Closes the connection. No events are reported after this.
	func disconnect()
	{
		guard eventHandler != nil else { return }

		eventHandler = nil
		task.cancel(with: .normalClosure, reason: nil)
		session.finishTasksAndInvalidate()
	}

	func sendPing()
	{
		task.sendPing
		{
			[weak self] error in

			// A failed ping means that the connection is gone, which is reported separately.
			guard error == nil else { return }

			self?.eventHandler?(.pong)
		}
	}

	private func receiveNextMessage()
	{
		task.receive
		{
			[weak self] result in

			guard let self, self.eventHandler != nil else { return }

			switch result
			{
			case .success(.string(let text)):
				self.eventHandler?(.message(Data(text.utf8)))

			case .success(.data(let data)):
				self.eventHandler?(.message(data))

			case .success:
				break

			case .failure(let error):
				self.connectionDidEnd(error: error)
				return
			}

			self.receiveNextMessage()
		}
	}

	fileprivate func connectionDidOpen()
	{
		eventHandler?(.connected)
		receiveNextMessage()
	}

	/// One failure can surface through both the pending receive and the task's completion.
	fileprivate func connectionDidEnd(error: Error?)
	{
		guard let eventHandler else { return }

		self.eventHandler = nil
		session.invalidateAndCancel()

		if let statusCode = (task.response as? HTTPURLResponse)?.statusCode, statusCode != 101
		{
			eventHandler(.disconnected(SocketError.handshakeRejected(statusCode: statusCode)))
		}
		else
		{
			eventHandler(.disconnected(error))
		}
	}

	private static func webSocketURL(for url: URL) -> URL
	{
		var components = URLComponents(url: url, resolvingAgainstBaseURL: true)!

		switch components.scheme?.lowercased()
		{
		case "https": components.scheme = "wss"
		case "http": components.scheme = "ws"
		default: break
		}

		return components.url!
	}
}

private class SessionDelegate: NSObject, URLSessionWebSocketDelegate
{
	weak var socket: StreamingSocket?

	func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask,
	                didOpenWithProtocol protocol: String?)
	{
		socket?.connectionDidOpen()
	}

	// Also called after the server closes the connection.
	func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?)
	{
		socket?.connectionDidEnd(error: error)
	}
}
