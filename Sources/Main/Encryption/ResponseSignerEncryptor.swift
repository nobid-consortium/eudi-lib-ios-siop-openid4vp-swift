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
import JOSESwift
import nobid_core

internal actor ResponseSignerEncryptor {

  func signEncryptResponse(
    spec: JarmSpec,
    data: AuthorizationResponsePayload
  ) throws -> String {
      NobidLogger.debug("VP: ResponseSignerEncryptor: 1: spect=\(spec)")
    switch spec {
    case .resolution(
      holderId: let holderId,
      jarmOption: let jarmOption
    ):
        NobidLogger.debug("VP: ResponseSignerEncryptor: 2: resolution")
      switch jarmOption {
      case .signedResponse(
        responseSigningAlg: let responseSigningAlg,
        signingKeySet: let signingKeySet,
        signingKey: let signingKey
      ):
          NobidLogger.debug("VP: ResponseSignerEncryptor: 3: signedResponse")
        return try sign(
          holderId: holderId,
          responseSigningAlg: responseSigningAlg,
          signingKeySet: signingKeySet,
          signingKey: signingKey,
          data: data
        ).compactSerializedString
        
      case .encryptedResponse(
        responseSigningAlg: let responseSigningAlg,
        responseEncryptionEnc: let responseEncryptionEnc,
        signingKeySet: let signingKeySet
      ):
          NobidLogger.debug("VP: ResponseSignerEncryptor: 4: encryptedResponse")
          NobidLogger.dump("VP: ResponseSignerEncryptor: 4: encryptedResponse: signingKeySet.keys.first=\(signingKeySet.keys.first)")
        return try encrypt(
          holderId: holderId,
          responseSigningAlg: responseSigningAlg,
          responseEncryptionEnc: responseEncryptionEnc,
          signingKeySet: signingKeySet,
          data: data
        ).compactSerializedString
        
      case .signedAndEncryptedResponse(
        signed: let signed,
        encrypted: let encrypted
      ):
          NobidLogger.debug("VP: ResponseSignerEncryptor: 5: signedAndEncryptedResponse")
        return try signAndEncrypt(
          holderId: holderId,
          signed: signed,
          encrypted: encrypted,
          data: data
        ).compactSerializedString
      }
    }
  }
}

private extension ResponseSignerEncryptor {
  
  func sign(
    holderId: String,
    option: JarmOption,
    data: AuthorizationResponsePayload
  ) throws -> JWS {
    switch option {
    case .signedResponse(
      responseSigningAlg: let responseSigningAlg,
      signingKeySet: let signingKeySet,
      signingKey: let signingKey
    ):
      return try sign(
        holderId: holderId,
        responseSigningAlg: responseSigningAlg,
        signingKeySet: signingKeySet,
        signingKey: signingKey,
        data: data
      )
    default: throw ValidationError.invalidJarmOption
    }
  }
  
  func sign(
    holderId: String,
    responseSigningAlg: JWSAlgorithm,
    signingKeySet: WebKeySet,
    signingKey: SecKey,
    data: AuthorizationResponsePayload
  ) throws -> JWS {
      NobidLogger.debug("VP: sign: 1: responseSigningAlg=\(responseSigningAlg)")
    guard let signatureAlgorithm = SignatureAlgorithm(rawValue: responseSigningAlg.name) else {
      throw ValidationError.unsupportedAlgorithm(responseSigningAlg.name)
    }
    
      NobidLogger.debug("VP: sign: 3: ")
      NobidLogger.dump("VP: sign: 3: signatureAlgorithm=\(signatureAlgorithm); signingKeySet=\(signingKeySet); signingKey=\(signingKey)")
    let keyAndSigner = try self.keyAndSigner(
      jwsAlgorithm: signatureAlgorithm,
      keySet: signingKeySet,
      signingKey: signingKey
    )
    
      NobidLogger.debug("VP: sign: 4: keyAndSigner=\(keyAndSigner)")
      
      var retVal: JWS
      do {
           retVal = try JWS(
            header: JWSHeader(parameters: [
                "alg": signatureAlgorithm.rawValue,
                "kid": keyAndSigner.key.kid
            ]),
            payload: Payload(data
                .toDictionary()
                .merging([
                    JWTClaimNames.issuer: holderId,
                    JWTClaimNames.issuedAt: Int(Date().timeIntervalSince1970.rounded())
                ], uniquingKeysWith: { _, new in
                    new
                })
                    .toThrowingJSONData()
            ),
            signer: keyAndSigner.signer
          )
      }
      catch {
          NobidLogger.error("VP: sign: 5: try JWS() FAILED: error=\(error)")
          throw error
      }
      return retVal
  }
  
