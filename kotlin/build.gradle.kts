// stashcc — client Kotlin untuk stash.cc.cd / Kotlin client for stash.cc.cd.
// Kotlin/JVM, group cc.stash, nama stashcc, versi 1.0.0, lisensi MIT.
// Kotlin/JVM, group cc.stash, name stashcc, version 1.0.0, MIT license.

plugins {
    kotlin("jvm") version "2.0.21"
    `maven-publish`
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

// Publish ke GitHub Packages sebagai cc.stash:stashcc-kotlin (beda artifact
// dari Java cc.stash:stashcc biar koordinat Maven tidak bentrok).
// Publishes to GitHub Packages as cc.stash:stashcc-kotlin (distinct artifact
// from Java's cc.stash:stashcc so Maven coordinates do not collide).
publishing {
    publications {
        create<MavenPublication>("maven") {
            groupId = "cc.stash"
            artifactId = "stashcc-kotlin"
            version = project.version.toString()
            from(components["java"])
            pom {
                name.set("stashcc-kotlin")
                description.set(project.description)
                url.set("https://github.com/elkhaff/stash-sdk/tree/main/kotlin")
                licenses {
                    license {
                        name.set("MIT License")
                        url.set("https://opensource.org/licenses/MIT")
                    }
                }
            }
        }
    }
    repositories {
        maven {
            name = "GitHubPackages"
            url = uri("https://maven.pkg.github.com/elkhaff/stash-sdk")
            credentials {
                username = System.getenv("GITHUB_ACTOR")
                password = System.getenv("GITHUB_TOKEN")
            }
        }
    }
}
