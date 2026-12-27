// stashcc — client Kotlin untuk stash.cc.cd / Kotlin client for stash.cc.cd.
// Kotlin/JVM, group cc.stash, nama stashcc, versi 1.0.0, lisensi MIT.
// Kotlin/JVM, group cc.stash, name stashcc, version 1.0.0, MIT license.

plugins {
    kotlin("jvm") version "2.0.21"
}

group = "cc.stash"
version = "1.0.0"
description = "Kotlin client for stash.cc.cd (java.net.http only, no external dependencies)"

repositories {
    mavenCentral()
}

// Tanpa dependency eksternal: hanya java.net.http dari JDK.
// No external dependencies: java.net.http from the JDK only.
dependencies {
}

kotlin {
    jvmToolchain(17)
}

tasks.jar {
    archiveBaseName.set("stashcc")
    manifest {
        attributes(
            "Implementation-Title" to "stashcc",
            "Implementation-Version" to project.version,
            "Implementation-Vendor" to "elkhaff"
        )
    }
}
