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

/// An enumeration representing different types of authorization responses.
public enum AuthorizationResponse {
  /// A direct POST authorization response.
  case directPost(url: URL, data: AuthorizationResponsePayload)

  /// A direct POST JWT authorization response.
  case directPostJwt(url: URL, data: AuthorizationResponsePayload, jarmSpec: JarmSpec)

  /// A query authorization response.
  case query(url: URL, data: AuthorizationResponsePayload)

  /// A query JWT authorization response.
  case queryJwt(url: URL, data: AuthorizationResponsePayload, jarmSpec: JarmSpec)

  /// A fragment authorization response.
  case fragment(url: URL, data: AuthorizationResponsePayload)

  /// A fragment JWT authorization response.
  case fragmentJwt(url: URL, data: AuthorizationResponsePayload, jarmSpec: JarmSpec)

  /// Coding keys for encoding the enumeration.
  enum CodingKeys: String, CodingKey {
    case directPost
    case directPostJwt
    case query
    case queryJwt
    case fragment
    case fragmentJwt
  }
}

/// An extension providing additional functionality to the `AuthorizationResponse` enumeration.
public extension AuthorizationResponse {
  /// Initializes an `AuthorizationResponse` based on the resolved request and consent.
  /// - Parameters:
  ///   - resolvedRequest: The resolved SIOP OpenID Connect 4 Verifiable Presentation request data.
  ///   - consent: The client consent.
  init(
    resolvedRequest: ResolvedRequestData,
    consent: ClientConsent,
    walletOpenId4VPConfig: SiopOpenId4VPConfiguration? = nil
  ) throws {
      NobidLogger.debug("VP: AuthorizationResponse: 1:")
    switch consent {
    case .idToken(let idToken):
        NobidLogger.debug("VP: AuthorizationResponse: 2: idToken=\(idToken)")
      switch resolvedRequest {
      case .idToken(let request):
          NobidLogger.debug("VP: AuthorizationResponse: 3: idToken.request=\(request)")
        let payload: AuthorizationResponsePayload = .siopAuthenticationResponse(
          idToken: idToken,
          state: try request.state ?? { throw AuthorizationError.invalidState }(), 
          nonce: try request.state ?? { throw AuthorizationError.invalidNonce }(),
          clientId: resolvedRequest.client.id
        )
          NobidLogger.debug("VP: AuthorizationResponse: 4:")
        self = try .buildAuthorizationResponse(
          responseMode: request.responseMode,
          payload: payload,
          clientMetaData: request.clientMetaData,
          walletOpenId4VPConfig: walletOpenId4VPConfig
        )
          NobidLogger.debug("VP: AuthorizationResponse: 5:")
      default:
          NobidLogger.error("VP: AuthorizationResponse: 6: unsupportedResolution A")
          throw AuthorizationError.unsupportedResolution
      }
    case .vpToken(let vpToken, let presentationSubmission):
        NobidLogger.debug("VP: AuthorizationResponse: 7: vpToken=\(vpToken)")
      switch resolvedRequest {
      case .vpToken(let request):
          NobidLogger.debug("VP: AuthorizationResponse: 8: vpToken.request=\(request)")
        let payload : AuthorizationResponsePayload = .openId4VPAuthorizationResponse(
          vpToken: vpToken,
          verifiableCredential: [],
          presentationSubmission: presentationSubmission,
          state: request.state ?? "", 
          nonce: request.nonce,
          clientId: resolvedRequest.client.id
        )
          NobidLogger.debug("VP: AuthorizationResponse: 9:")
        self = try .buildAuthorizationResponse(
          responseMode: request.responseMode,
          payload: payload,
          clientMetaData: request.clientMetaData,
          walletOpenId4VPConfig: walletOpenId4VPConfig
        )
          NobidLogger.debug("VP: AuthorizationResponse: 10:")
      default:
          NobidLogger.error("VP: AuthorizationResponse: 11: unsupportedResolution B")
          throw AuthorizationError.unsupportedResolution
      }
    case .idAndVPToken:
        NobidLogger.error("VP: AuthorizationResponse: 12: idAndVPToken")
      throw ValidationError.unsupportedConsent
    case .negative(let error):
        NobidLogger.debug("VP: AuthorizationResponse: 13: negative.error=\(error)")
      switch resolvedRequest {
      case .idToken(request: let request):
          NobidLogger.debug("VP: AuthorizationResponse: 14: negative.idToken.request=\(request)")
        let payload: AuthorizationResponsePayload = .noConsensusResponseData(
          state: try request.state ?? { throw AuthorizationError.invalidState }(),
          error: error
        )
          NobidLogger.debug("VP: AuthorizationResponse: 15:")
        self = try .buildAuthorizationResponse(
          responseMode: request.responseMode,
          payload: payload,
          clientMetaData: request.clientMetaData,
          walletOpenId4VPConfig: walletOpenId4VPConfig
        )
      case .idAndVpToken:
          NobidLogger.debug("VP: AuthorizationResponse: 16: negative.idAndVpToken")
        throw AuthorizationError.unsupportedResolution
      case .vpToken(let request):
          NobidLogger.debug("VP: AuthorizationResponse: 17: negative.vpToken.request=\(request)")
        let payload: AuthorizationResponsePayload = .noConsensusResponseData(
          state: try request.state ?? { throw AuthorizationError.invalidState }(),
          error: error
        )
          NobidLogger.debug("VP: AuthorizationResponse: 18:")
        self = try .buildAuthorizationResponse(
          responseMode: request.responseMode,
          payload: payload,
          clientMetaData: request.clientMetaData,
          walletOpenId4VPConfig: walletOpenId4VPConfig
        )
      }
    }
  }
}

