# สามวัยพิชิตอสูร

เกมสามมิติของ Cross Studio สำหรับ Godot 4 Compatibility รุ่นทดสอบ Patch 1

[เปิดเกมผ่าน GitHub Pages](https://redfullmoon209-debug.github.io/ThreeAgeOnline/) · [สถานะล่าสุด](docs/PROGRESS.md) · [ผลทดสอบ](docs/TEST_REPORT.md) · [สมดุล](docs/BALANCE_REPORT.md)

## เริ่มเล่น
ใช้ Chrome ที่รองรับ WebGL 2 เลือกโปรไฟล์ทดสอบในเครื่อง → เริ่มผจญภัย → ป่าศักดิ์สิทธิ์ → สร้างตัวละคร เลือกทรงผม สีผม ผิว ใบหน้า ตั้งชื่ออย่างน้อย 2 ตัว แล้วยืนยัน ข้อมูลอยู่ในเบราว์เซอร์และโปรไฟล์เดิม หลีกเลี่ยงหน้าต่างไม่ระบุตัวตน การล้างข้อมูลเว็บไซต์จะลบเซฟทดสอบ

- กดสกิลแรกเพื่อเดินเข้าระยะ แล้วใช้โจมตีเพื่อตีต่อเนื่อง กดเก็บของเมื่ออยู่ใกล้จุดดรอป
- ปุ่มแผนที่นำทางไปจุดฟาร์มหรือ NPC ใช้ร้านค้าและคลังเมื่อเดินถึงแล้ว ถอดชิ้นที่จะตีบวกก่อนคุยกับปรมาจารย์
- จัดแต้มจากค่าพลัง กำหนดสกิลลัดจากหน้าสกิล เมื่อระดับ 15 พบอาจารย์แล้วเลือกฝ่าย เมื่อระดับ 60 พบอาจารย์อีกครั้ง อาหารวิญญาณสะสม 500 และ 1,500 แต้มเพื่อเติบโต
- บนพีซีใช้ WASD ลากเพื่อหมุน เลื่อนเพื่อซูม Space โจมตี Shift พุ่ง R เดิน/วิ่ง E สนทนา F เก็บของ I กระเป๋า H ค่าพลัง K สกิล Q เควสต์ M แผนที่ C คอมโบ P ปาร์ตี้ G กิล กด 1–9 ใช้ท่าที่ตั้งไว้
- ระบบออนไลน์ต้องมีเซิร์ฟเวอร์แยก [วิธีเปิดเซิร์ฟเวอร์และ GM](docs/SERVER_SETUP.md)

## พัฒนาและตรวจซ้ำ
ใช้ Godot 4.5.1 สำหรับ Web และทดสอบในเครื่องด้วย Godot 4.8 เปิด project.godot ได้โดยตรง หากปรับตารางให้แก้แหล่งกำเนิดข้อมูลใน tools/generate.py แล้วเรียก Python จากโฟลเดอร์ราก
```sh
python3 tools/generate.py
python3 tests/validate_catalog.py
godot --headless -s tests/save.gd
godot --headless --editor --import
godot --headless -s tests/run.gd
godot --headless -s tests/encounters.gd
godot --headless -s tests/companions.gd
godot --headless -s tests/gm.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/ui.gd
godot --headless -s tests/journey.gd
godot --headless -s tests/balance.gd
python3 tests/online.py
```
การทดสอบ UI ต้องแยกพื้นที่บันทึกออกจากเซฟจริง ตัวอย่างข้างต้นใช้ Linux เปลี่ยน release.txt เฉพาะเมื่อรวมงานพร้อมสร้าง Web เพื่อเรียก .github/workflows/web.yml

หากต้องการทดสอบเฉพาะหน้าเว็บที่เผยแพร่แล้ว ใช้ Actions → Check published game → Run workflow ใส่เลขคอมมิต 40 หลักเมื่อต้องการตรวจรุ่นเฉพาะ งานนี้ไม่สร้างเกมใหม่
