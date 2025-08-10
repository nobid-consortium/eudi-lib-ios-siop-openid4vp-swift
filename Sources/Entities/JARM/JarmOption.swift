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

public indirect enum JarmOption {
  case signedResponse(
    responseSigningAlg: JWSAlgorithm,
    signingKeySet: WebKeySet,
    signingKey: SecKey
  )
  case encryptedResponse(
    responseSigningAlg: JWEAlgorithm,
    responseEncryptionEnc: JOSEEncryptionMethod,
    signingKeySet: WebKeySet
  )
  case signedAndEncryptedResponse(
    signed: JarmOption,
    encrypted: JarmOption
  )
}

public extension JarmOption {
  init(
    clientMetaData: ClientMetaData.Validated,
    walletOpenId4VPConfig: SiopOpenId4VPConfiguration
  ) throws {
      NobidLogger.debug("VP: JarmOption: 1:")
      NobidLogger.dump("VP: JarmOption: 1: clientMetaData=\(clientMetaData)")
    var signed: JarmOption?
    if let signingAlgorithm = clientMetaData.authorizationSignedResponseAlg {
        NobidLogger.debug("VP: JarmOption: 2:")

      signed = .signedResponse(
        responseSigningAlg: signingAlgorithm,
        signingKeySet: walletOpenId4VPConfig.signingKeySet,
        signingKey: walletOpenId4VPConfig.signingKey
      )
    }

      NobidLogger.debug("VP: JarmOption: 3:")
    var encrypted: JarmOption?
    if let jweAlg = clientMetaData.authorizationEncryptedResponseAlg,
       let authorizationEncryptedResponseEnc = clientMetaData.authorizationEncryptedResponseEnc,
       let jwkSet = clientMetaData.jwkSet {
        NobidLogger.debug("VP: JarmOption: 4:")

      encrypted = .encryptedResponse(
        responseSigningAlg: jweAlg,
        responseEncryptionEnc: authorizationEncryptedResponseEnc,
        signingKeySet: jwkSet
      )
    }

      NobidLogger.debug("VP: JarmOption: 5:")
    if let signed = signed, let encrypted = encrypted {
        NobidLogger.debug("VP: JarmOption: 6: signedAndEncryptedResponse")
      self = .signedAndEncryptedResponse(signed: signed, encrypted: encrypted)
      return
    } else if let signed = signed {
        NobidLogger.debug("VP: JarmOption: 7: signed only")
      self = signed
      return
    } else if let encrypted = encrypted {
        NobidLogger.debug("VP: JarmOption: 8: encrypted only")
      self = encrypted
      return
    }

    NobidLogger.error("VP: JarmOption: 9: invalidJarmOption: clientMetaData is MISSING both authorizationSignedResponseAlg and authorizationEncryptedResponseAlg. At least one of them is required. See VP: receiveRequest: 5: JWT: where resolvedData is created. It contains the clientMetaData. The response of authorize request (siopOpenId4Vp.authorize(url: openid4VPURI) should include this in client_metadata element.")
    throw ValidationError.invalidJarmOption
  }
}
