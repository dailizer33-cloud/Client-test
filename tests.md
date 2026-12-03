# TestEZ integration specs

Specs อยู่ในตำแหน่งต่อไปนี้:

- `src/ServerScriptService/Tests/WeaponServer.spec.lua`
- `src/StarterPlayerScripts/Tests/ClientFireRequest.spec.lua`

ไฟล์เหล่านี้เป็น ModuleScript-style TestEZ specs และไม่ควรถูก `require` โดย gameplay scripts โดยตรง ให้ใช้ TestEZ server runner และ client runner แยกกัน

## Server runner

รันใน Studio server context หลังจาก `WeaponServer.server.lua` และ `DefenseTestHarness.server.lua` เริ่มทำงานแล้ว เพื่อทดสอบ:

- `ProcessServerShot` มีอยู่และเป็น `BindableFunction`
- `DefenseTestCommand` มีอยู่และเป็น `BindableEvent` ฝั่ง Server
- `FireRequest` และ `ShotConfirmed` เป็น `RemoteEvent`
- non-Player caller ถูกปฏิเสธ
- ไม่มี `DefenseTestCommand` ถูก expose เป็น RemoteEvent ให้ Client
- payload ภายในหายไปหรือมี source ที่ไม่อยู่ใน allowlist
- `shotId` ว่างหรือยาวเกิน 80 ตัวอักษร
- direction เป็น zero vector หรือมีค่ามากผิดปกติ

Server spec ใช้ Player ที่มีอยู่ใน test session เพื่อเรียก `ProcessServerShot` แต่ edge cases เหล่านี้ถูกตรวจให้จบก่อน character, cooldown, muzzle, raycast และ damage path จึงไม่ทำความเสียหายแก่ตัวละครหรือ dummy

## Client runner

รันใน client context ที่เชื่อมต่อกับ TestEZ server runner เพื่อทดสอบว่า Client ส่ง `FireRequest` ที่มี zero direction แล้วได้รับ `ShotConfirmed` rejection เป็น `invalid_vector` โดยไม่เกิด damage หรือ valid shot

Server ไม่สามารถเรียก `FireRequest:FireServer()` แทน Client ได้ ดังนั้น client spec ต้องรันใน client context จริง

> ข้อควรระวัง: TestEZ runner ต้องถูกติดตั้ง/แมปเข้ากับ place แยกจาก gameplay code และไม่ควรใช้ test spec เป็น LocalScript/Script ที่รันอัตโนมัติใน production.

## Client Controls menu (Studio manual checklist)

โปรเจกต์นี้ไม่มี Roblox runtime ใน sandbox จึงรัน TestEZ หรือทดสอบ UI จริงจากที่นี่ไม่ได้ กรุณาทดสอบใน Studio ดังนี้:

1. **เปิด/ปิดเมนู**
   - กด `M` หรือปุ่ม “เมนู (M)” มุมขวาล่าง → เมนูปรากฏ/หาย
   - ปุ่ม ✕ ใน header ปิดเมนูได้

2. **สลับหน้า**
   - Dashboard / Controls / Debug เปลี่ยนเนื้อหาได้
   - เนื้อหาเลื่อนได้บนหน้าจอเล็ก (ScrollingFrame)

3. **สถานะอาวุธ (Dashboard)**
   - ไม่ถือ Tool → แสดง “ไม่มี Tool ติดตัว”
   - ถือ Tool ชื่อ `Blaster` หรือ `Rifle` → แสดง damage / cooldown / range ตาม `WeaponServer`
   - ถือ Tool ชื่ออื่น → แจ้งว่าไม่อยู่ในรายการ Server

4. **สิทธิ์ Debug**
   - ตั้ง `ADMIN_USER_IDS` ใน `DebugHitbox.server.lua` เป็น UserId จริงของผู้ทดสอบ
   - ผู้ใช้ทั่วไปกด Debug → สถานะ “กำลังตรวจสอบ...” แล้วกลับเป็นปิด (หรือหมดเวลา) โดยไม่แสดงเปิดสำเร็จ
   - Admin กด Debug → ได้รับ snapshot และสถานะเปิด พร้อมจำนวน hitboxes
   - ปิด Debug แล้ว visualizer ถูกเคลียร์

5. **ไม่มีการอ้างสิทธิ์เอง**
   - Client ไม่ตั้ง `enabled = true` ก่อนได้รับ `DebugHitboxSnapshot`
   - ปุ่มถูก disable ระหว่าง pending เพื่อป้องกันการกดซ้ำ

6. **Cleanup**
   - ทำลาย LocalScript / ออกจากเกม → ไม่ค้าง connection หรือ ScreenGui
