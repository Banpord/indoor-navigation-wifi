plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.myprojiect"
    
    // 🔥 แก้จุดที่ 1: บังคับใช้ SDK 34 (แทน flutter.compileSdkVersion)
    compileSdk = 36

    // บรรทัดนี้ใส่ไว้เหมือนเดิม (ถ้าเครื่องคุณมี NDK เวอร์ชันนี้)
    // ถ้ายัง Error เรื่อง NDK ให้ลองลบบรรทัดนี้ออก หรือเปลี่ยนเป็นเวอร์ชันที่เครื่องมี
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_1_8
        targetCompatibility = JavaVersion.VERSION_1_8
    }

    kotlinOptions {
        jvmTarget = "1.8"
    }

    defaultConfig {
        applicationId = "com.example.myprojiect"
        
        // 🔥 แก้จุดที่ 2: บังคับ MinSDK เป็น 21 (wifi_scan ต้องการอย่างต่ำ 21)
        minSdk = flutter.minSdkVersion 
        
        // 🔥 แก้จุดที่ 3: บังคับ Target SDK เป็น 34
        targetSdk = 35
        
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
