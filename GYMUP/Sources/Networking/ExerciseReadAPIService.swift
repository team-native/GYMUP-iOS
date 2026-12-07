import Foundation

struct ExerciseFirstTimeStatusResponse: Codable, Equatable {
    let exerciseId: String
    let isFirstTime: Bool
    let guideAvailable: Bool
}

struct ExerciseGuideResponse: Codable, Equatable {
    let exerciseId: String
    let mediaUrl: String
    let targetMuscles: [String]
    let keyPoints: [String]
    let commonMistakes: [String]
    /// 서버가 함께 주는 안전 안내와 시범 영상 출처. 예전 서버 응답에는 없을 수 있다.
    var safetyNotice: String?
    var mediaAttribution: String?
}

extension ExerciseGuideResponse {
    /// 영상이 없는 운동은 서버가 mediaUrl을 null로 주거나 빼도 가이드 전체를 버리지 않도록 빈 문자열로 받는다.
    /// 빈 문자열이면 가이드 화면은 운동 사진과 "영상 준비 중"을 보여 준다.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        exerciseId = try container.decode(String.self, forKey: .exerciseId)
        mediaUrl = try container.decodeIfPresent(String.self, forKey: .mediaUrl) ?? ""
        targetMuscles = try container.decode([String].self, forKey: .targetMuscles)
        keyPoints = try container.decode([String].self, forKey: .keyPoints)
        commonMistakes = try container.decode([String].self, forKey: .commonMistakes)
        safetyNotice = try container.decodeIfPresent(String.self, forKey: .safetyNotice)
        mediaAttribution = try container.decodeIfPresent(String.self, forKey: .mediaAttribution)
    }
}

struct PreviousExerciseRecordQuery {
    let beforeWorkoutId: String?

    var queryItems: [URLQueryItem] {
        beforeWorkoutId.map { [URLQueryItem(name: "beforeWorkoutId", value: $0)] } ?? []
    }
}

struct PreviousExerciseRecordResponse: Codable, Equatable {
    let exerciseId: String
    let hasPreviousRecord: Bool
    // 서버는 이전 기록이 없으면 exerciseId와 hasPreviousRecord만 보낸다.
    let weight: Double?
    let reps: Int?
    let setIndex: Int?
    let performedAt: String?
    /// 지난 세션의 완료 세트 전체. 서버에 추가를 요청한 필드라 아직은 오지 않을 수 있다.
    var sets: [PreviousExerciseSetRecord]?
}

struct PreviousExerciseSetRecord: Codable, Equatable {
    /// 1부터 세는 세트 번호(세트 기록 API와 같은 기준).
    let setIndex: Int
    let weight: Double
    let reps: Int
}

protocol ExerciseGuidanceReading {
    @MainActor
    func firstTimeStatus(exerciseId: String) async throws -> ExerciseFirstTimeStatusResponse

    @MainActor
    func guide(exerciseId: String) async throws -> ExerciseGuideResponse
}

struct ExerciseReadAPIService: ExerciseGuidanceReading {
    private let client: APIClient

    init(client: APIClient) {
        self.client = client
    }

    @MainActor
    func firstTimeStatus(exerciseId: String) async throws -> ExerciseFirstTimeStatusResponse {
        let endpoint = APIEndpoint(
            method: .get,
            path: "/api/v1/exercises/\(exerciseId)/first-time-status",
            expectedStatusCode: 200
        )
        return try await client.send(endpoint, as: ExerciseFirstTimeStatusResponse.self)
    }

    @MainActor
    func guide(exerciseId: String) async throws -> ExerciseGuideResponse {
        let endpoint = APIEndpoint(
            method: .get,
            path: "/api/v1/exercises/\(exerciseId)/guide",
            expectedStatusCode: 200
        )
        return try await client.send(endpoint, as: ExerciseGuideResponse.self)
    }

    func previousRecord(
        exerciseId: String,
        query: PreviousExerciseRecordQuery = PreviousExerciseRecordQuery(beforeWorkoutId: nil)
    ) async throws -> PreviousExerciseRecordResponse {
        let endpoint = APIEndpoint(
            method: .get,
            path: "/api/v1/exercises/\(exerciseId)/previous-record",
            queryItems: query.queryItems,
            expectedStatusCode: 200
        )
        return try await client.send(endpoint, as: PreviousExerciseRecordResponse.self)
    }
}
