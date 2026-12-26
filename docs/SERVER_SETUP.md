# ทดสอบ ThreeAge Online หลายเครื่อง

ใช้สาขาพัฒนา work/threeage-player-20261226 เท่านั้น เกมในสาขานี้อ่านตารางที่อยู่ในซอร์สสำหรับทดสอบ ยังไม่ใช่การปล่อย Published Revision ของ 1

## เว็บทดสอบชั่วคราว

1. ใน Render เลือก New → Web Service แล้วเชื่อม GitHub เฉพาะ ThreeAgeOnline เลือก branch ด้านบน
2. ตั้ง Runtime เป็น Docker, Root Directory เว้นว่าง, Dockerfile Path เป็น ./server/Player.Dockerfile, Region เป็น Singapore, Health Check Path เป็น /healthz และ Auto Deploy เป็น Off
3. เลือก Free ($0) ห้ามเพิ่ม Disk หรือสมัครบริการเสริมสำหรับการทดสอบนี้ อีกทางใช้ Blueprint ของสาขานี้โดยกำหนด path เป็น render-preview.yaml และตรวจค่าใช้จ่ายก่อนยืนยัน
4. ตรวจให้เห็นสถานะ Live ใน Render และ /healthz ตอบ ready ก่อนเปิด URL เดียวกันจากสองเครื่องผ่าน HTTPS ใช้ชื่อบัญชีทดลองต่างกัน รหัสไม่ซ้ำกับบริการอื่น ตรวจชวนปาร์ตี้ เดิน เทรด และออกเข้าใหม่
5. เว็บจะต่อ wss ที่โดเมนเดียวกันผ่าน /realm โดยอัตโนมัติ ชื่อโฮสต์มาจาก RENDER_EXTERNAL_HOSTNAME หากใช้โดเมนอื่นให้กำหนด ALLOWED_ORIGIN เป็น HTTPS origin ของตัวเล่นเท่านั้น

บัญชีและเซฟบน Free สูญหายเมื่อพัก รีสตาร์ต หรือ deploy ใหม่ ห้ามใช้ข้อมูลผู้เล่นจริง บริการทดสอบที่เปิดจะเข้าถึงได้จากอินเทอร์เน็ต ตรวจโควตาและจำกัดการใช้ก่อนทดสอบ ไม่มีการอนุมัติการเปิดเซิร์ฟเวอร์จริงจากขั้นตอนนี้

## ตรวจในเครื่อง

ใช้ Godot 4, Python 3.12 และ websockets 16 จากรากโปรเจกต์

```sh
godot --headless --editor --import
python3 tests/online.py
XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/tap.gd
tmp=$(mktemp -d)
python3 tools/player_project.py "$tmp/client" --disposable
godot --headless --path "$tmp/client" --editor --import
PLAYER_ROOT="$tmp/client" python3 tests/players.py
```

ตัวทดสอบเปิดบัญชีและฐานข้อมูลชั่วคราวเท่านั้น ใช้ /healthz เพื่อตรวจการเริ่มบริการ ส่วน tests/players.py ใช้สาม scene และ socket แยกกันบนเครื่องเดียว ทดสอบ HTTP ด้วยไฟล์จำลอง ต้องตรวจ WebGL และการเชื่อมต่อ WSS บนเครื่องจริงเพิ่มเติม

## ตัวเล่นแยก

เรียก tools/player_project.py โดยกำหนดโฟลเดอร์ใหม่ที่อยู่นอก source และส่ง --endpoint wss://ชื่อโดเมนของเกม/realm สำหรับแอป Android และ iOS ใส่ --disposable ถ้าต่อโลกทดลอง ใช้ Godot Editor เปิดโปรเจกต์ที่สร้าง ติดตั้ง export templates ที่ตรงกับรุ่นเอนจิน ตรวจ package ID ของเจ้าของ ตั้งค่าการเซ็น Android และ export iOS ผ่าน Xcode บน macOS ด้วยบัญชีของเจ้าของเอง ห้ามเก็บคีย์ใน repo ห้ามให้ URL ของ 1 แก่ผู้เล่น

สำหรับ Compose วาง Web export แยกที่ build/web กำหนด GAME_HOST และเปิด proxy ด้วย TLS ไฟล์ SQLite ใน volume world ต้องมีผู้เขียนเพียงตัวเดียว ใช้ SQLite backup และทดสอบการกู้คืนก่อนเปิดบริการ สาขานี้ไม่มีการกระจายโหลดหลายเซิร์ฟเวอร์ ต้องทดสอบโหลดและตรวจความปลอดภัยก่อนรับผู้เล่นจริง

## ผู้ดูแล

ไม่มีบัญชี GM จากตัวเกมหรือจากตัวแปร GM_ACCOUNT ปฏิเสธคำสั่ง gm ใน gateway และ realm ตัวเกมสืบทอดจาก game.gd เท่านั้น ไฟล์ scripts/gm/console.gd เป็นคลาสลูก ใช้ในชุดทดสอบและ adapter ส่วนตัวของ Cross Studio เท่านั้น คำสั่งผ่าน 1 ยังคงต้องผ่านสิทธิ์เจ้าของและการยืนยันงานทดสอบใน 1 ยังไม่มีช่องทางสั่ง GM เพื่อแก้ข้อมูลของผู้เล่นจริง การใช้ 1 ต้องแยกฐานข้อมูลและโฮสต์จากเกมเสมอ
