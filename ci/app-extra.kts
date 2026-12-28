
// Added by the build: drop unused Agora add-on libraries (smaller APK)
android {
    packaging {
        jniLibs {
            // packed inside the APK = smaller download (owner 28 Dec, like AFFI Ludo)
            useLegacyPackaging = true
            excludes += setOf(
                "**/libagora_segmentation_extension.so",
                "**/libagora_face_capture_extension.so",
                "**/libagora_face_detection_extension.so",
                "**/libagora_lip_sync_extension.so",
                "**/libagora_content_inspect_extension.so",
                "**/libagora_clear_vision_extension.so",
                "**/libagora_video_quality_analyzer_extension.so",
                "**/libagora_video_av1_encoder_extension.so",
                "**/libagora_video_av1_decoder_extension.so",
                "**/libagora_screen_capture_extension.so",
                "**/libagora_spatial_audio_extension.so"
            )
        }
    }
}
