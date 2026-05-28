import Foundation

public protocol DataStore: Sendable {
    func fetchContacts() throws -> [Contact]
    func saveContact(_ contact: Contact) throws
    func deleteContact(id: UUID) throws
    func fetchInteractionLogs() throws -> [InteractionLog]
    func saveInteraction(_ log: InteractionLog) throws
    func fetchContentCache() throws -> [ContentItem]
    func replaceContentCache(_ items: [ContentItem]) throws
    func clearDailyCache() throws
    func fetchNewsSources() throws -> [NewsSource]
    func saveNewsSource(_ source: NewsSource) throws
    func deleteNewsSource(id: UUID) throws
}
