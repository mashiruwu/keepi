//
//  HomeInteractor.swift
//  Keepi
//
//  Created by Diego Henrick on 13/09/23.
//

import Foundation
import Combine
import FirebaseAuth
import FirebaseFirestore

class HomeInteractor: ObservableObject {
    private let transactionListManager: TransactionListManager
    let envelopeListManager: EnvelopeListManager
    let rulesListManager: RulesListManager
    private let aggregationService: EntryAggregationService

    @Published var listTransactions: [TransactionModel] = []
    
    // Review inbox is now managed by DraftManager
    
    @Published var listEnvelopes: [Envelope] = []
    @Published var merchantRules: [MerchantEnvelopeRule] = []
    @Published var categoryMappings: [ExternalCategoryMapping] = []
    @Published var errorMessage: String?
    @Published var isLoading = true
    @Published var loadFailed = false

    private var cancellables: [AnyCancellable] = []

    init(transactionListManager: TransactionListManager, envelopeListManager: EnvelopeListManager, rulesListManager: RulesListManager = RulesListManager(), aggregationService: EntryAggregationService = DefaultEntryAggregationService()) {
        self.transactionListManager = transactionListManager
        self.envelopeListManager = envelopeListManager
        self.rulesListManager = rulesListManager
        self.aggregationService = aggregationService

        cancellables.append(contentsOf: [
            transactionListManager.publisher.sink(receiveCompletion: { completion in
                if case let .failure(error) = completion {
                    self.errorMessage = error.localizedDescription
                }
            }, receiveValue: { list in
                self.listTransactions = list
            }),

            envelopeListManager.publisher.sink(receiveCompletion: { completion in
                if case let .failure(error) = completion {
                    self.errorMessage = error.localizedDescription
                }
            }, receiveValue: { list in
                self.listEnvelopes = list
            }),
            
            rulesListManager.$merchantRules.sink(receiveValue: { rules in
                self.merchantRules = rules
            }),
            
            rulesListManager.$categoryMappings.sink(receiveValue: { mappings in
                self.categoryMappings = mappings
            })
        ])
    }

    func loadData() {
        if MockData.isEnabled {
            self.listEnvelopes = MockData.envelopes()
            self.listTransactions = MockData.transactions()
            self.isLoading = false
            return
        }

        rulesListManager.refreshUserIdIfNeeded()
        loadFailed = false
        transactionListManager.fetchTransactions { error in
            DispatchQueue.main.async {
                self.isLoading = false
                if error != nil {
                    self.loadFailed = true
                } else {
                    self.flushQuickLogQueue()
                }
            }
        }
        envelopeListManager.fetchEnvelopes { error in
            if let error {
                self.errorMessage = error.localizedDescription
            }
        }
    }

    func removeTransaction(indexItem: Int, completion: ((Error?) -> Void)? = nil) {
        guard listTransactions.indices.contains(indexItem) else {
            errorMessage = String(localized: "Selected entry no longer exists.")
            completion?(NSError(domain: "Keepi", code: 404, userInfo: [NSLocalizedDescriptionKey: errorMessage!]))
            return
        }

        transactionListManager.removeTransaction(indexItem: indexItem) { error in
            if let error {
                self.errorMessage = error.localizedDescription
            }
            completion?(error)
        }
    }

    func removeTransaction(id: String, completion: ((Error?) -> Void)? = nil) {
        if isMock {
            listTransactions.removeAll { $0.id == id }
            completion?(nil)
            return
        }
        transactionListManager.removeTransaction(id: id) { error in
            if let error {
                self.errorMessage = error.localizedDescription
            }
            completion?(error)
        }
    }

    /// Turns purchases logged from Siri/Shortcuts into "reflect later" entries.
    /// Each one is removed from the queue only after it was saved.
    func flushQuickLogQueue() {
        guard !MockData.isEnabled else { return }
        for purchase in QuickLogQueue.all() {
            if listTransactions.contains(where: { $0.id == purchase.id }) {
                QuickLogQueue.remove(id: purchase.id)
                continue
            }
            transactionListManager.addTransaction(transaction: QuickLogQueue.makeTransaction(purchase)) { error in
                let nsError = error as NSError?
                if error == nil || nsError?.code == 409 {
                    QuickLogQueue.remove(id: purchase.id)
                }
            }
        }
    }

    func removeEnvelope(indexItem: Int, completion: ((Error?) -> Void)? = nil) {
        guard listEnvelopes.indices.contains(indexItem) else {
            errorMessage = String(localized: "Selected envelope no longer exists.")
            completion?(NSError(domain: "Keepi", code: 404, userInfo: [NSLocalizedDescriptionKey: errorMessage!]))
            return
        }

        removeEnvelope(envelopeId: listEnvelopes[indexItem].id, completion: completion)
    }

    func removeEnvelope(envelopeId: String, completion: ((Error?) -> Void)? = nil) {
        guard listEnvelopes.contains(where: { $0.id == envelopeId }) else {
            errorMessage = String(localized: "Selected envelope no longer exists.")
            completion?(NSError(domain: "Keepi", code: 404, userInfo: [NSLocalizedDescriptionKey: errorMessage!]))
            return
        }

        guard CRUDValidation.canDeleteEnvelope(envelopeId: envelopeId, trades: listTransactions) else {
            errorMessage = String(localized: "Move or delete entries before removing this envelope.")
            completion?(NSError(domain: "Keepi", code: 409, userInfo: [NSLocalizedDescriptionKey: errorMessage!]))
            return
        }

        envelopeListManager.removeEnvelope(envelopeId: envelopeId) { error in
            if let error {
                self.errorMessage = error.localizedDescription
            }
            completion?(error)
        }
    }

