# ของในบ้าน (Expiry Keeper)

แอปแจ้งเตือนวันหมดอายุของสด ยา และเครื่องสำอาง ทำงานออฟไลน์ได้ และแชร์สต็อกกับคนในบ้านได้ผ่าน Firebase (ไม่บังคับ)

## รัน
    flutter pub get
    flutter test          # ทดสอบตัวอ่านวันที่ OCR
    flutter run

## iOS (ทำเพิ่มใน Xcode)
1. ใน ios/Podfile ตั้ง `platform :ios, '15.5'` (ML Kit ต้องใช้)
2. File > New > Target > Widget Extension ชื่อ ExpiryWidget แล้วแทนที่โค้ดด้วย ios_widget_extension/ExpiryWidget.swift
3. เปิด App Group `group.com.example.expirykeeper` ทั้ง Runner และ ExpiryWidget

## Firebase (เฉพาะถ้าจะใช้แชร์สต็อก)
    dart pub global activate flutterfire_cli
    flutterfire configure
จากนั้นเปิด Authentication > Anonymous และ Firestore แล้วใส่ Rules:

    rules_version = '2';
    service cloud.firestore {
      match /databases/{db}/documents {
        match /households/{code}/{document=**} {
          allow read, write: if request.auth != null;
        }
      }
    }

ถ้ายังไม่ตั้งค่า Firebase แอปยังใช้งานแบบออฟไลน์ได้ตามปกติ
