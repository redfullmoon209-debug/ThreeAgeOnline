# ThreeAgeOnline บน DEXSERVER VPS ทดสอบ

ใช้กับเครื่องทดสอบเฉพาะของเจ้าของเท่านั้น แยกจาก Live และข้อมูลผู้เล่นจริง เว็บใช้ HTTPS ที่ IP ของ VPS และ WSS เส้นทาง /realm ภายใต้ต้นทางเดียวกัน เปิดผ่านเบราว์เซอร์ได้โดยไม่ต้องมี Game Ticket การเข้าถึง IP สาธารณะเปิดให้ผู้ที่ทราบที่อยู่สมัครบัญชีทดสอบได้ จำกัด IP ผู้ทดสอบที่ไฟร์วอลล์พอร์ต 443 หากต้องการวงทดสอบปิด คงพอร์ต 80 สำหรับตรวจใบรับรอง

## ตรวจ HTTPS ก่อนอัปเดต

ถ้า 1 แจ้งว่าเชื่อมต่อ DEXSERVER ไม่ได้ ให้เข้าคอนโซลของเครื่องทดสอบที่ติดตั้งไว้แล้ว ตรวจสถานะโดยไม่ส่งข้อมูลผู้เล่นหรือสั่งรีสตาร์ต

```sh
sudo python3 deploy/dex/ops.py tls
sudo systemctl status threeage-renew.timer --no-pager
sudo docker compose -f /opt/threeage-dex-runtime/compose.yaml ps
```

หากขึ้น TLS name/IP mismatch ให้เทียบ IP ใน 1 กับ GAME_IP บน VPS ตรวจว่าเครื่องที่รับพอร์ต 443 และใบรับรองมี IP นี้ใน Subject Alternative Name หากใบรับรองหมดอายุ ให้ตรวจเวลาบน VPS และบันทึกการต่ออายุของ threeage-renew.service ก่อนแก้ที่ต้นเหตุ ห้ามข้ามการตรวจใบรับรองหรือรัน install.sh ทับเครื่องเดิม คำสั่ง update จะตรวจ TLS ก่อนสร้าง image และตรวจซ้ำก่อนเปลี่ยนเกม การสำรองข้อมูลยังทำได้เมื่อ HTTPS ขัดข้อง

เมื่อตรวจ TLS ผ่านแล้ว ใช้ status เพื่อตรวจเกมและ WebSocket ด้วย การผ่านเฉพาะ TLS ยังไม่ยืนยันว่าเปิดเกมได้

## เครื่องที่ติดตั้งแล้ว

ใช้ checkout ของรุ่นที่จะทดสอบหรือแตกชุด deploy ลงโฟลเดอร์ใหม่บน VPS แล้วเรียกจากรากโครงการ ตรวจแหล่งที่มาของไฟล์ก่อนรันด้วย sudo ห้ามติดตั้งทับหรือลบ volume หากใช้ชุดตัวละครส่วนตัว ตรวจว่า assets/heroes/cross_female.bin และ cross_male.bin อยู่ครบก่อนสร้าง image

```sh
sudo python3 deploy/dex/ops.py status
sudo python3 deploy/dex/ops.py backup
sudo python3 deploy/dex/ops.py update
```

คำสั่งตรวจ IP ประจำเครื่อง โครงการ threeage-dex และ volume threeage-dex_world ที่ติดตั้งไว้ใน /opt/threeage-dex-runtime คำสั่ง update สร้าง image แบบบันทึกถาวรจาก server/Player.Dockerfile ทดสอบการบูตในหน่วยความจำโดยไม่มีเครือข่าย เก็บชื่อ image เก่าและสำรอง SQLite ที่ตรวจโครงสร้างและความสมบูรณ์ จากนั้นสลับเฉพาะ realm มีช่วงตัดการเชื่อมต่อสั้น ๆ ระหว่างสลับ โปรดให้ผู้ทดสอบออกจากเกมก่อน

