import Foundation

/// Lecture et affichage des temps de record saisis à la main (« 23:00 », « 1:25:00 »).
public enum RecordTime {
    /// « 23:00 » = 23 min, « 1:25:00 » = 1 h 25. Un nombre seul n'est pas accepté (minutes ou secondes ?).
    public static func parse(_ text: String) -> TimeInterval? {
        let parts = text.trimmingCharacters(in: .whitespaces).split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2 || parts.count == 3 else { return nil }
        var numbers: [Int] = []
        for part in parts {
            guard let value = Int(part.trimmingCharacters(in: .whitespaces)), value >= 0 else { return nil }
            numbers.append(value)
        }
        let seconds = numbers.last!
        let minutes = numbers[numbers.count - 2]
        guard seconds < 60 else { return nil }
        if numbers.count == 3 {
            guard minutes < 60 else { return nil }
            let total = numbers[0] * 3600 + minutes * 60 + seconds
            return total > 0 ? TimeInterval(total) : nil
        }
        let total = minutes * 60 + seconds
        return total > 0 ? TimeInterval(total) : nil
    }

    /// « 23:00 » ou « 1:25:00 ».
    public static func format(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let rest = total % 60
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, rest) : String(format: "%d:%02d", minutes, rest)
    }
}
