/*
 * Copyright (c) 2023 European Commission
 *
 * Licensed under the EUPL, Version 1.2 or - as soon they will be approved by the European
 * Commission - subsequent versions of the EUPL (the "Licence"); You may not use this work
 * except in compliance with the Licence.
 *
 * You may obtain a copy of the Licence at:
 * https://joinup.ec.europa.eu/software/page/eupl
 *
 * Unless required by applicable law or agreed to in writing, software distributed under
 * the Licence is distributed on an "AS IS" basis, WITHOUT WARRANTIES OR CONDITIONS OF
 * ANY KIND, either express or implied. See the Licence for the specific language
 * governing permissions and limitations under the Licence.
 */
import Foundation
import Combine
import PresentationExchange
import nobid_core

internal extension SiopOpenID4VP {
 
    func retrieveMsctUrl(chosenCredentialDict: [String: Any]?, qrCodeUrl: URL, paymentContext: NobidPaymentContext? = nil) async -> URL? {
        guard let scheme = qrCodeUrl.scheme, scheme.lowercased() == "msct" else {
            NobidLogger.error("[payment-MSCT] VP: retrieveMsctUrl: qrCodeUrl doesn't start INTERNALY with \"msct://\" thus it can't be MSCT qrCode; qrCodeUrl=\(qrCodeUrl)")
            return nil
        }
        
        NobidLogger.dump("[payment-MSCT] VP: chosenCredentialDict=\(chosenCredentialDict)")
        
        guard let psp = chosenCredentialDict?["psp"] as? String else {
            NobidLogger.error("[payment-MSCT] VP: retrieveMsctUrl: psp NOT FOUND in chosenCredentialDict;")
            return nil
        }
        NobidLogger.debug("[payment-MSCT] VP: retrieveMsctUrl: psp=\(psp)")
        
        guard let pspUrl = URL(string: psp)?.appendingPathComponent(".well-known/psp") else {
            NobidLogger.error("[payment-MSCT] VP: retrieveMsctUrl: failed to construct pspUrl; string=\(psp);")
            return nil
        }
        NobidLogger.debug("[payment-MSCT] VP: retrieveMsctUrl: pspUrl=\(pspUrl)")
        
        guard let pspMetadataResponse = await PspMetadataFetcher.fetchPspMetadata(pspUrl: pspUrl) else {
            NobidLogger.error("[payment-MSCT] VP: retrieveMsctUrl: failed to fetch pspMetadataResponse;")
            return nil
        }
        
        guard let scheme = chosenCredentialDict?["scheme"] as? String else {
            NobidLogger.error("[payment-MSCT] VP: retrieveMsctUrl: scheme NOT FOUND in chosenCredentialDict;")
            return nil
        }
        
        guard let msct_uri = pspMetadataResponse.schemes[scheme]?.msctUri else {
            NobidLogger.error("[payment-MSCT] VP: retrieveMsctUrl: msct_uri NOT FOUND in pspMetadata;")
            return nil
        }
        guard let docId = chosenCredentialDict?["docId"] as? String else {
            NobidLogger.error("[payment-MSCT] VP: retrieveMsctUrl: docId NOT FOUND in chosenCredentialDict;")
            return nil
        }
        NobidLogger.debug("[payment-MSCT] VP: retrieveMsctUrl: docId=\(docId)")
        
        guard let paymentContext = paymentContext else {
            NobidLogger.error("BUG: paymentContext is nil in retrieveMsctUrl")
            return nil
        }
        paymentContext.selectedDocPaymentStatusUri = pspMetadataResponse.schemes[scheme]?.paymentStatusUri
        NobidLogger.debug("[paymentStatus] VP: retrieveMsctUrl: SET  selectedDocPaymentStatusUri=\(paymentContext.selectedDocPaymentStatusUri?.absoluteString ?? "NIL")")
        
        let retVal = msct_uri.appendingPathComponent(docId)
        NobidLogger.debug("[payment-MSCT] VP: retrieveMsctUrl: retVal=\(retVal)")
        return retVal
    }
}
