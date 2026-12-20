
// Added by the build: old plugins (Agora) compile with an old Android SDK, lift them to SDK 36
subprojects {
    val liftSdk: Project.() -> Unit = {
        val ext = extensions.findByName("android")
        if (ext != null && plugins.hasPlugin("com.android.library")) {
            try {
                val cur = ext.javaClass.getMethod("getCompileSdkVersion").invoke(ext)?.toString() ?: ""
                val n = cur.filter { it.isDigit() }.toIntOrNull() ?: 0
                // only lift old plugins; never lower a newer one
                if (n in 1..35) ext.javaClass.getMethod("compileSdkVersion", Int::class.javaPrimitiveType).invoke(ext, 36)
            } catch (e: Exception) {
                println("liftSdk skipped for " + name + ": " + e)
            }
        }
    }
    if (state.executed) liftSdk() else afterEvaluate { liftSdk() }
}
