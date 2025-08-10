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


// MARK: - TransactionData

/// A Swift translation of the TransactionData Kotlin data class.
public struct TransactionData: Codable {
  public let value: String
  
  public init(value: String) {
    self.value = value
  }
  
  public init(
    type: TransactionDataType,
    credentialIds: [TransactionDataCredentialId],
    hashAlgorithms: [HashAlgorithm]?
  ) {
    NobidLogger.debug("TransactionData.init: 1: ENTER: type=\(type); credentialIds=\(credentialIds)")
    self = Self.create(
      type: type,
      credentialIds: credentialIds,
      hashAlgorithms: hashAlgorithms
    )
  }
  
  public func type() throws -> TransactionDataType {
    NobidLogger.debug("TransactionData.type: 1: ENTER")
    return try decode(value).type()
  }
  
  public func credentialIds() throws -> [TransactionDataCredentialId] {
    NobidLogger.debug("TransactionData.credentialIds: 1: ENTER")
    return try decode(value).credentialIds()
  }
  
  public func hashAlgorithms() throws -> [HashAlgorithm] {
    NobidLogger.debug("TransactionData.hashAlgorithms: 1: ENTER")
    return try decode(value).hashAlgorithms()
  }
  
  /// Parses a TransactionData from a string, validating against supported types and the presentation query.
  public static func parse(
    _ s: String,
    supportedTypes: [SupportedTransactionDataType],
    presentationDefinition: PresentationDefinition,
    paymentContext: NobidPaymentContext? = nil
  ) -> Result<TransactionData, Error> {
    NobidLogger.debug("TransactionData.parse: 1: ENTER: s=\(s); supportedTypes=\(supportedTypes)")
    guard let paymentContext = paymentContext else {
      NobidLogger.error("BUG: paymentContext is nil, cannot set transaction data")
      return Result {
        let transactionData = TransactionData(value: s)
        NobidLogger.debug("TransactionData.parse: 2: transactionData=\(transactionData)")
        try transactionData.isSupported(supportedTypes)
        try transactionData.hasCorrectIds(presentationDefinition.inputDescriptors.map { $0.id })
        return transactionData
      }
    }
    paymentContext.transactionData = [s]  // Setting transaction data in payment context
    NobidLogger.debug("[transaction_data] SET transactionData=\(s)")
    return Result {
      let transactionData = TransactionData(value: s)
      NobidLogger.debug("TransactionData.parse: 2: transactionData=\(transactionData)")
      try transactionData.isSupported(supportedTypes)
      try transactionData.hasCorrectIds(presentationDefinition.inputDescriptors.map { $0.id })
      return transactionData
    }
  }
  
  public static func parse(
    _ s: String,
    supportedTypes: [SupportedTransactionDataType],
    presentationDefinition: PresentationDefinition
  ) -> Result<TransactionData, Error> {
    return parse(s, supportedTypes: supportedTypes, presentationDefinition: presentationDefinition, paymentContext: NobidServiceRegistry.shared.paymentContext)
  }
  
  /// Decodes the base64-encoded string to JSON.
  internal func decode(_ s: String) throws -> JSON {
    let decodedData = try Base64UrlNoPadding.decodeToByteString(s)
    guard
      let decodedString = String(data: decodedData, encoding: .utf8),
      let jsonData = decodedString.data(using: .utf8) else {
      throw ValidationError.validationError("Unable to decode transaction data")
    }
    return try JSON(data: jsonData)
  }
  
  /// Validates if the transaction data type and hash algorithms are supported.
  private func isSupported(_ supportedTypes: [SupportedTransactionDataType]) throws {
    NobidLogger.debug("TransactionData.isSupported: 1: QUIT: temporarily skip this check: DSGV + Bankomat teams do not support this yet (new feature): supportedTypes=\(supportedTypes)")
    return // <C><X> DSGV + Bankomat teams do not support this yet (new feature)
      
    NobidLogger.debug("TransactionData.isSupported: 1: ENTER: supportedTypes=\(supportedTypes)")
    guard let supportedType = supportedTypes.first(where: { supportedType -> Bool in
      do {
        return try self.type() == supportedType.type
      } catch {
        return false
      }
    }) else {
      NobidLogger.error("TransactionData.isSupported: 2: FAILED: Unsupported transaction data type")
      throw ValidationError.validationError(
        "Unsupported transaction data type: \(String(describing: self.type))"
      )
    }
    
    let algorithms: [HashAlgorithm] = try self.hashAlgorithms()
    NobidLogger.debug("TransactionData.isSupported: 3: algorithms=\(algorithms)")
    let hashAlgorithmsSet = Set(algorithms)
    let supportedHashAlgorithms = supportedType.hashAlgorithms
    guard !supportedHashAlgorithms.intersection(hashAlgorithmsSet).isEmpty else {
      NobidLogger.error("TransactionData.isSupported: 4: FAILED: Unsupported hash algorithms")
      throw ValidationError.validationError(
        "Unsupported hash algorithms: \(String(describing: self.hashAlgorithms))"
      )
    }
  }
  
