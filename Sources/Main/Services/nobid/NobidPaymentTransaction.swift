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


// Enum for payment status
public enum NobidPaymentStatus: String, Codable, CaseIterable {
    case pending
    case canceled
    case completed
}

public extension NobidPaymentStatus {
	init(status: PaymentStatusCode) {
		switch status {
		case .received, .acceptedCustomerProfile, .acceptedSettlementInProgress, .pending, .onHold, .partiallyAccepted:
			self = .pending
		case .acceptedSettlementCompleted:
			self = .completed
		case .notAuthorized, .rejected, .cancelled:
			self = .canceled
		case .unknown:
			self = .pending // Fallback for unknown status
		}
	}
}


// Payment transaction model
public struct NobidPaymentTransaction: Identifiable, Codable {
	public let id: UUID // Unique identifier
    public let docId: String
	public let paymentId: String
	public let created: Date
	public var updated: Date
	public var amount: String // String to handle formatting (e.g., "10.99")
	public var merchant: String
    public let merchantLogo: URL?
	public var currency: String // e.g., "USD", "EUR"
	public var note: String
	public var status: NobidPaymentStatus
	public var statusUpdateUrl: URL?
    
    // Initializer
    init(
        id: UUID = UUID(),
        docId: String,
        paymentId: String,
        created: Date = Date(),
        updated: Date = Date(),
        amount: String,
        merchant: String,
        merchantLogo: URL? = nil,
        currency: String,
        note: String,
        status: NobidPaymentStatus,
		statusUpdateUrl: URL?
    ) {
        self.id = id
        self.docId = docId
        self.paymentId = paymentId
        self.created = created
        self.updated = updated
        self.amount = amount
        self.merchant = merchant
        self.merchantLogo = merchantLogo
        self.currency = currency
        self.note = note
        self.status = status
		self.statusUpdateUrl = statusUpdateUrl
    }
}

public extension NobidPaymentTransaction {
    public static func mocked() -> NobidPaymentTransaction {
      NobidPaymentTransaction(
        id: UUID(),
        docId: "docId",
        paymentId: "paymentId",
        created: Date(),
        updated: Date(),
        amount: "10.99",
        merchant: "Merchant Name",
        merchantLogo: URL(string: "https://i.pi nimg.com/736x/eb/90/b2/eb90b21747c8ac7fe2d42fb4d4b3fe01.jpg"),
        currency: "USD",
        note: "Payment Note",
        status: .completed,
        statusUpdateUrl: URL(string: "https://example.com/status")
       )
    }
    
    public static func mockedList() -> [NobidPaymentTransaction] {
      [
        mocked(),
        mocked(),
        mocked(),
      ]
    }
}

public extension NobidPaymentTransaction {
    
    init(docId: String, paymentId: String, a2pay: TransactionDataA2Pay, statusUpdateBaseUri: URL?) {
        
        //    {
        //      "payment_id": "1bb06595-3783-45f1-8e1d-6c791ea9c60d",
        //      "creditor_account": {
        //        "iban": "DE89370400440532013000"
        //      },
        //      "instructed_amount": "70.23",
        //      "currency": "EUR",
        //      "creditor_name": "Test Merchant",
        //      "purpose": "Test Payment 1bb06595-3783-45f1-8e1d-6c791ea9c60d",
        //      "type": "PaymentRequest",
        //      "credential_ids": [
        //        "A2Pay"
        //      ],
        //      "transaction_data_hashes_alg": [
        //        "SHA256"
        //      ]
        //    }
        
        self.id = UUID(uuidString: a2pay.payment_id ?? "") ?? UUID()
        self.docId = docId
        self.paymentId = paymentId
        self.created = Date()
        self.updated = Date()
        self.amount = a2pay.instructed_amount ?? "??"
        self.merchant = a2pay.creditor_name ?? ""
        self.merchantLogo = a2pay.creditor_logo
        self.currency = a2pay.currency ?? "??"
        self.note = a2pay.purpose ?? ""
        self.status = .pending
		
        if let statusUpdateBaseUri {
            //self.statusUpdateUrl = statusUpdateBaseUri.appendingPathComponent(docId).appendingPathComponent(paymentId)
            self.statusUpdateUrl = statusUpdateBaseUri.appendingPathComponent(paymentId)
        }
        
        if (self.statusUpdateUrl == nil) {
            NobidLogger.error("[paymentStatus] addPaymentTransaction: statusUpdateUrl is NIL: statusUpdateBaseUri=\(statusUpdateBaseUri?.absoluteString ?? "nil"); docId=\(docId); paymentId=\(paymentId)")
        }
        else {
            NobidLogger.debug("[paymentStatus] addPaymentTransaction: SET statusUpdateUrl=\(statusUpdateUrl)")
        }
    }
}
