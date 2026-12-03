# Client-side Prediction Roblox Demo

ตัวอย่างระบบ Roblox สำหรับเกมที่ผู้พัฒนาเป็นเจ้าของเอง โดยรวม Client-side Prediction, Server-authoritative weapon validation และ Hitbox Debug visualization

## ระบบหลัก

- Client แสดง tracer, muzzle flash และเสียงทันทีเพื่อความรู้สึกลื่นไหล
- Server ตรวจสอบอาวุธ, cooldown, origin, direction และทำ Raycast เอง
- `shotId` ใช้จับคู่ prediction กับผลยืนยันจาก Server
- `Maid` จัดการ Connection และ cleanup ของ Client
- Hitbox Debug แสดง Box, Sphere และ Capsule จาก snapshot ที่ Server ส่งเท่านั้น
- ปุ่ม Hitbox Debug ใช้ได้เฉพาะผู้ดูแลที่กำหนดใน ServerScript
- Server บันทึก collision log ที่ยืนยันแล้วลง DataStore แบบ batch เพื่อวิเคราะห์ย้อนหลัง
- Client ส่ง telemetry แบบจำกัดความถี่เพื่อช่วยวิเคราะห์ prediction และความผิดปกติ โดย Server เป็นผู้ validate และบันทึก

## เมนูควบคุม (Client Controls)

`HitboxDebugController.client.lua` สร้างเมนูโมเดิร์นที่เปิด/ปิดด้วยปุ่มมุมขวาล่างหรือคีย์ **M**

| หน้า | เนื้อหา |
|------|--------|
| **Dashboard** | สถานะอาวุธปัจจุบัน (ชื่อ Tool + ค่า damage/cooldown/range จากรายการที่ Server รู้จัก) และหมายเหตุความปลอดภัย |
| **Controls** | วิธีใช้งานเมนูและข้อจำกัด (ยังไม่มีหน้า Settings เพราะยังไม่มี API ฝั่ง Server) |
| **Debug** | ปุ่มเปิด/ปิด Hitbox Debug ที่รอ snapshot จาก Server ก่อนแสดงผลสำเร็จ — ไม่แสดงสถานะเปิดเองหาก Server ไม่ยืนยัน |

หลักการสำคัญ:

- ใช้เฉพาะ Remote และข้อมูลที่มีจริง (`DebugHitboxRequest` / `DebugHitboxSnapshot`, Tool บนตัวละคร, รายการอาวุธใน `WeaponServer`)
- ปุ่ม Debug เข้าสู่สถานะ “กำลังตรวจสอบ...” จนได้รับ snapshot หรือหมดเวลา (3 วินาที) จึงไม่ปล่อยให้ผู้ใช้กดซ้ำและไม่อ้างสิทธิ์ Admin เอง
- เนื้อหาเลื่อนได้บนมือถือผ่าน `ScrollingFrame`
- Connection lifecycle จัดการด้วย `Maid` และตัดเมื่อ Script ถูกทำลาย

อาวุธที่รองรับการแสดงสถานะ (อ่านอย่างเดียว): `Blaster`, `Rifle` — หากถือ Tool อื่นจะแจ้งว่าไม่อยู่ในรายการ Server

## โครงสร้าง

