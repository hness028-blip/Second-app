
// AFFI Ludo: the code libraries are packed inside the APK (smaller download)
android {
    packaging {
        jniLibs {
            useLegacyPackaging = true
            excludes += setOf("**/libagora_spatial_audio_extension.so")
        }
    }
}
