# All remote DTOs and domain models that cross the wire or get persisted by Room
# need to keep field names.
-keep,allowobfuscation,allowshrinking class io.github.kaulith.helpdeskanalytics.data.remote.dto.** { *; }
-keep,allowobfuscation,allowshrinking class io.github.kaulith.helpdeskanalytics.data.local.database.entities.** { *; }
-keep,allowobfuscation,allowshrinking class io.github.kaulith.helpdeskanalytics.domain.model.** { *; }

# Ktor references JVM management classes Android does not ship.
-dontwarn java.lang.management.ManagementFactory
-dontwarn java.lang.management.RuntimeMXBean

# OkHttp
-dontwarn okhttp3.internal.platform.**
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**

-keepclassmembers enum * { *; }

# Room
-keep class androidx.room.RoomDatabase
-keep class * extends androidx.room.RoomDatabase
-dontwarn androidx.room.paging.**

# Koin
-keep class org.koin.** { *; }
-keepclassmembers class * {
    public <init>(...);
}

# Compose runtime keeps itself; nothing extra needed.

# Coil
-dontwarn coil.**

# Firebase already ships consumer rules.

# Strip debug logging from release builds; Log.e survives for crash diagnosis.
-assumenosideeffects class android.util.Log {
    public static int v(...);
    public static int d(...);
    public static int i(...);
}
