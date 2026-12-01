//
//  PersistenceController.swift
//  Calendario
//

import CoreData

/// Owns the Core Data stack. The store is a local cache of what's in Firestore
/// (plus holidays from the REST API), so the app opens instantly and still
/// shows calendars when the device is offline.
final class PersistenceController {
    static let shared = PersistenceController()

    /// Loaded once and shared, so several containers (e.g. in tests) don't
    /// each register their own copy of the entity classes.
    private static let model: NSManagedObjectModel = {
        guard let url = Bundle(for: PersistenceController.self).url(forResource: "Calendario", withExtension: "momd"),
              let model = NSManagedObjectModel(contentsOf: url) else {
            fatalError("Calendario.momd is missing from the app bundle")
        }
        return model
    }()

    let container: NSPersistentContainer

    var viewContext: NSManagedObjectContext { container.viewContext }

    /// - Parameter inMemory: Use a throwaway store (for tests and previews).
    init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "Calendario", managedObjectModel: Self.model)
        if inMemory {
            container.persistentStoreDescriptions.first?.url = URL(fileURLWithPath: "/dev/null")
        }
        container.loadPersistentStores { description, error in
            if let error {
                // The store only holds cached data, so a failure is not fatal:
                // the app keeps working from Firestore and just loses the offline cache.
                print("Core Data store failed to load (\(description.url?.lastPathComponent ?? "?")): \(error)")
            }
        }
        container.viewContext.automaticallyMergesChangesFromParent = true
        // Upserts rely on the `id` uniqueness constraints in the model.
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }
}
