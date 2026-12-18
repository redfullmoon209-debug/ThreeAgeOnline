"""Chrome via real mouse/touch events. Only an opt-in read-only QA surface is used."""
from pathlib import Path
from playwright.sync_api import sync_playwright
from functools import partial
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
import threading, time, json, os
out=Path('/tmp/results')
out.mkdir(exist_ok=True)
srv=ThreadingHTTPServer(('127.0.0.1',0),partial(SimpleHTTPRequestHandler,directory='build'))
threading.Thread(target=srv.serve_forever,daemon=True).start()
url=os.getenv('SITE',f'http://127.0.0.1:{srv.server_port}/')+'?qa=1'
def test(browser,mobile):
    size=(960,540) if mobile else (1280,720)
    ctx=browser.new_context(viewport=dict(zip(['width','height'],size)),has_touch=mobile,is_mobile=mobile)
    page=ctx.new_page()
    page.set_default_timeout(135000)
    errors=[]
    tag='touch' if mobile else 'desktop'
    page.on('console',lambda m: errors.append(m.text[:400]) if 'SCRIPT ERROR' in m.text or m.type=='error' else None)
    page.on('pageerror',lambda err:errors.append(str(err)))
    def state():return page.evaluate('window.threeAgeQA')
    def wait(expr):page.wait_for_function('window.threeAgeQA && ('+expr.replace('v.','window.threeAgeQA.')+')')
    def hit(key):
        page.wait_for_function('key=>Object.keys(window.threeAgeQA.buttons).some(k=>k.startsWith(key))',arg=key)
        labels=state()['buttons']
        val=labels[key] if key in labels else next(x for k,x in labels.items() if k.startswith(key))
        x,y=[a*b for a,b in zip(val,size)]
        (page.touchscreen.tap if mobile else page.mouse.click)(x,y)
        page.wait_for_timeout(500)
    def enter(new=True):
        wait("v.page=='login'")
        hit('เริ่มผจญภัย')
        hit('ป่าศักดิ์สิทธิ์')
        if new:
            hit('+  สร้าง')
            wait("v.page=='create' && v.bones>=16")
            if mobile:hit('หญิง')
            hit('look_5_3')
            wait("v.look[5]==3")
            page.screenshot(path=out/(tag+'-avatar.png'))
            hit('input')
            page.keyboard.type('Nara')
            hit('ยืนยันสร้าง')
        else: hit('Nara')
        wait("v.page=='play' && v.bones>=16")
        assert state()['look'][0]==int(mobile) and state()['look'][5]==3
    try:
        t=time.monotonic()
        page.goto(url)
        wait("v.page=='login'")
        print('loading',tag,time.monotonic()-t,flush=True)
        enter()
        page.screenshot(path=out/(tag+'-town.png'))
        print('Browser JS heap bytes (excludes GPU)',tag,page.evaluate('performance.memory?.usedJSHeapSize || 0'),flush=True)
        if mobile:
            session=ctx.new_cdp_session(page)
            for kind,pts in [('touchStart',[(101,442)]),('touchMove',[(101,395)]),('touchEnd',[])]:
                session.send('Input.dispatchTouchEvent',dict(type=kind,touchPoints=[dict(x=x,y=y) for x,y in pts]))
                page.wait_for_timeout(600)
        else:
            page.keyboard.down('w');page.wait_for_timeout(900);page.keyboard.up('w')
            page.mouse.move(650,330);page.mouse.down();page.mouse.move(740,335,steps=6);page.mouse.up()
            page.mouse.wheel(0,140)
            wait('v.yaw!=0 && v.zoom!=7.7')
        wait("v.z < 19.9")
        hit('แผนที่')
        wait("v.panel=='แผนที่'")
        hit('วาร์ปในเมือง')
        wait("v.panel=='วาร์ปในเมือง'")
        hit('ประตูใต้')
        wait("v.panel=='' && v.z > 146 && v.z < 148")
        page.screenshot(path=out/(tag+'-south-gate.png'))
        hit('1\n')
        wait('v.skill>0')
        if not state()['kills']:hit('โจมตี')
        wait("v.kills>=1 && v.xp>0 && v.gold>2200")
        hit('เก็บของ')
        last=state()
        print(tag,{k:v for k,v in last.items() if k!='buttons'},flush=True)
        page.screenshot(path=out/(tag+'-hunt.png'))
        hit('กระเป๋า');wait("v.panel=='กระเป๋า'");hit('ปิด')
        page.reload()
        enter(False)
        restored=state()
        print('restore xp/gold/kills',[(key,last[key],restored[key]) for key in ('xp','gold','kills')],flush=True)
        assert not restored.get('save_error')
        assert all(restored[key]==last[key] for key in ('xp','gold','kills'))
        assert not any('SCRIPT ERROR' in e or 'can_process' in e or 'shader' in e.lower() or 'skeleton' in e.lower() for e in errors),errors
        print('PASS full hunt and restore',tag,flush=True)
        if os.getenv('SITE') and mobile:
            before=state()['zoom']
            for kind,pts in [('touchStart',[(390,245),(550,245)]),('touchMove',[(325,245),(615,245)]),('touchEnd',[])]:
                session.send('Input.dispatchTouchEvent',dict(type=kind,touchPoints=[dict(id=i,x=x,y=y) for i,(x,y) in enumerate(pts)]))
                page.wait_for_timeout(600)
            print('two-finger zoom',before,state()['zoom'],flush=True)
            assert abs(before-state()['zoom'])>.1
        if os.getenv('SITE') and not mobile:
            def visit(label,expected):
                hit('แผนที่')
                wait("v.panel=='แผนที่'")
                hit(label)
                wait("v.panel=='"+expected+"'")
            hit('แผนที่')
            wait("v.panel=='แผนที่'")
            page.screenshot(path=out/'town-zones.png')
            hit('วาร์ปในเมือง')
            wait("v.panel=='วาร์ปในเมือง'")
            hit('ประตูวาร์ป')
            wait("v.panel=='วาร์ป' && v.x < -44 && v.z < -88")
            hit('กลับลานวาร์ปในเมือง')
            wait("v.panel=='' && v.z>17 && v.x > -9")
            visit('ร้านยา','ร้านค้า')
            wait("Object.keys(v.buttons).some(k=>k.startsWith('น้ำทิพย์โลหิต'))")
            hit('ปิด')
            wait("v.panel==''")
            print('PASS local pad, orange gate, return and pharmacy',flush=True)
            def shop(category,prefix,cost):
                coins=state()['gold']
                visit('พ่อค้า','ร้านค้า')
                hit(category)
                hit(prefix)
                hit('ซื้อ 1 ชิ้น')
                wait('v.gold=='+str(coins-cost))
                hit('ปิด')
                wait("v.panel==''")
            shop('ของทั่วไป','หินสุริยัน',380)
            shop('ชุดเกราะ','เสื้อไผ่อ่อน',78)
            coins=state()['gold']
            visit('ตีบวก','ตีบวก')
            wait("Object.keys(v.buttons).includes('')")
            hit('')
            wait("Object.keys(v.buttons).includes('ไม่ใช้ใบกันแตก')")
            hit('ตีบวก')
            wait('v.gold=='+str(coins-2))
            wait("Object.keys(v.buttons).includes('+1')")
            page.screenshot(path=out/'smith.png')
            hit('ปิด')
            hit('กระเป๋า')
            hit('+1')
            hit('ขาย 1')
            wait('v.gold=='+str(coins-2+19))
            print('PASS live shop, enhancement and sell',flush=True)
    finally:
        page.screenshot(path=out/(tag+'-last.png'))
        print(tag,'errors',errors[:5],'last state',{k:v for k,v in (state() or {}).items() if k!='buttons'},flush=True)
        ctx.close()
with sync_playwright() as pw:
    browser=pw.chromium.launch(channel='chrome',args=['--enable-unsafe-swiftshader','--use-angle=swiftshader'])
    for mobile in (True,False):test(browser,mobile)
    browser.close()
srv.shutdown()