```text
src/
├── ReplicatedStorage/
│   ├── ClientModules/
│   │   ├── Maid.lua
│   │   ├── BulletClient.lua
│   │   ├── HitboxDebugVisualizer.lua
│   │   └── ClientProtectionTelemetry.lua
│   ├── Remotes/
│   └── Effects/
├── StarterPlayerScripts/
│   ├── ClientWeapon.client.lua
│   └── HitboxDebugController.client.lua
└── ServerScriptService/
    ├── WeaponServer.server.lua
    ├── DebugHitbox.server.lua
    ├── HitboxCollisionLogger.lua
    └── ClientProtectionReceiver.server.lua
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
9. เปิด **Game Settings > Security > Enable Studio Access to API Services** เฉพาะใน place สำหรับทดสอบ DataStore และตรวจว่าประสบการณ์ที่เผยแพร่แล้วมี DataStore policy ที่เหมาะสม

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

## Collision Log DataStore

`HitboxCollisionLogger.lua` จะถูกเรียกจาก `WeaponServer.server.lua` เฉพาะหลัง Server ยืนยันว่า Raycast ชน Humanoid ที่ถูกต้องแล้ว โดยจะเก็บข้อมูลแบบ compact เช่น:

```lua
{
    eventId = "shot-id",
    timestamp = 1733145600,
    shooterUserId = 123,
    targetUserId = 456,
    targetModel = "Enemy",
    weapon = "Rifle",
    hitboxId = "enemy_head",
    shape = "Sphere",
    hitPart = "Head",
    position = {x = 0, y = 5, z = 0},
    distance = 120.5,
    damage = 35,
}
```

การบันทึกใช้ DataStore ชื่อ `HitboxCollisionLogs_v1` และแบ่ง key ตามชั่วโมง UTC เช่น `utc_2026120208` แต่ละ flush จะรวมได้สูงสุด 25 รายการ และเก็บไม่เกิน 1,000 รายการต่อ bucket เพื่อจำกัดขนาดข้อมูลและลด DataStore throttling

ข้อควรทราบ:

- การบันทึกเป็นแบบ **at-least-once** หากคำขอ DataStore ล้มเหลวอาจมีการ retry และต้อง deduplicate ด้วย `eventId` ตอนวิเคราะห์
- DataStore ไม่เหมาะกับ analytics ปริมาณสูงมาก หากเกมมี collision จำนวนมากควรส่งไป backend/analytics service แยกต่างหาก
- Log มาจาก Server เท่านั้น Client ไม่สามารถสร้างหรือแก้ผล collision ได้
- ระบบ flush ทุก 15 วินาทีและพยายาม flush เพิ่มตอนเซิร์ฟเวอร์ปิด โดยมีเวลาสูงสุด 8 วินาที

## Client Protection Telemetry

Client ไม่สามารถเขียน DataStore โดยตรงและไม่ควรถูกใช้เป็นหลักฐานลงโทษผู้เล่น เพราะ Client สามารถถูกแก้ไขได้ ระบบ `ClientProtectionTelemetry.lua` จึงทำหน้าที่เก็บสัญญาณเชิงวินิจฉัยที่ไม่อ่อนไหว เช่น:

- `prediction_timeout`
- `prediction_rejected`
- `server_payload_invalid`
- `local_validation_failed`
- `client_cleanup`

ข้อมูลถูกจำกัดคิวและความถี่ที่ Client ก่อนส่งผ่าน `ClientProtectionEvent` จากนั้น `ClientProtectionReceiver.server.lua` จะตรวจชนิด event, จำกัดความถี่ซ้ำฝั่ง Server, ตัดข้อความให้สั้น และส่งเข้า `HitboxCollisionLogger` ด้วย `source = "client_telemetry"`

Telemetry นี้ใช้เพื่อดูแนวโน้ม เช่น prediction ถูกปฏิเสธบ่อยผิดปกติ, payload ที่ไม่ตรง schema หรือ lifecycle ที่ cleanup ไม่ครบ ไม่ควรใช้ event จาก Client เพียงอย่างเดียวเพื่อ kick, ban หรือสรุปว่าเป็นการโกง ต้องใช้หลักฐานจาก Server-authoritative validation ประกอบเสมอ

## แนวทางต่อยอด

- เพิ่มหน้า Settings เมื่อมี Remote/API ฝั่ง Server สำหรับตั้งค่าอาวุธจริง
- แสดงสถานะกระสุน/cooldown แบบ realtime หาก Server ส่งข้อมูลสถานะอาวุธเพิ่ม
- ปรับธีม/สีให้เข้ากับเกมจริงเมื่อมี design tokens


## Delta Android Tablet UI/Aura V4.3–V9

Standalone LocalScripts for testing the touch interface on Delta Android tablets. These files are kept under `delta/` and do not modify the server-authoritative weapon or hitbox systems under `src/`.

| Version | File | Scope |
|---|---|---|
| V4.3 | `delta/ClientTest_Delta_TouchPanel_V4_3_Global_Aura_Clean_NameTags.lua` | Team Aura Highlight, clean overhead NameTags, team-change/player lifecycle cleanup |
| V5 | `delta/ClientTest_WAR_MODE_V5_Hitbox_UI.lua` | War Mode touch panel and Hitbox UI controls |
| V6 | `delta/ClientTest_WAR_MODE_V6_Tactical_HUD.lua` | Tactical HUD layout and status presentation |
| V7 | `delta/ClientTest_WAR_MODE_V7_HOLD_SCREEN.lua` | Hold Screen touch interaction and camera control |
| V8 | `delta/ClientTest_WAR_MODE_V8_RESPONSIVE_TABLET.lua` | Responsive tablet layout for portrait and landscape |
| V9.1 | `delta/ClientTest_WAR_MODE_V9_RESIZABLE_LAYOUT.lua` | V9 layout plus Team/TeamColor fallback, Head-independent Aura, and player lifecycle refresh |

### Safety and integration boundaries

- These are standalone client UI scripts. They do not call game-specific RemoteEvents or RemoteFunctions.
- FIRE delegates to the currently equipped Tool through `Tool:Activate()`; the game remains responsible for its normal weapon behavior.
- The Hitbox UI is a client-side control/visual interface; it does not grant server authority or change server hitboxes.
- Aura/NameTags are client-side visualizations based on the teams and player characters visible to the client.
- V9 layout persistence uses Delta-provided file read/write functions when both are available; otherwise the layout is session-only.
- The UI files are intentionally isolated from `src/` so they can be tested independently before any product integration.

### Delta Android tablet test checklist

1. Execute each selected version on the target Roblox test experience and verify the panel appears.
2. Test every button with touch input; confirm controls do not overlap in portrait or landscape.
3. Drag each window, enable LOCK, and confirm locked windows cannot move.
4. Hide and restore windows; verify STOP ALL disconnects listeners and removes only that version's UI.
5. For V4.3, verify team assignment changes, respawns, player joins/leaves, and cleanup.
6. For V7–V9, test Hold Screen touch start/release, camera reset behavior, orientation changes, resize, and saved-layout fallback.
7. Confirm ordinary weapon firing remains governed by the game's existing Tool and server logic.

Source inspection is not a substitute for live Delta Android runtime testing. V4.3–V9 have not been marked device-tested by this repository integration.
