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
import SwiftyJSON
import nobid_core

public struct JSONWebToken {
  public let header: JSONWebTokenHeader
  public let payload: JSON
  public let signature: String
  
  /**
   Initializes a JSONWebToken instance with the provided components.
   
   - Parameters:
   - header: The header component of the JSON Web Token.
   - payload: The payload component of the JSON Web Token.
   - signature: The signature component of the JSON Web Token.
   */
  public init(header: JSONWebTokenHeader, payload: JSON, signature: String) {
    self.header = header
    self.payload = payload
    self.signature = signature
  }
}

public extension JSONWebToken {
  /**
   Initializes a JSONWebToken instance from a string representation of a JSON Web Token.
   
   - Parameters:
   - jsonWebToken: The string representation of the JSON Web Token.
   
   - Returns: A new JSONWebToken instance, or `nil` if the initialization fails.
   */
  init?(jsonWebToken: String) {
      NobidLogger.debug("JSONWebToken.init: 1: jsonWebToken.count=\(jsonWebToken.count)")
    let encodedData = { (string: String) -> Data? in
      var encodedString = string.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
      
      switch encodedString.utf16.count % 4 {
      case 2: encodedString = "\(encodedString)=="
      case 3: encodedString = "\(encodedString)="
      default: break
      }
      return Data(base64Encoded: encodedString)
    }


    let components = jsonWebToken.components(separatedBy: ".")
      NobidLogger.debug("JSONWebToken.init: 2: components.count=\(components.count)")

    guard
      components.count == 3,
      let headerData = encodedData(components[0] as String),
      let payloadData = encodedData(components[1] as String)
    else {
        NobidLogger.error("JSONWebToken.init: 3: JWT token MUST have 3 conmponents (or component is not decoded, e.g. component is empty or contains invalid base64encoded content): components.count=\(components.count)")
        NobidLogger.dump("JSONWebToken.init: 3: components=\(components.joined(separator: "\n"))")
      return nil
    }
    
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    
    do {
      header = try decoder.decode(JSONWebTokenHeader.self, from: headerData)
        NobidLogger.debug("JSONWebToken.init: 4: header created")
      let object = try JSONSerialization.jsonObject(with: payloadData, options: .allowFragments)
        NobidLogger.debug("JSONWebToken.init: 5: payload object created")
      payload = JSON(object)
      signature = components[2] as String
    } catch {
        NobidLogger.error("JSONWebToken.init: 6: JWT token decoding failed: error=\(error)")
      return nil
    }
  }
}
