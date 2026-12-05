import SwiftUI
import UIKit

extension WorkoutPhotoFlowView {
    /// 스탬프를 얹은 최종 포스터를 이미지로 만든다. 저장과 공유가 같이 쓴다.
    func renderPoster() -> UIImage? {
        guard let selectedImage else {
            selectionError = "사진을 먼저 선택해 주세요."
            step = .intro
            return nil
        }

        let posterModel = stamp.posterModel(editor: editor)
        let poster = WorkoutPhotoPosterView(
            image: selectedImage,
            data: data,
            model: posterModel
        )
        .frame(width: 393, height: 504)

        let renderer = ImageRenderer(content: poster)
        renderer.scale = 3

        guard let renderedImage = renderer.uiImage else {
            selectionError = "운동 사진을 준비하지 못했어요. 다시 시도해 주세요."
            return nil
        }
        return renderedImage
    }
}
