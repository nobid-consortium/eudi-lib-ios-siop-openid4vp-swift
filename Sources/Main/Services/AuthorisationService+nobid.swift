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
import nobid_core

extension AuthorisationService {
    func nobidPostRequest(poster: Posting, request: URLRequest) async -> Result<(String, Bool), PostError> {

        struct NobidAuthorizationResponseResponse: Codable {
            let redirectUri: String?
            let paymentId: String?
            let paymentStatus: PaymentStatusCode?
            let paymentStatusUri: String?
            
            // Coding keys to map JSON keys to Swift properties
            enum CodingKeys: String, CodingKey {
                case redirectUri = "redirect_uri"
                case paymentId = "payment_id"
                case paymentStatus = "payment_status"
                case paymentStatusUri = "payment_status_uri"
            }
        }
        
        let result: Result<NobidAuthorizationResponseResponse, PostError> = await poster.post(
          request: request
        )
        switch result {
        case .success(let response):
            NobidLogger.debug("[paymentTransaction][paymentStatus] nobidPostRequest: response (POST) DECODED: response=\(response)")
            await addPaymentTransaction(paymentId: response.paymentId ?? "",
                                        paymentContext: NobidServiceRegistry.shared.paymentContext)

            NobidLogger.debug("[paymentTransaction][paymentStatus] NobidAuthorizationResponseResponse: redirectUri=\(response.redirectUri ?? "nil"); paymentId=\(response.paymentId ?? "nil");")
            return .success((response.redirectUri ?? "", true))
        case .failure(let error):
            NobidLogger.taskSucceed("[paymentTransaction][paymentStatus] nobidPostRequest: response (POST) FAILED: error=\(error)")
            return .failure(error)
        }
    }
            
    public func addPaymentTransaction(paymentId: String, paymentContext: NobidPaymentContext? = nil) async {
        guard let paymentContext = paymentContext else {
            NobidLogger.error("[paymentTransaction][paymentStatus] QUIT: BUG: paymentContext is nil in addPaymentTransaction")
            return
        }
        guard let docId = paymentContext.selectedMsctDocId else {
            NobidLogger.error("[paymentTransaction][paymentStatus] QUIT: BUG: addPaymentTransaction: docIdToPresentInfo is EMPTY")
            return
        }
            
        guard let a2pay = NobidUtilities.transactionDataFirstAsA2Pay(from: paymentContext.transactionData) else {
            NobidLogger.error("[paymentTransaction][paymentStatus] QUIT: BUG: addPaymentTransaction: transactionDataFirstAsA2Pay FAILED")
            return
        }
        
        var paymentStatusUri = paymentContext.selectedDocPaymentStatusUri
        if paymentStatusUri == nil {
            if let pspUrl = paymentContext.selectedDocPspUrl,
               let scheme = paymentContext.selectedDocScheme
            {
                NobidLogger.debug("[paymentTransaction][paymentStatus] addPaymentTransaction: about to fetch paymentStatusUri from pspMetadata (likely non-MSCT flow);")
                paymentStatusUri = await PspMetadataFetcher.fetchPaymentStatusUri(pspUrl: pspUrl.appendingPathComponent(".well-known/psp"), scheme: scheme)
            }
            else {
                NobidLogger.error("[paymentTransaction][paymentStatus] addPaymentTransaction: FAILED to fetch paymentStatusUri from pspMetadata because either pspUrl or scheme is not set (likely non-MSCT flow); Visit your payment credential claims psp and scheme. Both MUST BE SET!")
            }
        }
        else {
            NobidLogger.debug("[paymentTransaction][paymentStatus] addPaymentTransaction: SKIPPED to fetch paymentStatusUri from pspMetadata because it's already set (likely MSCT flow);")
        }
        
        let paymentTransaction = NobidPaymentTransaction(docId: docId, paymentId: paymentId, a2pay: a2pay, statusUpdateBaseUri: paymentStatusUri)
        
        NobidLogger.debug("[paymentTransaction][paymentStatus] addPaymentTransaction: docId=\(docId); paymentId=\(paymentId); a2pay.creditor_name=\(a2pay.creditor_name ?? "");")
        await MainActor.run {
            NobidPaymentTransactionsManager.shared.paymentTransactions.append(paymentTransaction)
            paymentContext.paymentTransaction = paymentTransaction
        }
    }

}