    private var isMock: Bool { MockData.isEnabled }

    func updateTransaction(transaction: TransactionModel, completion: ((Error?) -> Void)? = nil) {
        if isMock {
            if let i = listTransactions.firstIndex(where: { $0.id == transaction.id }) { listTransactions[i] = transaction }
            listTransactions.sort { $0.date > $1.date }
            completion?(nil)
            return
        }
        transactionListManager.updateTransaction(transaction: transaction) { error in
            if let error {
                self.errorMessage = error.localizedDescription
            }
            completion?(error)
        }
    }

    func updateEnvelope(envelope: Envelope, completion: ((Error?) -> Void)? = nil) {
        if isMock {
            if let i = listEnvelopes.firstIndex(where: { $0.id == envelope.id }) { listEnvelopes[i] = envelope }
            completion?(nil)
            return
        }
        envelopeListManager.updateEnvelope(envelope: envelope) { error in
            if let error {
                self.errorMessage = error.localizedDescription
            }
            completion?(error)
        }
    }

    func addTransaction(transaction: TransactionModel, completion: ((Error?) -> Void)? = nil) {
        if isMock {
            listTransactions.append(transaction)
            listTransactions.sort { $0.date > $1.date }
            completion?(nil)
            return
        }
        transactionListManager.addTransaction(transaction: transaction) { error in
            if let error {
                self.errorMessage = error.localizedDescription
            }
            completion?(error)
        }
    }

    func addEnvelope(envelope: Envelope, completion: ((Error?) -> Void)? = nil) {
        if isMock {
            listEnvelopes.insert(envelope, at: 0)
            completion?(nil)
            return
        }
        envelopeListManager.addEnvelope(envelope: envelope) { error in
            if let error {
                self.errorMessage = error.localizedDescription
            }
            completion?(error)
        }
    }

    func getEnvelopeNameById(id: String) -> String {
        guard !id.isEmpty else { return String(localized: "No envelope") }
        return listEnvelopes.first(where: { $0.id == id })?.name ?? String(localized: "Deleted envelope")
    }

    func spent(forEnvelopeId id: String, period: EntryPeriod = .month(Date())) -> Decimal {
        aggregationService.total(entries: listTransactions, envelopeID: id, period: period)
    }

    func entryCount(forEnvelopeId id: String, period: EntryPeriod = .month(Date())) -> Int {
        aggregationService.entries(from: listTransactions, envelopeID: id, period: period).count
    }

    func entries(forEnvelopeId id: String, period: EntryPeriod = .month(Date())) -> [TransactionModel] {
        aggregationService.entries(from: listTransactions, envelopeID: id, period: period).sorted { $0.date > $1.date }
    }

    func deleteAccountData(completion: @escaping (Error?) -> Void) {
        guard let user = Auth.auth().currentUser else {
            completion(NSError(domain: "Keepi", code: 401, userInfo: [NSLocalizedDescriptionKey: String(localized: "No signed-in account was found.")]))
            return
        }

        let db = Firestore.firestore()
        let userRef = db.collection("Users").document(user.uid)
        let legacyUserRef = db.collection("users").document(user.uid)
        let collections = [
            userRef.collection("Trades"),
            userRef.collection("Envelopes"),
            userRef.collection("merchantRules"),
            userRef.collection("categoryMappings"),
            legacyUserRef.collection("merchantRules"),
            legacyUserRef.collection("categoryMappings")
        ]

        deleteCollections(collections, index: 0) { error in
            guard error == nil else {
                completion(error)
                return
            }
            userRef.delete { error in
                guard error == nil else {
                    completion(error)
                    return
                }
                legacyUserRef.delete { legacyError in
                    guard legacyError == nil else {
                        completion(legacyError)
                        return
                    }
                    user.delete { error in
                        if error == nil {
                            do {
                                try DraftManager.shared.deleteAllData()
                            } catch {
                                completion(error)
                                return
                            }
                            self.listTransactions = []
                            self.listEnvelopes = []
                            self.merchantRules = []
                            self.categoryMappings = []
                            self.rulesListManager.clearLocalState()
                            DailyWidgetDataStore.clear()
                            QuickLogQueue.clear()
                            HabitStore.shared.clear()
                            ReminderManager.shared.disable()
                        }
                        completion(error)
                    }
                }
            }
        }
    }

    private func deleteCollections(_ collections: [CollectionReference], index: Int, completion: @escaping (Error?) -> Void) {
        guard collections.indices.contains(index) else {
            completion(nil)
            return
        }
        deleteDocuments(in: collections[index]) { error in
            guard error == nil else {
                completion(error)
                return
            }
            self.deleteCollections(collections, index: index + 1, completion: completion)
        }
    }

    private func deleteDocuments(in collection: CollectionReference, completion: @escaping (Error?) -> Void) {
        collection.limit(to: 400).getDocuments { snapshot, error in
            if let error {
                completion(error)
                return
            }

            guard let documents = snapshot?.documents, !documents.isEmpty else {
                completion(nil)
                return
            }

            let batch = Firestore.firestore().batch()
            documents.forEach { batch.deleteDocument($0.reference) }
            batch.commit { error in
                if let error {
                    completion(error)
                    return
                }

                self.deleteDocuments(in: collection, completion: completion)
            }
        }
    }
}
