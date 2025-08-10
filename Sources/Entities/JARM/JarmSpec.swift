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

public enum JarmSpec {
  case resolution(holderId: String, jarmOption: JarmOption)
}

public extension JarmSpec {
  init(
    clientMetaData: ClientMetaData.Validated?,
    walletOpenId4VPConfig: SiopOpenId4VPConfiguration?
  ) throws {
      
      NobidLogger.debug("VP: JarmSpec: 1: ")

    guard let clientMetaData = clientMetaData else {
        NobidLogger.error("VP: JarmSpec: 2: clientMetaData is nil")
      throw ValidationError.invalidJarmClientMetadata
    }

      NobidLogger.debug("VP: JarmSpec: 3: ")
    guard let walletOpenId4VPConfig = walletOpenId4VPConfig else {
        NobidLogger.error("VP: JarmSpec: 4: walletOpenId4VPConfig is nil")
      throw ValidationError.invalidWalletConfiguration
    }

      NobidLogger.debug("VP: JarmSpec: 5: ")
    self = .resolution(
      holderId: walletOpenId4VPConfig.decentralizedIdentifier.stringValue,
      jarmOption: try .init(
        clientMetaData: clientMetaData,
        walletOpenId4VPConfig: walletOpenId4VPConfig
      )
    )
      NobidLogger.debug("VP: JarmSpec: 6: ")
  }
}