/// A private extension providing utility functions for the `AuthorizationResponse` enumeration.
private extension AuthorizationResponse {
  /// Builds an authorization response based on the response mode and payload.
  /// - Parameters:
  ///   - responseMode: The response mode.
  ///   - payload: The authorization response payload.
  /// - Returns: An `AuthorizationResponse` instance.
  static func buildAuthorizationResponse(
    responseMode: ResponseMode?,
    payload: AuthorizationResponsePayload,
    clientMetaData: ClientMetaData.Validated?,
    walletOpenId4VPConfig: SiopOpenId4VPConfiguration?
  ) throws -> AuthorizationResponse {
      NobidLogger.debug("VP: buildAuthorizationResponse: 1:")
    guard let responseMode = responseMode else {
        NobidLogger.error("VP: buildAuthorizationResponse: 2:")
      throw AuthorizationError.invalidResponseMode
    }
      NobidLogger.debug("VP: buildAuthorizationResponse: 3: responseMode=\(responseMode)")

    func jarmSpec() throws -> JarmSpec {
      try JarmSpec(
        clientMetaData: clientMetaData,
        walletOpenId4VPConfig: walletOpenId4VPConfig
      )
    }

    switch responseMode {
    case .directPost(let responseURI):
        NobidLogger.debug("VP: buildAuthorizationResponse: 4: directPost.url=\(responseURI)")
      return .directPost(url: responseURI, data: payload)
    case .directPostJWT(let responseURI):
        NobidLogger.debug("VP: buildAuthorizationResponse: 5: directPostJWT.url=\(responseURI)")
      return .directPostJwt(url: responseURI, data: payload, jarmSpec: try jarmSpec())
    case .query(let responseURI):
        NobidLogger.debug("VP: buildAuthorizationResponse: 6: query.url=\(responseURI)")
      return .query(url: responseURI, data: payload)
    case .fragment(let responseURI):
        NobidLogger.debug("VP: buildAuthorizationResponse: 7: fragment.url=\(responseURI)")
      return .fragment(url: responseURI, data: payload)
    case .none:
        NobidLogger.error("VP: buildAuthorizationResponse: 8: none=invalidResponseMode")
      throw AuthorizationError.invalidResponseMode
    }
  }
}
