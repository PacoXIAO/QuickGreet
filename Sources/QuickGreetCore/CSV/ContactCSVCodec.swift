import Foundation

public enum ContactCSVError: Error, Equatable {
    case missingHeader
    case invalidColumnCount(line: Int)
}

public struct ContactCSVCodec: Sendable {
    public init() {}

    public func decode(_ csv: String) throws -> [Contact] {
        let rows = csv.split(whereSeparator: \.isNewline).map(String.init)
        guard rows.first == "name,category,tags,weight,language,notes,enabled" else {
            throw ContactCSVError.missingHeader
        }

        return try rows.dropFirst().enumerated().map { offset, row in
            let columns = parseRow(row)
            guard columns.count == 7 else {
                throw ContactCSVError.invalidColumnCount(line: offset + 2)
            }

            return Contact(
                fullName: columns[0],
                surname: String(columns[0].prefix(1)),
                category: columns[1],
                tags: columns[2].split(separator: ";").map(String.init),
                weight: Int(columns[3]) ?? 1,
                languageCode: columns[4],
                notes: columns[5],
                isEnabled: columns[6].lowercased() == "true"
            )
        }
    }

    public func encode(_ contacts: [Contact]) throws -> String {
        let header = "name,category,tags,weight,language,notes,enabled"
        let rows = contacts.map { contact in
            [
                escape(contact.fullName),
                escape(contact.category),
                escape(contact.tags.joined(separator: ";")),
                String(contact.weight),
                escape(contact.languageCode),
                escape(contact.notes),
                String(contact.isEnabled)
            ].joined(separator: ",")
        }
        return ([header] + rows).joined(separator: "\n")
    }

    private func parseRow(_ row: String) -> [String] {
        var values: [String] = []
        var current = ""
        var inQuotes = false
        var iterator = row.makeIterator()

        while let char = iterator.next() {
            if char == "\"" {
                inQuotes.toggle()
            } else if char == "," && !inQuotes {
                values.append(current)
                current = ""
            } else {
                current.append(char)
            }
        }

        values.append(current)
        return values
    }

    private func escape(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains(";") {
            return "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return value
    }
}
