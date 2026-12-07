import Foundation

struct ServerErrorEnvelope: Decodable, Equatable {
    let detail: ServerErrorDetail
}

struct ServerErrorDetail: Decodable, Equatable {
    let code: String
    let message: String

    /// 화면에 보여 줄 문구. 서버 메시지는 개발용 영어("Routine not found" 등)라서 그대로 쓰지 않는다.
    /// 한국어 메시지면 그대로 쓰고, 아니면 코드·내용을 보고 사용자가 이해할 수 있는 문장으로 바꾼다.
    var userMessage: String {
        if message.unicodeScalars.contains(where: { (0xAC00...0xD7A3).contains($0.value) }) {
            return message
        }
        if let known = Self.messagesByCode[code] { return known }
        let lowered = message.lowercased()
        for (keywords, text) in Self.messagesByKeywords
        where keywords.allSatisfy({ lowered.contains($0) }) {
            return text
        }
        return "요청을 처리하지 못했어요. 잠시 후 다시 시도해 주세요."
    }

    private static let messagesByCode: [String: String] = [
        "ACTIVE_WORKOUT_EXISTS": "이미 진행 중인 운동이 있어요. 진행 중인 운동을 먼저 마쳐 주세요.",
        "ACTIVE_GOAL_EXISTS": "이미 진행 중인 목표가 있어요.",
        "ALREADY_COMPLETED": "이미 완료된 항목이에요.",
        "SETS_INCOMPLETE": "아직 끝내지 않은 세트가 있어요.",
        "WORKOUT_VERSION_CONFLICT": "운동 내용이 다른 곳에서 바뀌었어요. 화면을 다시 불러온 뒤 시도해 주세요.",
        "GUIDE_NOT_FOUND": "이 운동은 아직 자세 가이드가 준비되지 않았어요.",
        "VALIDATION_ERROR": "입력한 값을 다시 확인해 주세요.",
        "OUT_OF_RANGE": "입력할 수 있는 범위를 벗어났어요.",
        "UNAUTHORIZED": "로그인이 만료됐어요. 다시 로그인해 주세요.",
        "INVALID_REFRESH_TOKEN": "로그인이 만료됐어요. 다시 로그인해 주세요.",
        "INVALID_CREDENTIALS": "이메일 또는 비밀번호가 맞지 않아요.",
        "EMAIL_ALREADY_REGISTERED": "이미 가입된 이메일이에요.",
        "RATE_LIMITED": "요청이 너무 많아요. 잠시 후 다시 시도해 주세요.",
        "TEMPORARY_FAILURE": "서버에 잠시 문제가 있어요. 잠시 후 다시 시도해 주세요.",
        "SERVICE_UNAVAILABLE": "서버에 잠시 문제가 있어요. 잠시 후 다시 시도해 주세요.",
        "SERVER_ERROR": "서버에 잠시 문제가 있어요. 잠시 후 다시 시도해 주세요.",
        "INTERNAL": "서버에 잠시 문제가 있어요. 잠시 후 다시 시도해 주세요."
    ]

    /// 코드로 구분되지 않을 때 영어 메시지에 들어 있는 단어로 판단한다. 위에서부터 먼저 맞는 것을 쓴다.
    private static let messagesByKeywords: [([String], String)] = [
        (["routine", "not found"], "이 루틴을 찾지 못했어요. 루틴을 다시 저장한 뒤 시도해 주세요."),
        (["no active goal"], "진행 중인 목표가 없어요. 마이에서 목표를 설정해 주세요."),
        (["goal", "not found"], "진행 중인 목표가 없어요. 마이에서 목표를 설정해 주세요."),
        (["workout", "not found"], "운동 기록을 찾지 못했어요."),
        (["exercise", "not found"], "운동 정보를 찾지 못했어요."),
        (["guide", "not found"], "이 운동은 아직 자세 가이드가 준비되지 않았어요."),
        (["photo", "not found"], "사진을 찾지 못했어요."),
        (["rest", "not found"], "진행 중인 휴식이 없어요."),
        (["record", "not found"], "이전 기록이 없어요."),
        (["not found"], "요청한 정보를 찾지 못했어요."),
        (["already"], "이미 처리된 요청이에요."),
        (["unauthorized"], "로그인이 만료됐어요. 다시 로그인해 주세요."),
        (["token"], "로그인이 만료됐어요. 다시 로그인해 주세요."),
        (["invalid"], "입력한 값을 다시 확인해 주세요.")
    ]
}

enum APIClientError: Error, Equatable {
    case invalidBaseURL
    case invalidURL
    case invalidResponse
    case missingBearerToken
    case server(statusCode: Int, detail: ServerErrorDetail)
    case unexpectedStatusCode(Int)
}
