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


## Delta Android Tablet Touch Panel V2

ไฟล์เสริมสำหรับทดสอบ UI ผ่าน Delta:
`delta/ClientTest_Delta_TouchPanel_V2.lua`

### วิธีใช้
1. เปิด Client-test demo ใน Roblox และรอให้ตัวละครเกิด
2. ถือ Tool ที่รองรับระบบยิงของโปรเจกต์
3. รันไฟล์ V2 ผ่าน Delta
4. ใช้ปุ่ม FIRE เพื่อเรียก `Tool:Activate()` ซึ่งส่งต่อไปยังระบบ ClientWeapon/BulletClient เดิม
5. ใช้ LOCK เพื่อป้องกันการลากหน้าต่าง, ปุ่มย่อเพื่อเปิด Floating OPEN, และ STOP ALL เพื่อปิด UI พร้อมตัด Connection ที่ UI สร้างไว้

### ขอบเขต
- ไฟล์นี้เป็น UI ฝั่ง Client สำหรับเกมทดสอบที่ผู้พัฒนาเป็นเจ้าของ ไม่ได้เพิ่ม RemoteEvent หรือยิง Remote โดยตรง
- ไม่แก้ `BulletClient.lua` หรือ `WeaponServer.server.lua`
- RELOAD จะทำงานเฉพาะเมื่อ Tool มี `BindableEvent` ชื่อ `Reload`; โปรเจกต์ตัวอย่างปัจจุบันยังไม่มีระบบ Reload จึงอาจแสดงว่าไม่รองรับ
- Crosshair เป็นเพียงตัวช่วยเล็งกลางจอ ไม่มี Aim Assist หรือการเล็งอัตโนมัติ
- STOP ALL หยุดและล้างเฉพาะ Touch Panel V2 ไม่ได้ปิดระบบเกมหรือ Script อื่น
- การตรวจสอบใน repository ไม่สามารถแทนการทดสอบจริงบนอุปกรณ์ Android/Delta ได้


## Delta Android Touch Panel V3 — Independent Floating Windows

ไฟล์ทดลอง: `delta/ClientTest_Delta_TouchPanel_V3.lua`

Raw Execute URL:
`https://raw.githubusercontent.com/dailizer33-cloud/Client-test/feature/delta-touch-panel-v3-independent/delta/ClientTest_Delta_TouchPanel_V3.lua`

V3 แยก FIRE, RELOAD, CROSSHAIR, SIZE −, SIZE + และ STOP ALL เป็นหน้าต่างลอยคนละชิ้น แต่ละหน้าต่างมีแถบลาก, LOCK และ HIDE ของตัวเอง สามารถเปิดรายการ RESTORE WINDOWS เพื่อเรียกหน้าต่างที่ซ่อนกลับมาโดยไม่ย้ายหน้าต่างอื่น

FIRE ใช้ Tool:Activate() เท่านั้น ส่วน RELOAD จะทำงานเมื่อ Tool มี BindableEvent ชื่อ Reload เท่านั้น Crosshair เป็นเส้นบอกตำแหน่งกลางจอ ไม่ใช่ Aim Assist

STOP ALL หยุดเฉพาะ V3, ตัด Connections และลบ UI ที่ V3 สร้างไว้ ไม่แตะระบบอาวุธหรือ Script อื่น V2 ยังคงอยู่ใน branch เดิม และไม่มีการแก้ main

ต้องทดสอบการลาก/ล็อก/ซ่อน/เรียกคืนแต่ละหน้าต่างและ STOP ALL บน Delta Android Tablet ก่อนนำไปใช้งานเป็นเวอร์ชันหลัก


## Delta Android Touch Panel V3.1 — Touch-only Responsive Tablet

ไฟล์ทดลอง: `delta/ClientTest_Delta_TouchPanel_V3_1.lua`

Raw Execute URL:
`https://raw.githubusercontent.com/dailizer33-cloud/Client-test/feature/delta-touch-panel-v3-1-tablet-touch/delta/ClientTest_Delta_TouchPanel_V3_1.lua`

V3.1 แยกจาก branch V3 โดยไม่แก้ V2 หรือ V3 เดิม เพิ่มการตรวจว่าอุปกรณ์ต้องรองรับ Touch, ใช้ Touch-only สำหรับลากหน้าต่าง (ไม่รองรับเมาส์/คีย์บอร์ด), ใช้ TouchMoved/TouchEnded จับนิ้วเดียวกัน และ clamp ตำแหน่งหน้าต่างเมื่อ Viewport เปลี่ยนหรือ CurrentCamera ถูกแทนที่ มีการจัดวางสองคอลัมน์เมื่อเริ่มต้นในแนวนอน

ระบบ FIRE/RELOAD/CROSSHAIR และ STOP ALL ยังคงพฤติกรรมเดิมจาก V3 การตรวจสอบ Source ไม่ใช่การทดสอบ runtime; ต้องทดสอบบน Delta Android Tablet โดยเฉพาะการหมุนจอและการลากหลายหน้าต่าง


## V4 Team Display UI — Button Style Preview

ไฟล์ทดลอง: `delta/ClientTest_Delta_TouchPanel_V4_TeamDisplay_UI.lua`

Raw Execute URL:
`https://raw.githubusercontent.com/dailizer33-cloud/Client-test/feature/delta-touch-panel-v4-team-display-ui/delta/ClientTest_Delta_TouchPanel_V4_TeamDisplay_UI.lua`

เพิ่มหน้าต่าง TEAM DISPLAY พร้อมปุ่มขนาดใหญ่ทรงเกม (มุมโค้ง, ขอบสี, ไล่เฉด, ตัวอักษรขาวขอบดำ) และแยกสีชัดเจน: TEAM 1 สีเขียวนีออน, TEAM 2 สีส้ม, TARGET NAME สีเหลือง ปุ่มมีสถานะ ON/OFF, รองรับ Touch, มี LOCK/HIDE และเรียกคืนผ่าน WINDOWS

ข้อจำกัดรุ่นนี้: เป็นการทำ UI และทดสอบสถานะปุ่มเท่านั้น ยังไม่ได้เชื่อมการแสดง Aura หรือ NameTag เข้ากับผู้เล่นจริง เนื่องจากต้องยืนยันการจับคู่ทีมในเกมก่อน
