# Flutter 엔진과 플러그인은 리플렉션으로 불리는 자리가 있어 축소 대상에서 뺀다.
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Firebase/GMS는 자체 consumer 규칙을 들고 오지만, 모델 클래스가 리플렉션으로
# 직렬화되는 경로가 있어 경고만 눌러 둔다.
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**

# Flutter의 deferred components 코드가 Play Core를 참조하는데, 그 라이브러리는
# 이 앱의 클래스패스에 없다(지연 컴포넌트를 쓰지 않는다). R8이 요구하는
# 규칙이라 그대로 넣는다 — build/app/outputs/mapping/release/missing_rules.txt
# 가 생성해 준 목록이다.
-dontwarn com.google.android.play.core.splitcompat.SplitCompatApplication
-dontwarn com.google.android.play.core.splitinstall.SplitInstallException
-dontwarn com.google.android.play.core.splitinstall.SplitInstallManager
-dontwarn com.google.android.play.core.splitinstall.SplitInstallManagerFactory
-dontwarn com.google.android.play.core.splitinstall.SplitInstallRequest$Builder
-dontwarn com.google.android.play.core.splitinstall.SplitInstallRequest
-dontwarn com.google.android.play.core.splitinstall.SplitInstallSessionState
-dontwarn com.google.android.play.core.splitinstall.SplitInstallStateUpdatedListener
-dontwarn com.google.android.play.core.tasks.OnFailureListener
-dontwarn com.google.android.play.core.tasks.OnSuccessListener
-dontwarn com.google.android.play.core.tasks.Task
