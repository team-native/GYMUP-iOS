import ProjectDescription

let project = Project(
    name: "GYMUP",
    packages: [
        .remote(url: "https://github.com/spotify/ios-sdk.git", requirement: .exact("5.0.1")),
    ],
    targets: [
        .target(
            name: "GYMUP",
            destinations: .iOS,
            product: .app,
            bundleId: "com.teamnative.gymup",
            deploymentTargets: .iOS("17.0"),
            infoPlist: .extendingDefault(
                with: [
                    // Release reads this build setting (see the Release configuration below). Debug uses Config/Info-Debug.plist.
                    // An empty value is invalid and disables API services.
                    "GYMUP_API_BASE_URL": "$(GYMUP_API_BASE_URL)",
                    "GYMUP_SPOTIFY_CLIENT_ID": "$(GYMUP_SPOTIFY_CLIENT_ID)",
                    "GYMUP_SPOTIFY_REDIRECT_URI": "com.teamnative.gymup.spotify://oauth/callback",
                    "CFBundleURLTypes": [
                        [
                            "CFBundleURLName": "com.teamnative.gymup.spotify",
                            "CFBundleURLSchemes": ["com.teamnative.gymup.spotify"],
                        ],
                    ],
                    "UILaunchScreen": [:],
                    "NSSupportsLiveActivities": true,
                    "NSCameraUsageDescription": "운동 기록 사진을 촬영하기 위해 카메라 접근 권한이 필요합니다.",
                    "NSPhotoLibraryAddUsageDescription": "운동 기록 사진을 앨범에 저장하기 위해 사진 추가 권한이 필요합니다.",
                    "NSAppleMusicUsageDescription": "운동 중 선택한 Apple Music 플레이리스트를 재생하기 위해 음악 접근 권한이 필요합니다.",
                    "UIBackgroundModes": ["audio"],
                    "LSApplicationQueriesSchemes": ["spotify"],
                    "UIAppFonts": [
                        "NotoSansKR[wght].ttf",
                        "Fonts/GothicA1-Medium.ttf",
                        "Fonts/GothicA1-SemiBold.ttf",
                        "Fonts/GothicA1-Bold.ttf",
                        "Fonts/GothicA1-ExtraBold.ttf",
                        "Fonts/BarlowCondensed-Black.ttf",
                        "Fonts/BarlowCondensed-Bold.ttf",
                        "Fonts/BarlowCondensed-ExtraBold.ttf",
                        "Fonts/Archivo[wdth,wght].ttf",
                    ],
                ]
            ),
            sources: ["GYMUP/Sources/**"],
            resources: [
                "GYMUP/Resources/Assets.xcassets",
                .folderReference(path: "GYMUP/Resources/Fonts"),
                "GYMUP/Resources/*.ttf",
                // App Store 제출용 개인정보 매니페스트: UserDefaults 사용 이유와 서버로 보내는 데이터 종류.
                "GYMUP/Resources/PrivacyInfo.xcprivacy",
            ],
            dependencies: [
                .target(name: "GYMUPWidgetExtension"),
                .package(product: "SpotifyiOS"),
            ],
            settings: .settings(
                base: [
                    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
                    // Spotify Developer Dashboard의 GYMUP 앱 Client ID(PKCE용 공개 값). Client secret은 앱에 넣지 않는다.
                    "GYMUP_SPOTIFY_CLIENT_ID": "575481dbc18b4027bf180cdf72a888fe",
                ],
                configurations: [
                    .debug(
                        name: "Debug",
                        // Preserve the ATS nested dictionary from a complete Debug-only plist.
                        settings: [
                            "GENERATE_INFOPLIST_FILE": "NO",
                            "INFOPLIST_FILE": "$(SRCROOT)/Config/Info-Debug.plist",
                        ]
                    ),
                    .release(
                        name: "Release",
                        // Development server until the production host is decided (team-native/GYMUP-Backend#23).
                        settings: ["GYMUP_API_BASE_URL": "https://gymup-dev.https.gsmsv.site"]
                    )
                ]
            )
        ),
        .target(
            name: "GYMUPWidgetExtension",
            destinations: .iOS,
            product: .appExtension,
            bundleId: "com.teamnative.gymup.widgets",
            deploymentTargets: .iOS("17.0"),
            infoPlist: .extendingDefault(
                with: [
                    "NSExtension": [
                        "NSExtensionPointIdentifier": "com.apple.widgetkit-extension",
                    ],
                    "NSSupportsLiveActivities": true,
                    // 라이브 액티비티가 실제로 쓰는 폰트만 넣는다(WorkoutRestLiveActivity.swift 기준).
                    "UIAppFonts": [
                        "BarlowCondensed-Black.ttf",
                        "BarlowCondensed-Bold.ttf",
                        "BarlowCondensed-ExtraBold.ttf",
                        "GothicA1-Medium.ttf",
                        "GothicA1-Bold.ttf",
                        "Archivo[wdth,wght].ttf",
                    ],
                ]
            ),
            sources: [
                "GYMUPWidgetExtension/Sources/**",
                "GYMUP/Sources/Features/WorkoutSession/WorkoutRestActivityAttributes.swift",
                "GYMUP/Sources/Features/WorkoutSession/WorkoutRestTimerIntent.swift",
            ],
            resources: [
                .glob(
                    pattern: "GYMUP/Resources/Fonts/*.ttf",
                    excluding: ["GYMUP/Resources/Fonts/GothicA1-SemiBold.ttf", "GYMUP/Resources/Fonts/GothicA1-ExtraBold.ttf"]
                ),
            ],
            dependencies: []
        ),
        .target(
            name: "GYMUPTests",
            destinations: .iOS,
            product: .unitTests,
            bundleId: "com.teamnative.gymup.tests",
            deploymentTargets: .iOS("17.0"),
            infoPlist: .default,
            sources: ["GYMUP/Tests/**"],
            dependencies: [.target(name: "GYMUP")]
        ),
        .target(
            name: "GYMUPUITests",
            destinations: .iOS,
            product: .uiTests,
            bundleId: "com.teamnative.gymup.uitests",
            deploymentTargets: .iOS("17.0"),
            infoPlist: .default,
            sources: ["GYMUP/UITests/**"],
            dependencies: [.target(name: "GYMUP")]
        ),
    ],
    schemes: [
        .scheme(
            name: "GYMUP",
            buildAction: .buildAction(targets: ["GYMUP"]),
            testAction: .targets([.testableTarget(target: "GYMUPTests"), .testableTarget(target: "GYMUPUITests")]),
            // Xcode에서 실행하면 개발용 토큰 대신 Release와 같은 계정 로그인을 쓴다(로그아웃·회원 탈퇴 메뉴 포함).
            // 개발용 토큰으로 돌리려면 Edit Scheme > Run > Arguments에서 체크를 끈다.
            runAction: .runAction(
                executable: .target("GYMUP"),
                arguments: .arguments(launchArguments: [.launchArgument(name: "--account-auth", isEnabled: true)])
            )
        ),
    ]
)
