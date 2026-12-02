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
