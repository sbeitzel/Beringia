//
//  LocalWebSocketServer.swift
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

import CryptoKit
import Foundation
import Network

/// A minimal WebSocket server on the loopback interface. It works on raw TCP, so that tests can
/// reject the handshake, ignore pings, or drop the connection. Use it on the main queue only.
class LocalWebSocketServer
{
	enum Handshake
	{
		case accept
		case reject(statusCode: Int)
		case ignore
	}

	var handshake = Handshake.accept
	var answersPings = true

	private(set) var requests: [String] = []
	private(set) var pingCount = 0

	/// Connections which haven't ended yet.
	private(set) var connections: [NWConnection] = []

	private let listener: NWListener

	var baseURL: URL
	{
		return URL(string: "http://127.0.0.1:\(listener.port!.rawValue)")!
	}

	init(onReady: @escaping () -> Void) throws
	{
		let parameters = NWParameters.tcp
		parameters.requiredInterfaceType = .loopback
		listener = try NWListener(using: parameters)

		listener.stateUpdateHandler = { if case .ready = $0 { onReady() } }
		listener.newConnectionHandler = { [weak self] in self?.accept($0) }
		listener.start(queue: .main)
	}

	func stop()
	{
		listener.cancel()
		dropConnections()
	}

	func dropConnections()
	{
		connections.forEach { $0.forceCancel() }
		connections = []
	}

	func send(text: String)
	{
		send(opcode: 0x1, payload: Data(text.utf8))
	}

	func sendClose()
	{
		send(opcode: 0x8, payload: Data([0x03, 0xE9]))
	}

	private func send(opcode: UInt8, payload: Data)
	{
		var frame = Data([0x80 | opcode])

		if payload.count < 126
		{
			frame.append(UInt8(payload.count))
		}
		else
		{
			frame.append(127)
			withUnsafeBytes(of: UInt64(payload.count).bigEndian) { frame.append(contentsOf: $0) }
		}

		frame.append(payload)
		connections.forEach { $0.send(content: frame, completion: .idempotent) }
	}

	private func accept(_ connection: NWConnection)
	{
		connections.append(connection)
		connection.start(queue: .main)
		receive(on: connection, buffer: Data(), isOpen: false)
	}

	private func receive(on connection: NWConnection, buffer: Data, isOpen: Bool)
	{
		connection.receive(minimumIncompleteLength: 1, maximumLength: 65536)
		{
			[weak self] data, _, isComplete, error in

			guard let self else { return }

			var buffer = buffer + (data ?? Data())
			var isOpen = isOpen

			if !isOpen, let end = buffer.range(of: Data("\r\n\r\n".utf8))
			{
				isOpen = true
				self.respond(to: String(decoding: buffer[..<end.lowerBound], as: UTF8.self), on: connection)
				buffer = Data(buffer[end.upperBound...])
			}

			if isOpen { self.consumeFrames(in: &buffer) }

			if isComplete || error != nil
			{
				connection.cancel()
				self.connections.removeAll { $0 === connection }
			}
			else
			{
				self.receive(on: connection, buffer: buffer, isOpen: isOpen)
			}
		}
	}

	private func respond(to request: String, on connection: NWConnection)
	{
		requests.append(request)

		let response: String

		switch handshake
		{
		case .ignore:
			return

		case .reject(let statusCode):
			response = "HTTP/1.1 \(statusCode) Rejected\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"

		case .accept:
			let field = "sec-websocket-key:"
			let line = request.components(separatedBy: "\r\n").first { $0.lowercased().hasPrefix(field) }!
			let key = line.dropFirst(field.count).trimmingCharacters(in: .whitespaces)
			let digest = Insecure.SHA1.hash(data: Data((key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").utf8))

			response = "HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
				+ "Sec-WebSocket-Accept: \(Data(digest).base64EncodedString())\r\n\r\n"
		}

		connection.send(content: Data(response.utf8), completion: .idempotent)
	}

	/// The client only sends control frames, which are masked and have at most 125 bytes of payload.
	private func consumeFrames(in buffer: inout Data)
	{
		while buffer.count >= 6
		{
			let bytes = [UInt8](buffer)
			let length = Int(bytes[1] & 0x7F)

			guard bytes.count >= 6 + length else { return }

			if bytes[0] & 0x0F == 0x9
			{
				pingCount += 1

				if answersPings
				{
					send(opcode: 0xA, payload: Data((0 ..< length).map { bytes[6 + $0] ^ bytes[2 + $0 % 4] }))
				}
			}

			buffer = Data(bytes[(6 + length)...])
		}
	}
}
