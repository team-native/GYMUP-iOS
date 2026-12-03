import Foundation
import XCTest
@testable import GYMUP

// 업로드 주소가 API 서버 자신(GYMUP-Backend의 PUT /photos/{id}/content)이면 JWT가 필요하다.
final class SameOriginPhotoUploadTests: NetworkingTestCase {
    func testUploadToAPIServerForwardsBearerToken() async throws {
        let requests = installUploadResponses(
            uploadURL: "https://api.example.test/api/v1/photos/photo-5/content"
        )

        try await upload(token: "app-secret-token")

        let putRequest = try XCTUnwrap(requests.values.first { $0.httpMethod == "PUT" })
        XCTAssertEqual(putRequest.url?.path, "/api/v1/photos/photo-5/content")
        XCTAssertEqual(putRequest.value(forHTTPHeaderField: "Authorization"), "Bearer app-secret-token")
        XCTAssertEqual(putRequest.value(forHTTPHeaderField: "Content-Type"), "image/jpeg")
    }

    func testUploadToSameHostOnDifferentPortDoesNotForwardBearerToken() async throws {
        let requests = installUploadResponses(
            uploadURL: "https://api.example.test:8443/api/v1/photos/photo-6/content"
        )

        try await upload(token: "app-secret-token")

        let putRequest = try XCTUnwrap(requests.values.first { $0.httpMethod == "PUT" })
        XCTAssertNil(putRequest.value(forHTTPHeaderField: "Authorization"))
    }

    func testUploadToAPIServerWithoutTokenFailsBeforeSending() async throws {
        let requests = installUploadResponses(
            uploadURL: "https://api.example.test/api/v1/photos/photo-7/content"
        )

        do {
            try await upload(token: nil, requestToken: "metadata-token")
            XCTFail("API 서버로 올리는데 토큰이 없으면 요청을 보내지 않아야 한다.")
        } catch let error as APIClientError {
            XCTAssertEqual(error, .missingBearerToken)
        }

        XCTAssertFalse(requests.values.contains { $0.httpMethod == "PUT" })
    }

    func testSameOriginComparesSchemeHostAndDefaultPort() throws {
        let base = try XCTUnwrap(URL(string: "https://API.example.test"))

        XCTAssertTrue(try XCTUnwrap(URL(string: "https://api.example.test:443/a")).isSameOrigin(as: base))
        XCTAssertFalse(try XCTUnwrap(URL(string: "http://api.example.test/a")).isSameOrigin(as: base))
        XCTAssertFalse(try XCTUnwrap(URL(string: "https://storage.example.test/a")).isSameOrigin(as: base))
        XCTAssertFalse(try XCTUnwrap(URL(string: "https://api.example.test:8443/a")).isSameOrigin(as: base))
    }

    /// 업로드 준비 요청은 `requestToken`으로, 실제 업로드는 `token`으로 인증하는 클라이언트를 쓴다.
    private func upload(token: String?, requestToken: String? = nil) async throws {
        let metadataService = PhotosAPIService(
            client: try makeClient(token: requestToken ?? token),
            uploadSession: makeUploadSession()
        )
        let response = try await metadataService.requestWorkoutPhotoUpload(
            workoutId: "workout-5",
            request: RequestWorkoutPhotoUploadRequest(fileName: "progress.jpg", contentType: "image/jpeg", size: 3)
        )
        let uploadService = PhotosAPIService(client: try makeClient(token: token), uploadSession: makeUploadSession())
        try await uploadService.uploadWorkoutPhoto(
            Data([1, 2, 3]),
            using: response,
            now: Date(timeIntervalSince1970: 1_800_000_000)
        )
    }

    private func makeUploadSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: configuration, delegate: PhotoUploadRedirectDelegate(), delegateQueue: nil)
    }
}

private final class RecordedRequests {
    var values: [URLRequest] = []
}

private func installUploadResponses(uploadURL: String) -> RecordedRequests {
    let recorded = RecordedRequests()
    StubURLProtocol.install { request in
        recorded.values.append(request)
        let isMetadataRequest = request.httpMethod == "POST"
        let response = try XCTUnwrap(
            HTTPURLResponse(
                url: try XCTUnwrap(request.url),
                statusCode: isMetadataRequest ? 201 : 204,
                httpVersion: nil,
                headerFields: nil
            )
        )
        let body = """
        {
          "photoId": "photo-5",
          "uploadUrl": "\(uploadURL)",
          "uploadHeaders": {"Content-Type": "image/jpeg"},
          "expiresAt": "2030-01-01T00:00:00Z"
        }
        """
        return (response, isMetadataRequest ? Data(body.utf8) : Data())
    }
    return recorded
}