  func encrypt(
    holderId: String,
    responseSigningAlg: JWEAlgorithm,
    responseEncryptionEnc: JOSEEncryptionMethod,
    signingKeySet: WebKeySet,
    data: AuthorizationResponsePayload
  ) throws -> JWE {
    NobidLogger.debug("VP: encrypt: 1: responseSigningAlg=\(responseSigningAlg)")
    let keyAndEncryptor = try keyAndEncryptor(
      jweAlgorithm: responseSigningAlg,
      encryptionMethod: responseEncryptionEnc,
      keySet: signingKeySet
    )
    
      NobidLogger.debug("VP: encrypt: 2:")
      
    let parameters: [String: Any?] = [
      "alg": responseSigningAlg.name,
      "enc": responseEncryptionEnc.name,
      "kid": keyAndEncryptor.key.kid,
      "apv": data.nonce.base64urlEncode,
      "apu": data.vpTokenApu
    ].filter { $0.value != nil }
    
      NobidLogger.debug("VP: encrypt: 3: parameters.count=\(parameters.count)")
    let header = try JWEHeader(parameters: parameters as [String : Any])
      NobidLogger.debug("VP: encrypt: 4:")

  do {
      NobidLogger.dump("VP: authorizationResponse: encrypt: enctypting with key=\(keyAndEncryptor.key)")
      NobidLogger.dump("VP: authorizationResponse: encrypt: enctypting with params=\(parameters)")
      NobidLogger.dump("VP: authorizationResponse: encrypt: enctypting with payload=\(try? data.toDictionary())")
      let debugPayloadData = try data.toDictionary()
        .merging([
          JWTClaimNames.issuer: holderId
        ], uniquingKeysWith: { _, new in
          new
        }).toThrowingJSONData()
      NobidLogger.dump("VP: authorizationResponse: encrypt: enctypting with payload.data=\(debugPayloadData)")
      let debugPayloadString = (String(data: debugPayloadData, encoding: .utf8) ?? "").replacingOccurrences(of: "\\\"", with: "\"")
      NobidLogger.dump("VP: authorizationResponse: encrypt: enctypting with payload.string=\(debugPayloadString)")
  } catch {}
  
    let jwe = try JWE(
      header: header,
      payload: Payload(
        data.toDictionary().toThrowingJSONData()
      ),
      encrypter: keyAndEncryptor.encrypter
    )
    return jwe
  }
  
  func signAndEncrypt(
    holderId: String,
    signed: JarmOption,
    encrypted: JarmOption,
    data: AuthorizationResponsePayload
  ) throws -> JWE {
    let signedJwt = try sign(holderId: holderId, option: signed, data: data)
    switch encrypted {
    case .encryptedResponse(
      responseSigningAlg: let responseSigningAlg,
      responseEncryptionEnc: let responseEncryptionEnc,
      signingKeySet: let signingKeySet
    ):
      let keyAndEncryptor = try keyAndEncryptor(
        jweAlgorithm: responseSigningAlg,
        encryptionMethod: responseEncryptionEnc,
        keySet: signingKeySet
      )
      
      let parameters: [String: Any?] = [
        "alg": responseSigningAlg.name,
        "enc": responseEncryptionEnc.name,
        "kid": keyAndEncryptor.key.kid,
        "apv": data.nonce.base64urlEncode,
        "apu": data.vpTokenApu
      ].filter { $0.value != nil }
      let header = try JWEHeader(parameters: parameters as [String : Any])
      
      return try JWE(
        header: header,
        payload: Payload(signedJwt.compactSerializedData),
        encrypter: keyAndEncryptor.encrypter
      )
    default: throw ValidationError.validationError("Unable to retrieve encrypted from  JarmOption")
    }
  }
  
  func keyAndSigner(
    jwsAlgorithm: SignatureAlgorithm,
    keySet: WebKeySet,
    signingKey: SecKey
  ) throws -> (key: WebKeySet.Key, signer: Signer) {
      NobidLogger.debug("VP: keyAndSigner: 1: jwsAlgorithm=\(jwsAlgorithm); jwsAlgorithm.rawValue=\(jwsAlgorithm.rawValue)")
    let key = try keySet.keys.first { key in
      key.alg == jwsAlgorithm.rawValue
    } ?? {
        let keyAlgsStr = keySet.keys.map { $0.alg ?? "??" }.joined(separator: " ")
        NobidLogger.error("VP: keyAndSigner: 2: invalidJWTWebKeySet: this must be true: key.alg == jwsAlgorithm.rawValue: keyAlgsStr=\(keyAlgsStr)")
        throw ValidationError.invalidJWTWebKeySet }()
    
      let keyAlgsStr = keySet.keys.map { $0.alg ?? "??" }.joined(separator: " ")

      NobidLogger.debug("VP: keyAndSigner: 3: keyAlgsStr=\(keyAlgsStr)")
    guard let alg = key.alg, let signatureAlgorithm = SignatureAlgorithm(rawValue: alg) else {
      throw ValidationError.unsupportedAlgorithm(key.alg ?? "")
    }
    
      NobidLogger.debug("VP: keyAndSigner: 5: ")
    guard let signer = Signer(
      signatureAlgorithm: signatureAlgorithm,
      key: signingKey
    ) else {
      throw ValidationError.invalidSigningKey
    }
      NobidLogger.success("VP: keyAndSigner: 7: ")
    return (key, signer)
  }
  