  /// Validates if the transaction data has the correct credential IDs as per the ids.
  private func hasCorrectIds(_ ids: [String]) throws {
    NobidLogger.debug("TransactionData.hasCorrectIds: 1: ENTER: ids=\(ids)")
    let requestedCredentialIds = try ids.map {
      try TransactionDataCredentialId(value: $0)
    }
    NobidLogger.debug("TransactionData.hasCorrectIds: 2: requestedCredentialIds=\(requestedCredentialIds)")
      // <X> DSGV + Bankomat teams do not support this yet (new feature)
//    guard requestedCredentialIds.containsAll(try self.credentialIds()) else {
//      NobidLogger.error("TransactionData.hasCorrectIds: 3: FAILED: Invalid credential IDs")
//      throw ValidationError.validationError(
//        "Invalid credential IDs: \(String(describing: self.credentialIds))"
//      )
//    }
  }
  
  /// Convenience initializer to build a JSON from components.
  internal static func json(
    type: TransactionDataType,
    credentialIds: [TransactionDataCredentialId],
    hashAlgorithms: [HashAlgorithm]? = nil
  ) -> JSON {
    
    var json = JSON()
    json[OpenId4VPSpec.TRANSACTION_DATA_TYPE].string = type.value
    json[OpenId4VPSpec.TRANSACTION_DATA_CREDENTIAL_IDS].arrayObject = credentialIds.map { $0.value }
    
    if let hashAlgorithms = hashAlgorithms, !hashAlgorithms.isEmpty {
      json[OpenId4VPSpec.TRANSACTION_DATA_HASH_ALGORITHMS].arrayObject = hashAlgorithms.map { $0.name }
    }
    
    return json
  }
  
  /// Convenience initializer to build a TransactionData from components.
  public static func create(
    type: TransactionDataType,
    credentialIds: [TransactionDataCredentialId],
    hashAlgorithms: [HashAlgorithm]? = nil,
    builder: (inout JSON) -> Void = { _ in }
  ) -> TransactionData {
    
    var json = JSON()
    json[OpenId4VPSpec.TRANSACTION_DATA_TYPE].string = type.value
    json[OpenId4VPSpec.TRANSACTION_DATA_CREDENTIAL_IDS].arrayObject = credentialIds.map { $0.value }
    
    if let hashAlgorithms = hashAlgorithms, !hashAlgorithms.isEmpty {
      json[OpenId4VPSpec.TRANSACTION_DATA_HASH_ALGORITHMS].arrayObject = hashAlgorithms.map { $0.name }
    }
    
    builder(&json)
    
    // Serialize the JSON and encode it to base64.
    guard
      let serialized = json.rawString(),
      let data = serialized.data(using: .utf8) else {
      fatalError("Failed to serialize JSON")
    }
    
    return TransactionData(
      value: data.base64URLEncodedString()
    )
  }
}

// MARK: - JSON Helper Extensions for TransactionData

internal extension JSON {
  
  func type() throws -> TransactionDataType {
    let typeValue = try self.requiredString(OpenId4VPSpec.TRANSACTION_DATA_TYPE)
    return try TransactionDataType(value: typeValue)
  }
  
  func hashAlgorithms() -> [HashAlgorithm] {
    if let algorithms = self.optionalStringArray(OpenId4VPSpec.TRANSACTION_DATA_HASH_ALGORITHMS) {
      return algorithms.map { HashAlgorithm(name: $0) }
    } else {
      return [HashAlgorithm.sha256]
    }
  }
  
  func credentialIds() throws -> [TransactionDataCredentialId] {
    let ids = try self.requiredStringArray(OpenId4VPSpec.TRANSACTION_DATA_CREDENTIAL_IDS)
    return try ids.map { try TransactionDataCredentialId(value: $0) }
  }
}

/// Extension to compare arrays of TransactionDataCredentialId.
/// Assumes that TransactionDataCredentialId conforms to Equatable.
private extension Array where Element == TransactionDataCredentialId {
  func containsAll(_ other: [TransactionDataCredentialId]) -> Bool {
    for item in other {
      if !self.contains(where: { $0 == item }) { return false }
    }
    return true
  }
}

/// A utility to encode and decode base64 strings using URL-safe characters and without padding.
struct Base64UrlNoPadding {
  /// Decodes a URL-safe base64 string without padding back to Data.
  static func decodeToByteString(_ string: String) throws -> Data {
    
    guard let data = Data(base64UrlEncoded: string) else {
      throw ValidationError.validationError("Invalid base64 string")
    }
    
    return data
  }
}
