# ชุดทดสอบจริงบน Tablet (Delta / Mobile Client)

ใช้กับ `ClientControlMenu.standalone.lua` ของ repository นี้เท่านั้น

---

## 1. คำสั่งหลัก — โหลดเมนู

วางใน executor (Delta) ฝั่ง **Client** หลังเข้า experience แล้ว:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/dailizer33-cloud/Client-test/main/standalone/ClientControlMenu.standalone.lua"))()
```

ผลที่คาดหวัง:
- ใน Output/Console เห็น `[ClientControlMenu Standalone] ready`
- ปุ่ม **เมนู (M)** มุมขวาล่าง
- แตะปุ่ม → เปิดเมนู

---

## 2. คำสั่งตรวจสถานะเร็ว (หลังโหลดเมนู)

```lua
local pg = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
local gui = pg:FindFirstChild("ClientControlMenuStandalone")
print("[CHECK] GUI exists:", gui ~= nil)
if gui then
	print("[CHECK] OpenHint:", gui:FindFirstChild("OpenHint") ~= nil)
	print("[CHECK] Main:", gui:FindFirstChild("Main") ~= nil)
end
local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
print("[CHECK] Remotes folder:", remotes ~= nil)
if remotes then
	print("[CHECK] DebugHitboxRequest:", remotes:FindFirstChild("DebugHitboxRequest") ~= nil)
	print("[CHECK] DebugHitboxSnapshot:", remotes:FindFirstChild("DebugHitboxSnapshot") ~= nil)
end
```

---

## 3. คำสั่งรีเซ็ต / โหลดใหม่ (ถ้าเมนูค้างหรือซ้ำ)

```lua
local pg = game:GetService("Players").LocalPlayer.PlayerGui
local old = pg:FindFirstChild("ClientControlMenuStandalone")
if old then old:Destroy() end
loadstring(game:HttpGet("https://raw.githubusercontent.com/dailizer33-cloud/Client-test/main/standalone/ClientControlMenu.standalone.lua"))()
```

---

## 4. คำสั่งเปิดเมนูจากสคริปต์ (กรณีไม่มีคีย์ M บนแท็บเล็ต)

เมนูออกแบบให้แตะปุ่มมุมขวาล่างได้แล้ว หากต้องการบังคับเปิด:

```lua
local gui = game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("ClientControlMenuStandalone")
if not gui then
	warn("ยังไม่ได้โหลดเมนู")
	return
end
local main = gui:FindFirstChild("Main")
if main then
	main.Visible = not main.Visible
	print("[CHECK] Main.Visible =", main.Visible)
end
```

---

## 5. Checklist ทดสอบบน Tablet

ทำตามลำดับ แล้วติ๊กผลจริง

### A. โหลดและมองเห็น
- [ ] รันคำสั่งข้อ 1 สำเร็จ ไม่มี error สีแดง
- [ ] เห็นปุ่ม **เมนู (M)** มุมขวาล่าง
- [ ] ปุ่มไม่ถูกบังด้วย UI อื่นของเกม

### B. เปิด–ปิด (Touch)
- [ ] แตะปุ่มมุมขวาล่าง → แผงเมนูเปิดกลางจอ
- [ ] แตะ ✕ → เมนูปิด
- [ ] แตะปุ่มอีกครั้ง → เปิดได้ซ้ำ

### C. แท็บและเลื่อน
- [ ] แตะ **Dashboard** / **Controls** / **Debug** สลับหน้าได้
- [ ] เนื้อหาในหน้า Controls / Debug เลื่อนด้วยนิ้วได้ (ScrollingFrame)
- [ ] หลังสลับหน้า Canvas กลับขึ้นบน

### D. สถานะอาวุธ (Dashboard)
- [ ] ไม่ถือ Tool → แสดง “ไม่มี Tool ติดตัว”
- [ ] ถือ Tool ชื่ออื่น → แสดงชื่อ Tool
- [ ] (ถ้ามี) ถือ `Blaster` หรือ `Rifle` → แสดง Damage / Cooldown / Range

### E. Debug
- [ ] **ไม่มี Remote** → ปุ่มขึ้น “Debug Remote ไม่พร้อม” และกดไม่ได้
- [ ] **มี Remote + ไม่ใช่ Admin** → กดแล้ว “กำลังตรวจสอบ...” แล้วกลับเป็นปิด / หมดเวลา
- [ ] **มี Remote + เป็น Admin** → สถานะเปิด และ (ถ้ามี visualizer) เห็น hitbox

### F. ความเสถียรบนแท็บเล็ต
- [ ] หมุนจอ portrait / landscape แล้วยังใช้ปุ่มเปิดเมนูได้
- [ ] รีเซ็ตตัวละคร (respawn) แล้วเมนูยังอยู่ (ResetOnSpawn = false)
- [ ] รันคำสั่งข้อ 3 แล้วเมนูเก่าหาย เมนูใหม่ขึ้นครั้งเดียว

---

## 6. ชุดคำสั่งรวดเดียว (โหลด + ตรวจ)

```lua
-- ClientControlMenu tablet smoke test
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")

