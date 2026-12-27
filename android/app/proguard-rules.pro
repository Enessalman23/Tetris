# Google's ad SDK pulls in WorkManager, whose Room database is created by
# reflection; without this R8 drops the constructor and the app crashes on start.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
