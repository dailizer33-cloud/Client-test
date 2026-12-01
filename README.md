# Client-side Prediction Roblox Demo

ตัวอย่างโครงสร้างระบบกระสุนสำหรับเกม Roblox ที่ผู้พัฒนาเป็นเจ้าของเอง โดยแยกหน้าที่ดังนี้:

- Client แสดง tracer, muzzle flash และเสียงทันทีเพื่อความรู้สึกลื่นไหล
- Server ตรวจสอบอาวุธ, cooldown, origin, direction และทำ Raycast เอง
- `shotId` ใช้จับคู่ prediction กับผลยืนยันจาก Server
- `Maid` จัดการ Connection และ cleanup ของ Client

## โครงสร้าง

```text
src/
├── ReplicatedStorage/
│   ├── ClientModules/
│   │   ├── Maid.lua
│   │   └── BulletClient.lua
│   ├── Remotes/
│   │   ├── FireRequest (RemoteEvent)
│   │   └── ShotConfirmed (RemoteEvent)
│   └── Effects/
│       └── BulletTracer (BasePart)
├── StarterPlayerScripts/
│   └── ClientWeapon.client.lua
└── ServerScriptService/
    └── WeaponServer.server.lua
```

## การติดตั้ง

1. สร้าง `RemoteEvent` ชื่อ `FireRequest` และ `ShotConfirmed` ใน `ReplicatedStorage.Remotes`
2. สร้าง `BasePart` ชื่อ `BulletTracer` ใน `ReplicatedStorage.Effects` และตั้ง `Anchored`, `CanCollide`, `CanTouch`, `CanQuery` เป็น `false`
3. ใส่ `Muzzle` (Attachment) หรือ `Handle` (BasePart) ใน Tool ของอาวุธ
4. แก้ชื่ออาวุธและค่า damage/range/cooldown ใน `WeaponServer.server.lua`
5. วางไฟล์ตาม hierarchy ในโฟลเดอร์ `src`

## Security boundary

Client ส่งเพียง `shotId`, `origin` และ `direction` เพื่อสื่อเจตนาการยิงเท่านั้น Server จะไม่เชื่อ `damage`, `target`, `hitPosition` หรือชื่ออาวุธจาก Client และเป็นผู้คำนวณผลการชนกับความเสียหายทั้งหมด

ระบบนี้เป็นตัวอย่างสำหรับเกมของผู้พัฒนาเอง ไม่ใช่สคริปต์ Executor หรือระบบดัก Remote ของเกมอื่น
