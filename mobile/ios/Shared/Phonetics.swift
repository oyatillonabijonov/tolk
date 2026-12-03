import Foundation

struct Phonetics: Decodable {
    let letters: [String: String]
    let digraphs: [String: String]
    let consonants: String
    let corrections: [String: String]

    static let bundled: Phonetics = {
        guard let url = Bundle.main.url(forResource: "rules", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let rules = try? JSONDecoder().decode(Phonetics.self, from: data) else {
            return Phonetics(letters: [:], digraphs: [:], consonants: "", corrections: [:])
        }
        return rules
    }()

    func convert(_ latin: String, commit: Bool = false) -> String {
        let letters = Array(latin)
        let lower = Array(latin.lowercased())
        var output = ""
        var start = 0
        while start < lower.count {
            let end = min(start + 4, lower.count)
            let match = (start..<end).reversed().first {
                digraphs[String(lower[start...$0])] != nil
            } ?? start
            let token = String(lower[start...match])
            var letter = digraphs[token] ?? self.letters[token] ?? token
            if token == "y", let previous = output.last, consonants.contains(previous.lowercased()) {
                letter = "ы"
            }
            output += letters[start].isUppercase ? letter.uppercased() : letter
            start = match + 1
        }
        guard commit, let corrected = corrections[output.lowercased()] else { return output }
        if output == output.uppercased() { return corrected.uppercased() }
        return output.first?.isUppercase == true ? corrected.prefix(1).uppercased() + corrected.dropFirst() : corrected
    }
}