หลังสลับจะตรวจ Nginx ใบรับรอง HTTPS /healthz ไฟล์เกม JS, WASM, PCK และการเชื่อมต่อ WSS ถ้าตรวจไม่ผ่านจะพยายามคืน image เก่ากับฐานเดิมโดยอัตโนมัติ ตรวจผลคำสั่งและ log ทุกครั้ง ถ้ามีการเปลี่ยนโครงสร้างข้อมูลที่ย้อนกลับไม่ได้ต้องวางแผนแยกก่อนอัปเดต คำสั่งนี้ไม่อัปเกรด Docker, Nginx หรือระบบปฏิบัติการ

```sh
sudo python3 deploy/dex/ops.py rollback PREVIOUS_IMAGE_TAG
sudo python3 deploy/dex/ops.py restore BACKUP_FILENAME
```

แทนที่ PREVIOUS_IMAGE_TAG ด้วยชื่อ threeage-local:previous-… ที่บันทึกไว้เพื่อย้อนซอฟต์แวร์โดยเก็บข้อมูลปัจจุบัน ใช้ restore เฉพาะเมื่อตั้งใจแทนที่เซฟทดสอบทั้งฐานด้วยไฟล์ world-….sqlite จาก snapshots ของเครื่องนั้น ระบบจะสำรองก่อนหยุดและสำรองอีกครั้งขณะปิด realm ก่อนกู้คืน เก็บสำเนาที่ป้องกันการเข้าถึงไว้นอกเครื่องด้วย ห้ามส่งฐานข้อมูล รหัสผ่าน หรือคีย์ผ่านแชต

## เครื่องใหม่ที่ยังไม่มีระบบเกม

รองรับ Ubuntu 22.04 หรือ 24.04 x86_64 และ IPv4 สาธารณะที่กำหนดบนเครื่องโดยตรง ตรวจพอร์ต 80 และ 443 ให้พร้อม สคริปต์ติดตั้ง Docker หากยังไม่มี สร้างเกมจากโค้ดในโฟลเดอร์นี้ และขอใบรับรอง IP จาก Let's Encrypt โดยให้เจ้าของอ่านและตอบเงื่อนไขใน Certbot ตั้ง systemd ตรวจต่ออายุทุก 8 ชั่วโมง แทน PUBLIC_IP ด้วย IPv4 ของเครื่อง

```sh
sudo bash deploy/dex/install.sh PUBLIC_IP
```

เมื่อเห็น READY ให้ทดสอบจากเครือข่ายภายนอกด้วยคำสั่งต่อไปนี้ แล้วเปิด URL เดียวกันบนอุปกรณ์จริง ทดสอบสองบัญชี เข้าโลกเดียวกัน เดิน ต่อสู้ หลุดและกลับเข้าเกม ตรวจเซฟหลังรีสตาร์ต ชื่อ DEX_GAME_IP ในฝั่ง 1 ต้องกำหนดจากค่าที่เจ้าของตรวจแล้ว การตรวจเว็บไม่ยืนยันว่าเชื่อมเครื่องมือผู้ดูแลสำเร็จ

```sh
python3 deploy/dex/probe.py https://PUBLIC_IP
sudo systemctl status threeage-renew.timer
sudo docker compose -f /opt/threeage-dex-runtime/compose.yaml logs --tail 40 realm
```

หากติดตั้งค้าง ให้ตรวจ log และ volume ก่อนเสมอ ห้ามใช้ Reinstall ล้างระบบ หรือพิมพ์ลิงก์เล่นก่อนตรวจปลายทางจริง

## การทดสอบแบบแยกในเครื่อง

ใช้ Godot 4.5.1 ใน PATH, Python 3.10 ขึ้นไป, websockets 16, cryptography, Nginx, OpenSSL และชุดเว็บ player แบบถาวร ทั้งสองคำสั่งใช้โครงสร้างไฟล์เซิร์ฟเวอร์เหมือนขั้นสุดท้ายของ Player.Dockerfile และทดสอบผู้เล่น Godot สองรายผ่าน WSS ก่อนและหลังกู้คืน คำสั่งที่สองใช้ Playwright พร้อม Chromium ตรวจแบบสัมผัสและเมาส์ ทั้งสองคำสั่งสร้างใบรับรองและฐานชั่วคราวเฉพาะ loopback

```sh
PLAYER_WEB=/path/to/web python3 tests/dex.py
PLAYER_WEB=/path/to/web python3 tests/dex.py --browser
```
