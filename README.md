# Client-side Prediction Roblox Demo

ตัวอย่างระบบ Roblox สำหรับเกมที่ผู้พัฒนาเป็นเจ้าของเอง โดยรวม Client-side Prediction, Server-authoritative weapon validation และ Hitbox Debug visualization

## ระบบหลัก

- Client แสดง tracer, muzzle flash และเสียงทันทีเพื่อความรู้สึกลื่นไหล
- Server ตรวจสอบอาวุธ, cooldown, origin, direction และทำ Raycast เอง
- `shotId` ใช้จับคู่ prediction กับผลยืนยันจาก Server
- `Maid` จัดการ Connection และ cleanup ของ Client
- Hitbox Debug แสดง Box, Sphere และ Capsule จาก snapshot ที่ Server ส่งเท่านั้น
- ปุ่ม Hitbox Debug ใช้ได้เฉพาะผู้ดูแลที่กำหนดใน ServerScript

## โครงสร้าง

```text
src/
├── ReplicatedStorage/
│   ├── ClientModules/
│   │   ├── Maid.lua
│   │   ├── BulletClient.lua
│   │   └── HitboxDebugVisualizer.lua
│   ├── Remotes/
│   └── Effects/
├── StarterPlayerScripts/
│   ├── ClientWeapon.client.lua
│   └── HitboxDebugController.client.lua
└── ServerScriptService/
    ├── WeaponServer.server.lua
    └── DebugHitbox.server.lua
```

## การติดตั้ง

1. สร้าง `RemoteEvent` ชื่อ `FireRequest` และ `ShotConfirmed` ใน `ReplicatedStorage.Remotes` สำหรับระบบอาวุธ
2. `DebugHitbox.server.lua` จะสร้าง `DebugHitboxRequest` และ `DebugHitboxSnapshot` ให้อัตโนมัติ
3. สร้าง `BasePart` ชื่อ `BulletTracer` ใน `ReplicatedStorage.Effects` และตั้ง `Anchored`, `CanCollide`, `CanTouch`, `CanQuery` เป็น `false`
4. ใส่ `Muzzle` (Attachment) หรือ `Handle` (BasePart) ใน Tool ของอาวุธ
5. เปลี่ยน `ADMIN_USER_IDS` ใน `DebugHitbox.server.lua` เป็น UserId ของผู้พัฒนา/ผู้ทดสอบ
6. สร้าง Folder ชื่อ `ServerHitboxes` ใน `Workspace` แล้วใส่ BasePart ที่ต้องการตรวจสอบ
7. ตั้ง Attributes ให้แต่ละ BasePart ได้ดังนี้:
   - `DebugShape`: `Box`, `Sphere` หรือ `Capsule`
   - `HitboxId`: string ที่ไม่ซ้ำกัน (ถ้าไม่ตั้ง ระบบจะสร้าง id ตามลำดับ)
   - `Radius`: number สำหรับ Sphere/Capsule (ถ้าไม่ตั้งจะใช้ขนาดของ Part)
   - `Height`: number สำหรับ Capsule (ต้องไม่น้อยกว่า `Radius * 2`)
8. วางไฟล์ตาม hierarchy ในโฟลเดอร์ `src`

## ตัวอย่าง Hitbox Attributes

```text
Workspace
└── ServerHitboxes
    ├── HeadHitbox
    │   ├── DebugShape = "Sphere"
    │   ├── HitboxId = "enemy_head"
    │   └── Radius = 1.2
    └── BodyHitbox
        ├── DebugShape = "Capsule"
        ├── HitboxId = "enemy_body"
        ├── Radius = 1.5
        └── Height = 6
```

## Security boundary

Client ส่งเพียงคำขอเปิด/ปิด debug และทำหน้าที่แสดงผล Server ตรวจสิทธิ์ผู้ดูแลและเป็นผู้สร้าง snapshot ของตำแหน่ง/รูปทรงเอง ระบบนี้ใช้เพื่อ debug visualization เท่านั้น ไม่เปลี่ยน hitbox จริงและไม่เพิ่มความได้เปรียบในการเล่น

Client ของระบบอาวุธส่งเพียง `shotId`, `origin` และ `direction` ส่วน Server เป็นผู้คำนวณผลการชนและความเสียหายทั้งหมด
