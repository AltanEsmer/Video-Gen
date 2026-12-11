import Foundation

struct Timeline: Decodable {
    let beats: [Beat]

    private enum CodingKeys: String, CodingKey {
        case beats
    }

    init(from decoder: Decoder) throws {
        let timeline = try decoder.container(keyedBy: CodingKeys.self)
        var entries = try timeline.nestedUnkeyedContainer(forKey: .beats)
        var beats: [Beat] = []
        while !entries.isAtEnd {
            let number = entries.currentIndex + 1
            let decoder = try entries.superDecoder()
            beats.append(try Beat(from: decoder, number: number))
        }
        guard !beats.isEmpty else {
            throw RenderError("Timeline must contain at least one beat.")
        }
        self.beats = beats
    }
}

struct Beat {
    private enum CodingKeys: String, CodingKey {
        case title, duration, motion
    }

    let title: String
    let duration: Double
    let motion: String

    init(from decoder: Decoder, number: Int) throws {
        guard let fields = try? decoder.container(keyedBy: CodingKeys.self) else {
            throw RenderError("Beat \(number) must be a JSON object.")
        }
        guard let title = try? fields.decode(String.self, forKey: .title),
              !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw RenderError("Beat \(number) title must be a nonempty string.")
        }
        self.title = title
        self.duration = try fields.decode(Double.self, forKey: .duration)
        self.motion = try fields.decode(String.self, forKey: .motion)
    }
}
