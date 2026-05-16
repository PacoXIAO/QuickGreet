import Foundation

public enum ContactCSVError: Error, Equatable {
    case missingHeader
    case invalidColumnCount(line: Int)
    case invalidWeight(line: Int, value: String)
    case invalidEnabled(line: Int, value: String)
    case unterminatedQuotedField
}

public struct ContactCSVCodec: Sendable {
    public init() {}

    public func decode(_ csv: String) throws -> [Contact] {
        let rows = try parseRows(csv)
        guard rows.first == ["name", "category", "tags", "weight", "language", "notes", "enabled"] else {
            throw ContactCSVError.missingHeader
        }

        return try rows.dropFirst().enumerated().map { offset, columns in
            let line = offset + 2
            guard columns.count == 7 else {
                throw ContactCSVError.invalidColumnCount(line: line)
            }
            guard let weight = Int(columns[3]) else {
                throw ContactCSVError.invalidWeight(line: line, value: columns[3])
            }
            guard 1...10 ~= weight else {
                throw ContactCSVError.invalidWeight(line: line, value: columns[3])
            }
            guard let isEnabled = parseEnabled(columns[6]) else {
                throw ContactCSVError.invalidEnabled(line: line, value: columns[6])
            }

            return Contact(
                fullName: columns[0],
                surname: String(columns[0].prefix(1)),
                category: columns[1],
                tags: columns[2].split(separator: ";").map(String.init),
                weight: weight,
                languageCode: columns[4],
                notes: columns[5],
                isEnabled: isEnabled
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

    private func parseRows(_ csv: String) throws -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        var endedWithRowSeparator = false
        let characters = Array(csv)
        var index = 0

        while index < characters.count {
            let char = characters[index]

            if inQuotes {
                if char == "\"" {
                    if index + 1 < characters.count, characters[index + 1] == "\"" {
                        field.append("\"")
                        index += 2
                    } else {
                        inQuotes = false
                        index += 1
                    }
                } else if char == "\r" {
                    field.append("\n")
                    index += index + 1 < characters.count && characters[index + 1] == "\n" ? 2 : 1
                } else {
                    field.append(char)
                    index += 1
                }
                endedWithRowSeparator = false
            } else if char == "\"" {
                inQuotes = true
                endedWithRowSeparator = false
                index += 1
            } else if char == "," {
                row.append(field)
                field = ""
                endedWithRowSeparator = false
                index += 1
            } else if char == "\n" {
                row.append(field)
                rows.append(row)
                row = []
                field = ""
                endedWithRowSeparator = true
                index += 1
            } else if char == "\r" {
                row.append(field)
                rows.append(row)
                row = []
                field = ""
                endedWithRowSeparator = true
                index += index + 1 < characters.count && characters[index + 1] == "\n" ? 2 : 1
            } else {
                field.append(char)
                endedWithRowSeparator = false
                index += 1
            }
        }

        guard !inQuotes else {
            throw ContactCSVError.unterminatedQuotedField
        }

        if !endedWithRowSeparator || !row.isEmpty || !field.isEmpty {
            row.append(field)
            rows.append(row)
        }

        return rows
    }

    private func parseEnabled(_ value: String) -> Bool? {
        switch value.lowercased() {
        case "true":
            return true
        case "false":
            return false
        default:
            return nil
        }
    }

    private func escape(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains(";") {
            return "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return value
    }
}
