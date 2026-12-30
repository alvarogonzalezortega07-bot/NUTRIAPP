# ML Kit (reconocimiento de texto): NUTRIAPP solo usa el modelo latino; los
# de otros alfabetos no se incluyen y R8 no debe exigirlos.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Firebase Auth / Google Sign-In: si R8 llegara a activarse, no recortar
# las clases del SDK ni los modelos de autenticación.
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**
-dontwarn com.google.android.gms.auth.**

# QA-21 + RA3-QA (R8 activo): conservar nombres y miembros del código
# propio referenciado desde manifiesto/Flutter (canales, receptores,
# servicios) y el runtime de IA local, que usa JNI/reflexión. El
# mapping de R8 se sube como artefacto en CI (preparado en la carpeta
# de workflows RA3) para poder desofuscar trazas de producción.
-keep class es.nutriapp.nutriapp.** { *; }
-printmapping mapping.txt
-keep class com.google.ai.edge.litertlm.** { *; }
-keep class com.google.mlkit.** { *; }
-dontwarn com.google.ai.edge.litertlm.**
-keepattributes Signature,Exceptions,InnerClasses,EnclosingMethod
