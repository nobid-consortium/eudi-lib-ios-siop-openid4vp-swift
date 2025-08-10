/*
 * Copyright (c) 2023 European Commission
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
import Foundation
import nobid_core

public enum PostError: Error {
  case invalidUrl
  case networkError(Error)

  /**
   Provides a localized description of the post error.

   - Returns: A string describing the post error.
   */
  public var localizedDescription: String {
    switch self {
    case .invalidUrl:
      return "Invalid URL"
    case .networkError(let error):
      return "Network Error: \(error.localizedDescription)"
    }
  }
}

public protocol Posting {

  var session: Networking { get set }

  /**
   Performs a POST request with the provided URLRequest.

   - Parameters:
      - request: The URLRequest to be used for the POST request.

   - Returns: A Result type with the response data or an error.
   */
  func post<Response: Codable>(request: URLRequest) async -> Result<Response, PostError>

  /**
   Performs a POST request with the provided URLRequest.

   - Parameters:
      - request: The URLRequest to be used for the POST request.

   - Returns: A Result type with a success boolean (based on status code) or an error.
   */
  func check(key: String, request: URLRequest) async -> Result<(String, Bool), PostError>
}

public struct Poster: Posting {

  private var sessionFactory: NobidNetworking = NobidNetworking()
  public var session: Networking

  /**
   Initializes a Poster instance.
   */
  public init(
    session: Networking = URLSession.shared
  ) {
      self.session = sessionFactory.createSession()
  }

  /**
   Performs a POST request with the provided URLRequest.

   - Parameters:
      - request: The URLRequest to be used for the POST request.

   - Returns: A Result type with the response data or an error.
   */
  public func post<Response: Codable>(request: URLRequest) async -> Result<Response, PostError> {
    NobidLogger.logRequest(subject: "NETWORK-SiopOpenID4VP", request: request)
      var globalData: Data?
    do {
      let (data, response) = try await self.session.data(for: request)
        NobidLogger.logResponse(subject: "NETWORK-SiopOpenID4VP", request: request, data: data, response: response)
        globalData = data
        // <NOBID> needed for VP direct post where empty response is valid. NobidAuthorizationResponseResponse
        if (data.isEmpty) {
            do {
                let object = try JSONDecoder().decode(Response.self, from: "{}".data(using: .utf8) ?? Data())
                NobidLogger.debug("Poster: post: EMPTY RESPONSE: Response object created with default data;")
                return .success(object)
            }
            catch { }

        }
      let object = try JSONDecoder().decode(Response.self, from: data)

      return .success(object)
    } catch let error as NSError {
      if error.domain == NSURLErrorDomain {
        return .failure(.networkError(error))
      } else {
          NobidLogger.error("Response error: FAILED to decode using JSON. Will attempt to decode as string;")
          if Response.self == String.self, let globalData {
              if let string = String(data: globalData, encoding: .utf8) {
                  return .success(string as! Response)
              }
          }
        NobidLogger.error("INVALID RESPONSE FORMAT. For valid format, see class: \(Response.self); Request URL: \(request.url); error=\(error);")
        return .failure(.networkError(error))
      }
    } catch {
      return .failure(.networkError(error))
    }
  }

  /**
   Performs a POST request with the provided URLRequest.

   - Parameters:
      - request: The URLRequest to be used for the POST request.

   - Returns: A Result type with a success boolean (based on status code) or an error.
   */
  public func check(key: String, request: URLRequest) async -> Result<(String, Bool) , PostError> {
    do {

      let (data, response) = try await self.session.data(for: request)
        NobidLogger.logResponse(subject: "NETWORK-SiopOpenID4VP", request: request, data: data, response: response)

      let string = String(data: data, encoding: .utf8)
      let dictionary = string?.toDictionary() ?? [:]
      let value = dictionary[key] as? String ?? ""
      let success = (response as? HTTPURLResponse)?.statusCode.isWithinRange(200...299) ?? false
      
      return .success((value, success))
    } catch let error as NSError {
      if error.domain == NSURLErrorDomain {
        return .failure(.networkError(error))
      } else {
        NobidLogger.error("INVALID RESPONSE FORMAT. Response data can't be parsed as string; Request URL: \(request.url);")
        return .failure(.networkError(error))
      }
    } catch {
      return .failure(.networkError(error))
    }
  }
}
