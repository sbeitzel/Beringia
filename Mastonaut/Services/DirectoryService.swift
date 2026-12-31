//
//  DirectoryService.swift
//  Mastonaut
//
//  Created by Bruno Philipe on 25.05.19.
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

import Foundation

struct DirectoryService
{
	private let directoryUrl = URL(string: "https://api.joinmastodon.org/servers")!
	private let urlSession: URLSession

	init(urlSession: URLSession)
	{
		self.urlSession = urlSession
	}

	func fetch(completion: @escaping (Result<[Instance], FetchError>) -> Void)
	{
		let request = URLRequest(url: directoryUrl, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 10)
		let task = urlSession.dataTask(with: request) { (data, response, error) in

			if let error = error as NSError?
			{
				completion(.failure(.networkError(error)))
			}
			else if let httpResponse = response as? HTTPURLResponse, !(200..<400).contains(httpResponse.statusCode)
			{
				completion(.failure(FetchError.badStatus(httpResponse.statusCode)))
			}
			else if let data = data
			{
				do
				{
					let jsonDecoder = JSONDecoder()
					jsonDecoder.keyDecodingStrategy = .convertFromSnakeCase

					completion(.success(try jsonDecoder.decode([Instance].self, from: data)))
				}
				catch let error as DecodingError
				{
					completion(.failure(.parseError(error)))
				}
				catch
				{
					completion(.failure(.unknownError))
				}
			}
			else
			{
				completion(.failure(.emptyResponse))
			}
		}

		task.resume()
	}

	/// A server as listed by joinmastodon.org.
	struct Instance: Decodable
	{
		let domain: String
		let version: String
		let description: String
		let totalUsers: Int
		let lastWeekUsers: Int
		let approvalRequired: Bool
	}

	enum FetchError: LocalizedError
	{
		case networkError(NSError)
		case parseError(DecodingError)
		case badStatus(Int)
		case unknownError
		case emptyResponse
	}
}