  func keyAndEncryptor(
    jweAlgorithm: JWEAlgorithm,
    encryptionMethod: JOSEEncryptionMethod,
    keySet: WebKeySet
  ) throws -> (key: WebKeySet.Key, encrypter: Encrypter) {

      NobidLogger.debug("VP: keyAndEncryptor: 1: jweAlgorithm=\(jweAlgorithm); encryptionMethod=\(encryptionMethod)")
    let encrypters = try findEncrypters(
      jweAlgorithm: jweAlgorithm,
      encryptionMethod: encryptionMethod,
      keySet: keySet
    )
      NobidLogger.debug("VP: keyAndEncryptor: 2: encrypters.count=\(encrypters.count)")
    if let firstKey = encrypters.keys.first, let firstValue = encrypters[firstKey] {
      return (key: firstKey, encrypter: firstValue)
    }
    throw ValidationError.validationError("Unable to create key/encryptor pair")
  }
  
  // swiftlint:disable line_length
  func createEncrypter(
    jweAlgorithm: JWEAlgorithm,
    encryptionMethod: JOSEEncryptionMethod,
    key: WebKeySet.Key
  ) throws -> Encrypter? {
    NobidLogger.debug("VP: createEncrypter: 1: jweAlgorithm=\(jweAlgorithm); encryptionMethod=\(encryptionMethod)")
    let data = try key.toDictionary().toThrowingJSONData()
      NobidLogger.debug("VP: createEncrypter: 2: data.count=\(data.count)")
      NobidLogger.dump("VP: createEncrypter: 2: key.toDictionary=\(try key.toDictionary())")
    guard let keyAlgorithm: KeyManagementAlgorithm = .init(rawValue: jweAlgorithm.name) else {
      throw ValidationError.validationError("Create encrypter - Unknown key management algorithm")
    }

    guard let contentEncryptionAlgorithm: ContentEncryptionAlgorithm = .init(rawValue: encryptionMethod.name) else {
      throw ValidationError.validationError("Create encrypter - Unknown content encryption algorithm")
    }
    
      NobidLogger.debug("VP: createEncrypter: 5: ")
    if JWEAlgorithm.Family.parse(.RSA).contains(jweAlgorithm) {
        NobidLogger.debug("VP: createEncrypter: 6: data.count=\(data.count)")
        NobidLogger.dump("VP: createEncrypter: 6: data=\(data)")
        NobidLogger.debug("VP: createEncrypter: 6: Is the step 7 missing? Validate the JWK response. It should contain corresponding keys as specified by authorization_encrypted_response_enc, authorization_encrypted_response_alg")
      let publicKey = try RSAPublicKey(data: data)
        NobidLogger.debug("VP: createEncrypter: 7: ")

      let secKey: SecKey = try publicKey.converted(to: SecKey.self)
        NobidLogger.debug("VP: createEncrypter: 8: ")

      return Encrypter(
        keyManagementAlgorithm: keyAlgorithm,
        contentEncryptionAlgorithm: contentEncryptionAlgorithm,
        encryptionKey: secKey
      )
    } else if JWEAlgorithm.Family.parse(.ECDH_ES).contains(jweAlgorithm) {
        NobidLogger.debug("VP: createEncrypter: 9: ")

      let publicKey = try ECPublicKey(data: data)
        NobidLogger.debug("VP: createEncrypter: 10: ")

      return Encrypter(
        keyManagementAlgorithm: keyAlgorithm,
        contentEncryptionAlgorithm: contentEncryptionAlgorithm,
        encryptionKey: publicKey
      )
    } else {
      throw ValidationError.validationError("JWE Algorithm should be of the RSA or ECDH family")
    }
  }

  func findEncrypters(
    jweAlgorithm: JWEAlgorithm,
    encryptionMethod: JOSEEncryptionMethod,
    keySet: WebKeySet
  ) throws -> [WebKeySet.Key: Encrypter] {
    func encrypter(for key: WebKeySet.Key) throws -> Encrypter? {
      return try createEncrypter(
        jweAlgorithm: jweAlgorithm,
        encryptionMethod: encryptionMethod, key: key
      )
    }
    
    return Dictionary(uniqueKeysWithValues: keySet.keys.compactMap { key in
      try? encrypter(for: key).map { (key, $0) }
    })
  }
}
