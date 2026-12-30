# เซิร์ฟเวอร์ทดสอบบน VPS

ใช้กับเครื่องใหม่ที่มีสถานะ Online และ Ubuntu 22.04 หรือ 24.04 แบบ x86_64 เท่านั้น ตรวจ IP ในแผงผู้ให้บริการก่อน เปิดให้เข้าถึงพอร์ต 80 และ 443 ผ่านเครือข่ายภายนอก เก็บรหัสผ่านไว้กับเจ้าของเครื่อง

สคริปต์ติดตั้ง Docker หากยังไม่มี สร้างเกมจากโค้ดใน checkout นี้ และขอใบรับรอง IP จาก Let's Encrypt โดยให้เจ้าของอ่านและตอบเงื่อนไขใน Certbot จากนั้นเปิดเว็บและ WebSocket ผ่าน HTTPS และตั้ง systemd ตรวจต่ออายุใบรับรองทุก 8 ชั่วโมง ตรวจไฟล์ก่อนใช้ บนเครื่อง Ubuntu ให้รันจากรากของ checkout โดยแทนที่ PUBLIC_IP ด้วย IP ของเครื่อง

```sh
sudo bash deploy/dex/install.sh PUBLIC_IP
```

เมื่อเห็น READY ให้เปิด URL ที่แสดงจากเครื่องอื่นและตรวจว่า /healthz ตอบ ready ทดสอบสมัครด้วยบัญชีทดสอบ จากนั้นเลือก DEXSERVER ในหน้าเซิร์ฟเวอร์ของ 1 แล้วกดตรวจการเชื่อมต่อ เฉพาะปลายทางที่กำหนดใน DEX_GAME_IP ฝั่งเจ้าของเท่านั้นจึงจะได้รับการลงนาม

ฐานข้อมูลอยู่ใน Docker volume threeage-dex_world แยกจาก Render การติดตั้งไม่มีการนำเซฟเดิมเข้าหรือเปิดเกมจริง โปรดเก็บสำเนาไว้นอกเครื่องก่อนย้ายข้อมูลหรืออัปเกรด ตัวอย่างการสำรอง SQLite บน VPS ในฐานะผู้ดูแล

```sh
cd /opt/threeage-dex-runtime
docker compose ps
docker compose logs --tail 40 realm
systemctl status threeage-renew.timer
umask 077
docker compose exec -T realm python -c 'import sqlite3; sqlite3.connect("/state/world.sqlite").backup(sqlite3.connect("/state/snapshot.sqlite"))'
docker compose cp realm:/state/snapshot.sqlite "./snapshot-$(date +%Y%m%d-%H%M%S).sqlite"
```

ห้ามแชร์ไฟล์สำรอง แผงคอนโซลหรือรหัสผ่านทางแชท หากติดตั้งค้างหรือใบรับรองมีปัญหา ตรวจ log ก่อนเสมอ ห้ามลบ volume หรือล้างระบบด้วย Reinstall เพื่อแก้ปัญหาการเชื่อมต่อ
