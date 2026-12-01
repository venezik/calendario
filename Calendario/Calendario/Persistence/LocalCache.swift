//
//  LocalCache.swift
//  Calendario
//

import CoreData

/// Reads and writes the app's models to Core Data.
///
/// Firestore is the source of truth; this cache keeps the last snapshot the
/// device saw so screens can render before the network answers, and so the
/// app stays usable offline. Holidays fetched over REST are cached here too,
/// so each country/year is only downloaded once.
@MainActor
final class LocalCache {
    static let shared = LocalCache()

    private let context: NSManagedObjectContext
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(persistence: PersistenceController = .shared) {
        context = persistence.viewContext
    }

    // MARK: - Calendars

    func loadCalendars() -> [SharedCalendar] {
        let request = CDCalendar.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDCalendar.createdAt, ascending: true)]
        return ((try? context.fetch(request)) ?? []).compactMap(makeCalendar)
    }

    /// Makes the cache match `calendars`: inserts/updates each one and removes
    /// calendars the user is no longer a member of (their events cascade away).
    func replaceCalendars(_ calendars: [SharedCalendar]) {
        let keep = Set(calendars.map(\.id))
        let request = CDCalendar.fetchRequest()
        for stale in (try? context.fetch(request)) ?? [] where !keep.contains(stale.id ?? "") {
            context.delete(stale)
        }
        for calendar in calendars {
            let object = fetchCalendarObject(id: calendar.id) ?? CDCalendar(context: context)
            object.id = calendar.id
            object.name = calendar.name
            object.colorName = calendar.color.rawValue
            object.ownerId = calendar.ownerId
            object.memberIdsData = try? encoder.encode(calendar.memberIds)
            object.membersData = try? encoder.encode(calendar.members)
            object.createdAt = calendar.createdAt
            object.cachedAt = .now
        }
        save()
    }

    // MARK: - Events

    func loadEvents(calendarId: String) -> [CalendarEvent] {
        let request = CDEvent.fetchRequest()
        request.predicate = NSPredicate(format: "calendarId == %@", calendarId)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDEvent.start, ascending: true)]
        return ((try? context.fetch(request)) ?? []).compactMap(makeEvent)
    }

    func replaceEvents(_ events: [CalendarEvent], calendarId: String) {
        let keep = Set(events.map(\.id))
        let request = CDEvent.fetchRequest()
        request.predicate = NSPredicate(format: "calendarId == %@", calendarId)
        for stale in (try? context.fetch(request)) ?? [] where !keep.contains(stale.id ?? "") {
            context.delete(stale)
        }
        let parent = fetchCalendarObject(id: calendarId)
        for event in events {
            let object = fetchEventObject(id: event.id) ?? CDEvent(context: context)
            object.id = event.id
            object.calendarId = event.calendarId
            object.calendar = parent
            object.title = event.title
            object.notes = event.notes
            object.location = event.location
            object.start = event.start
            object.end = event.end
            object.isAllDay = event.isAllDay
            object.status = event.status.rawValue
            object.assigneeIdsData = try? encoder.encode(event.assigneeIds)
            object.checklistData = try? encoder.encode(event.checklist)
            object.createdBy = event.createdBy
            object.updatedAt = event.updatedAt
        }
        save()
    }

    // MARK: - Holidays

    /// Cached holidays, or `nil` if this country/year was never downloaded.
    func holidays(year: Int, countryCode: String) -> [Holiday]? {
        let request = CDHoliday.fetchRequest()
        request.predicate = NSPredicate(format: "year == %d AND countryCode == %@", year, countryCode)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDHoliday.date, ascending: true)]
        guard let objects = try? context.fetch(request), !objects.isEmpty else { return nil }
        return objects.compactMap { object in
            guard let date = object.date else { return nil }
            return Holiday(date: date,
                           localName: object.localName ?? "",
                           name: object.name ?? "",
                           countryCode: object.countryCode ?? countryCode)
        }
    }

    func saveHolidays(_ holidays: [Holiday], year: Int, countryCode: String) {
        let request = CDHoliday.fetchRequest()
        request.predicate = NSPredicate(format: "year == %d AND countryCode == %@", year, countryCode)
        for old in (try? context.fetch(request)) ?? [] { context.delete(old) }
        for holiday in holidays {
            let object = CDHoliday(context: context)
            object.date = holiday.date
            object.localName = holiday.localName
            object.name = holiday.name
            object.countryCode = countryCode
            object.year = Int16(year)
        }
        save()
    }

    // MARK: - Maintenance

    struct Stats: Equatable {
        var calendars: Int
        var events: Int
        var holidays: Int
    }

    func stats() -> Stats {
        Stats(calendars: (try? context.count(for: CDCalendar.fetchRequest())) ?? 0,
              events: (try? context.count(for: CDEvent.fetchRequest())) ?? 0,
              holidays: (try? context.count(for: CDHoliday.fetchRequest())) ?? 0)
    }

    /// Wipes everything, e.g. on sign-out so the next user never sees old data.
    func clearAll() {
        for request in [CDCalendar.fetchRequest(), CDEvent.fetchRequest(), CDHoliday.fetchRequest()] as [NSFetchRequest<NSFetchRequestResult>] {
            for case let object as NSManagedObject in (try? context.fetch(request)) ?? [] {
                context.delete(object)
            }
        }
        save()
    }

    // MARK: - Helpers

    private func save() {
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            print("Core Data save failed: \(error)")
            context.rollback()
        }
    }

    private func fetchCalendarObject(id: String) -> CDCalendar? {
        let request = CDCalendar.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id)
        request.fetchLimit = 1
        return try? context.fetch(request).first
    }

    private func fetchEventObject(id: String) -> CDEvent? {
        let request = CDEvent.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id)
        request.fetchLimit = 1
        return try? context.fetch(request).first
    }

    private func makeCalendar(_ object: CDCalendar) -> SharedCalendar? {
        guard let id = object.id, let name = object.name, let ownerId = object.ownerId else { return nil }
        return SharedCalendar(
            id: id,
            name: name,
            color: CalendarColor(rawValue: object.colorName ?? "") ?? .violet,
            ownerId: ownerId,
            memberIds: object.memberIdsData.flatMap { try? decoder.decode([String].self, from: $0) } ?? [],
            members: object.membersData.flatMap { try? decoder.decode([String: SharedCalendar.Member].self, from: $0) } ?? [:],
            createdAt: object.createdAt ?? .now
        )
    }

    private func makeEvent(_ object: CDEvent) -> CalendarEvent? {
        guard let id = object.id, let calendarId = object.calendarId,
              let start = object.start, let end = object.end else { return nil }
        return CalendarEvent(
            id: id,
            calendarId: calendarId,
            title: object.title ?? "",
            notes: object.notes ?? "",
            location: object.location ?? "",
            start: start,
            end: end,
            isAllDay: object.isAllDay,
            status: CalendarEvent.Status(rawValue: object.status ?? "") ?? .todo,
            assigneeIds: object.assigneeIdsData.flatMap { try? decoder.decode([String].self, from: $0) } ?? [],
            checklist: object.checklistData.flatMap { try? decoder.decode([CalendarEvent.ChecklistItem].self, from: $0) } ?? [],
            createdBy: object.createdBy ?? "",
            updatedAt: object.updatedAt ?? .now
        )
    }
}
