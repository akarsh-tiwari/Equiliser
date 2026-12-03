# R8 Full-Mode Play Store Production Obfuscation Rules
-optimizationpasses 5
-repackageclasses 'o'
-allowaccessmodification
-overloadaggressively
-renamesourcefileattribute SourceFile
-keepattributes SourceFile,LineNumberTable,Signature,InnerClasses,EnclosingMethod,*Annotation*

# Strip verbose/debug/info logs from production DEX
-assumenosideeffects class android.util.Log {
    public static int v(...);
    public static int d(...);
    public static int i(...);
}

# Preserve Gson serialized models and enum constants across R8 full mode
-keep class com.equiliser.dsp.model.** { *; }
-keepclassmembers class com.equiliser.dsp.model.** {
    <init>(...);
    <fields>;
}
-keep enum com.equiliser.dsp.model.** { *; }
-keepnames class * implements java.io.Serializable

# Preserve Android entry points referenced by AndroidManifest.xml
-keep class com.equiliser.dsp.EquiliserApp { *; }
-keep class com.equiliser.dsp.MainActivity { *; }
-keep class com.equiliser.dsp.service.EquiliserDspService { *; }
-keep class com.equiliser.dsp.receiver.AudioSessionReceiver { *; }
