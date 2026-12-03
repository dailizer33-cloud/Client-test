# Standalone — รันบน Roblox โดยตรง

แยกระบบเมนู Client Controls ให้อยู่ไฟล์เดียว ไม่บังคับ Rojo หรือโฟลเดอร์ `ClientModules`

## ไฟล์

| ไฟล์ | หน้าที่ |
|------|--------|
| `ClientControlMenu.standalone.lua` | LocalScript ครบในตัว (Maid ฝังในไฟล์, soft-bind Remote) |

## วิธีรันใน Studio (แนะนำ)

1. เปิด place ว่างหรือ place ของโปรเจกต์
2. สร้าง **LocalScript** ใน `StarterPlayer > StarterPlayerScripts`
3. วางเนื้อหาจาก `ClientControlMenu.standalone.lua`
4. กด **Play** (หรือ Play Solo)
5. กด **M** หรือปุ่มมุมขวาล่างเพื่อเปิดเมนู

## วิธีรันแบบ loadstring (ทดสอบเร็ว)

ใน Command Bar ฝั่ง Client หรือ LocalScript ชั่วคราว:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/dailizer33-cloud/Client-test/main/standalone/ClientControlMenu.standalone.lua"))()
```

> ใช้ได้เมื่อ place อนุญาต HttpService และเป็นบริบท Client ที่มี `LocalPlayer`

## สิ่งที่ได้ทันที (ไม่ต้องมี Server)

- เมนู Dashboard / Controls / Debug
- เปิด–ปิดด้วย `M`
- แสดงชื่อ Tool ที่ถืออยู่ และค่า Blaster/Rifle ถ้าตรงรายการ
- เลื่อนเนื้อหาบนมือถือได้

## สิ่งที่ต้องการ Server เพิ่ม (ถ้าจะใช้ Hitbox Debug จริง)

1. วาง `src/ServerScriptService/DebugHitbox.server.lua` (หรือให้ Rojo sync)
2. ตั้ง `ADMIN_USER_IDS` เป็น UserId ของคุณ
3. มี `ReplicatedStorage.Remotes.DebugHitboxRequest` และ `DebugHitboxSnapshot` (สคริปต์ Server สร้างให้)
4. (ทางเลือก) วาง `HitboxDebugVisualizer` ใน `ReplicatedStorage.ClientModules` เพื่อวาด hitbox

ถ้าไม่มี Remote เมนูยังเปิดได้ แต่ปุ่ม Debug จะแสดงว่า Remote ไม่พร้อม

## ความต่างจากเวอร์ชัน Rojo เต็ม

| | `src/.../HitboxDebugController.client.lua` | `standalone/...` |
|--|--------------------------------------------|------------------|
| ต้องการ Maid / Visualizer module | ใช่ (`WaitForChild`) | ไม่บังคับ |
| ต้องการ Debug Remote ตอนเริ่ม | ใช่ (บล็อกถ้าไม่มี) | ไม่บล็อก |
| เหมาะกับ | โปรเจกต์เต็ม + Rojo | วาง Studio / loadstring ทดสอบ UI |

## หมายเหตุ

- ระบบยิงอาวุธ (`ClientWeapon` + `WeaponServer`) ยังอยู่ฝั่ง `src/` ตามเดิม ไม่ได้รวมใน standalone
- Standalone เป็นชั้นทดสอบ UI และสถานะอาวุธเท่านั้น ไม่แทนที่ pipeline หลัก
