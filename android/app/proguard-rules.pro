# AdMob이 내부에서 쓰는 WorkManager의 Room 데이터베이스 구현 클래스를 R8이 지우면
# 앱 시작 때 "Failed to create an instance of androidx.work.impl.WorkDatabase"로 꺼짐
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
