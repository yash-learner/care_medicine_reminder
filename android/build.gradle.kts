plugins {
    id("com.android.application") version "8.7.3" apply false
    // Hotwire Native 1.3.1 ships Kotlin 2.3 metadata. The 2.0.x compiler
    // cannot read it and crashes with "source must not be null" / metadata 2.3.0.
    id("org.jetbrains.kotlin.android") version "2.3.0" apply false
    id("org.jetbrains.kotlin.plugin.serialization") version "2.3.0" apply false
}
