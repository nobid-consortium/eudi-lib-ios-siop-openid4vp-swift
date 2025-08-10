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


public class NobidPaymentTransactionsManager: ObservableObject {
    // Singleton instance
	public nonisolated(unsafe) static let shared = NobidPaymentTransactionsManager()
    
    // Published property for transactions, persisted to UserDefaults
	@Published public var paymentTransactions: [NobidPaymentTransaction] {
        didSet {
            saveToUserDefaults()
        }
    }
    
    // UserDefaults key
    private let transactionsKey = "NobidPaymentTransactions"
    
    // Private initializer to enforce singleton
    private init() {
        // Load from UserDefaults on initialization
        if let savedData = UserDefaults.standard.data(forKey: transactionsKey),
           let decodedTransactions = try? JSONDecoder().decode([NobidPaymentTransaction].self, from: savedData) {
            self.paymentTransactions = decodedTransactions
        } else {
            self.paymentTransactions = []
        }
    }
    
    // Save transactions to UserDefaults
    private func saveToUserDefaults() {
        if let encodedData = try? JSONEncoder().encode(paymentTransactions) {
            UserDefaults.standard.set(encodedData, forKey: transactionsKey)
        }
    }
    
    public func transactions(forDocument id: String?) -> [NobidPaymentTransaction] {
        guard let id = id else { return paymentTransactions }
        return paymentTransactions.filter { $0.docId == id }
    }
        
    // Add a new payment transaction
//    func addPaymentTransaction(
//        amount: String,
//        merchant: String,
//        currency: String,
//        status: NobidPaymentStatus
//    ) {
//        let newTransaction = NobidPaymentTransaction(
//            docId: UUID().uuidString,
//            amount: amount,
//            paymentId: <#String#>,
//            merchant: merchant,
//            currency: currency,
//            note: "",
//            status: status,
//			statusUpdateUrl: nil
//        )
//        paymentTransactions.append(newTransaction)
//    }
    
	public func updateStatus(id: UUID, status: NobidPaymentStatus) {
        if let index = paymentTransactions.firstIndex(where: { $0.id == id }) {
            var transaction = paymentTransactions[index]
			guard transaction.status != status else { return }
            transaction.updated = Date()
            transaction.status = status
            paymentTransactions[index] = transaction
        }
    }
    
//	public func updateTransaction(paymentTransaction: NobidPaymentTransaction) {
//		if let index = paymentTransactions.firstIndex(where: { $0.id == paymentTransaction.id }) {
//			let oldT = paymentTransactions[index]
//			guard paymentTransaction.status != oldT.status else { return }
//			paymentTransaction.updated = Date()
//            paymentTransactions[index] = paymentTransaction
//        }
//    }
}
