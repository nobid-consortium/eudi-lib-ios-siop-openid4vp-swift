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
import PresentationExchange
import nobid_core

/// An enumeration representing different types of authorization requests.
public enum AuthorizationRequest {
  /// A not secured authorization request.
  case notSecured(data: ResolvedRequestData)

  /// A JWT authorization request.
  case jwt(request: ResolvedRequestData)
}

/// An extension providing an initializer for the `AuthorizationRequest` enumeration.
public extension AuthorizationRequest {
  /// Initializes an `AuthorizationRequest` using the provided authorization request data.
  /// - Parameters:
  ///   - authorizationRequestData: The authorization request data to process.
  init(
    authorizationRequestData: AuthorisationRequestObject?,
    msctUrl: URL? = nil,
    qrCodeString: String? = nil,
    walletConfiguration: SiopOpenId4VPConfiguration? = nil
  ) async throws {
      
      NobidLogger.debug("VP: AuthorizationRequest: 1:")
    guard let authorizationRequestData = authorizationRequestData else {
        NobidLogger.error("VP: AuthorizationRequest: 2: FAILED: NO authorizationRequestData")

      throw ValidationError.noAuthorizationData
    }
      NobidLogger.debug("VP: AuthorizationRequest 3: hasConflicts=\(authorizationRequestData.hasConflicts);")
      NobidLogger.debug("VP: AuthorizationRequest 4: hasClientMetaData=\(authorizationRequestData.hasClientMetaData); hasPresentationDefinitions=\(authorizationRequestData.hasPresentationDefinitions); hasRequests=\(authorizationRequestData.hasRequests);")
      NobidLogger.dump("VP: AuthorizationRequest 5: authorizationRequestData=\(authorizationRequestData)")

    guard !authorizationRequestData.hasConflicts else {
       NobidLogger.error("VP: AuthorizationRequest: 6: FAILED: authorizationRequestData.hasConflicts")
        NobidLogger.error("VP: AuthorizationRequest: 7: FAILED: authorizationRequestData.hasConflicts: You must fulfill this: ( (hasClientMetaData || hasPresentationDefinitions) && hasRequests) == false")
      throw ValidationError.conflictingData
    }
      NobidLogger.debug("VP: AuthorizationRequest: 8:")

      if let msctUrl, let qrCodeString {
          NobidLogger.taskSucceed("case: MSCT flow identified")
          NobidLogger.debug("[a2pay] AuthorizationRequest: A1: MSCT flow: msctUrl=\(msctUrl.absoluteString ?? "nil") qrCodeString=\(qrCodeString);")
//          authorizationRequestData.requestUriMethod = "POST"
          var cfg = walletConfiguration
          //cfg?.httpBody = "https://go.bluecode.biz/1/m/bc?bc=AB.c_38f60c61-61a7-43cc-b953-7b6415552c4d"
          cfg?.httpBody = qrCodeString
          NobidLogger.debug("[a2pay] AuthorizationRequest: A2: BODY IS SET: cfg?.httpBody=\(cfg?.httpBody ?? "nil");")

          let validatedAuthorizationRequestData = try await ValidatedSiopOpenId4VPRequest(
            requestUri: msctUrl.absoluteString,
            requestUriMethod: .MSCT,//.init(method: authorizationRequestData.requestUriMethod),
            clientId: "",//authorizationRequestData.clientId,
            walletConfiguration: cfg
          )
            NobidLogger.debug("[a2pay] AuthorizationRequest: B: validatedAuthorizationRequestData created; http request is ready; About to make a call?")

          let resolvedSiopOpenId4VPRequestData = try await ResolvedRequestData(
            vpConfiguration: walletConfiguration?.vpConfiguration ?? VPConfiguration.default(),
            clientMetaDataResolver: ClientMetaDataResolver(
              fetcher: Fetcher(session: walletConfiguration?.session ?? URLSession.shared)
            ),
            presentationDefinitionResolver: PresentationDefinitionResolver(
              fetcher: Fetcher(session: walletConfiguration?.session ?? URLSession.shared)
            ),
            validatedAuthorizationRequest: validatedAuthorizationRequestData
          )
            NobidLogger.debug("[a2pay] AuthorizationRequest: C: resolvedSiopOpenId4VPRequestData created; http response is fetched;")
          self = .jwt(request: resolvedSiopOpenId4VPRequestData)
            NobidLogger.debug("[a2pay] AuthorizationRequest: D: AuthorizationRequest.jwt created")
      } else
    if let request = authorizationRequestData.request {
        NobidLogger.debug("VP: AuthorizationRequest: 9: request; AuthorizationRequest BY VALUE;")
      let validatedAuthorizationRequestData = try await ValidatedSiopOpenId4VPRequest(
        request: request,
        requestUriMethod: .init(method: authorizationRequestData.requestUriMethod),
        walletConfiguration: walletConfiguration
      )
        NobidLogger.debug("VP: AuthorizationRequest: 10: validatedAuthorizationRequestData created;")

      let resolvedSiopOpenId4VPRequestData = try await ResolvedRequestData(
        vpConfiguration: walletConfiguration?.vpConfiguration ?? VPConfiguration.default(),
        clientMetaDataResolver: ClientMetaDataResolver(
          fetcher: Fetcher(session: walletConfiguration?.session ?? URLSession.shared)
        ),
        presentationDefinitionResolver: PresentationDefinitionResolver(
          fetcher: Fetcher(session: walletConfiguration?.session ?? URLSession.shared)
        ),
        validatedAuthorizationRequest: validatedAuthorizationRequestData
      )
        NobidLogger.debug("VP: AuthorizationRequest: 11: resolvedSiopOpenId4VPRequestData created;")
      self = .jwt(request: resolvedSiopOpenId4VPRequestData)
        NobidLogger.debug("VP: AuthorizationRequest: 12: AuthorizationRequest.jwt created;")

    } else if let requestUri = authorizationRequestData.requestUri {
        NobidLogger.debug("VP: AuthorizationRequest: 13: AuthorizationRequest BY REF: requestUri=\(requestUri);")
      let validatedAuthorizationRequestData = try await ValidatedSiopOpenId4VPRequest(
        requestUri: requestUri,
        requestUriMethod: .init(method: authorizationRequestData.requestUriMethod),
        clientId: authorizationRequestData.clientId,
        walletConfiguration: walletConfiguration
      )
        NobidLogger.debug("VP: AuthorizationRequest: 14: validatedAuthorizationRequestData created; http request is ready; About to make a call?")

      let resolvedSiopOpenId4VPRequestData = try await ResolvedRequestData(
        vpConfiguration: walletConfiguration?.vpConfiguration ?? VPConfiguration.default(),
        clientMetaDataResolver: ClientMetaDataResolver(
          fetcher: Fetcher(session: walletConfiguration?.session ?? URLSession.shared)
        ),
        presentationDefinitionResolver: PresentationDefinitionResolver(
          fetcher: Fetcher(session: walletConfiguration?.session ?? URLSession.shared)
        ),
        validatedAuthorizationRequest: validatedAuthorizationRequestData
      )
        NobidLogger.debug("VP: AuthorizationRequest: 15: resolvedSiopOpenId4VPRequestData created; http response is fetched;")
      self = .jwt(request: resolvedSiopOpenId4VPRequestData)
        NobidLogger.debug("VP: AuthorizationRequest: 16: AuthorizationRequest.jwt created")
    } else {
        NobidLogger.debug("VP: AuthorizationRequest: 17: notSecured")
      let validatedAuthorizationRequestData = try await ValidatedSiopOpenId4VPRequest(
        authorizationRequestData: authorizationRequestData,
        walletConfiguration: walletConfiguration
      )
        NobidLogger.debug("VP: AuthorizationRequest: 18:")

      let resolvedSiopOpenId4VPRequestData = try await ResolvedRequestData(
        vpConfiguration: walletConfiguration?.vpConfiguration ?? VPConfiguration.default(),
        clientMetaDataResolver: ClientMetaDataResolver(),
        presentationDefinitionResolver: PresentationDefinitionResolver(),
        validatedAuthorizationRequest: validatedAuthorizationRequestData
      )
        NobidLogger.debug("VP: AuthorizationRequest: 19:")

      self = .notSecured(data: resolvedSiopOpenId4VPRequestData)
        NobidLogger.debug("VP: AuthorizationRequest: 20:")
    }
  }
}