local old = pg:FindFirstChild("ClientControlMenuStandalone")
if old then old:Destroy() end

local ok, err = pcall(function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/dailizer33-cloud/Client-test/main/standalone/ClientControlMenu.standalone.lua"))()
end)
print("[SMOKE] loadstring ok:", ok, err or "")

task.wait(0.5)
local gui = pg:FindFirstChild("ClientControlMenuStandalone")
print("[SMOKE] GUI:", gui ~= nil)
print("[SMOKE] OpenHint:", gui and gui:FindFirstChild("OpenHint") ~= nil)
print("[SMOKE] Main:", gui and gui:FindFirstChild("Main") ~= nil)

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
print("[SMOKE] DebugRequest:", remotes and remotes:FindFirstChild("DebugHitboxRequest") ~= nil)
print("[SMOKE] DebugSnapshot:", remotes and remotes:FindFirstChild("DebugHitboxSnapshot") ~= nil)
print("[SMOKE] TouchEnabled:", game:GetService("UserInputService").TouchEnabled)
print("[SMOKE] Viewport:", workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize)
print("[SMOKE] แตะปุ่มมุมขวาล่างเพื่อเปิดเมนู")
```

---

## 7. เงื่อนไขที่ต้องรู้บน Tablet

| หัวข้อ | รายละเอียด |
|--------|------------|
| คีย์ `M` | บนแท็บเล็ตมักไม่มีคีย์บอร์ด → ใช้ปุ่ม **เมนู (M)** บนจอ |
| HttpGet | ต้องเข้า experience ที่อนุญาต HTTP หรือ executor รองรับ |
| place ของคุณ | ผล Debug ขึ้นกับว่า place มี `DebugHitbox.server` และ `ADMIN_USER_IDS` หรือไม่ |
| เกมของผู้อื่น | เมนู UI ทดสอบได้ แต่ Debug/อาวุธของโปรเจกต์นี้จะไม่ครบถ้า Server ไม่ใช่ของคุณ |

---

## 8. รายงานผลกลับ (คัดลอกเติม)

```
Device: (รุ่นแท็บเล็ต)
Executor/Client: Delta / Roblox
Place: (ชื่อหรือ PlaceId)
[SMOKE] loadstring ok:
[SMOKE] GUI:
[SMOKE] OpenHint:
[SMOKE] Main:
[SMOKE] DebugRequest:
[SMOKE] TouchEnabled:
[SMOKE] Viewport:
Touch open/close: OK / FAIL
Tab switch: OK / FAIL
Scroll: OK / FAIL
Weapon status: OK / FAIL
Debug behavior: OK / FAIL / N/A
Notes:
```
