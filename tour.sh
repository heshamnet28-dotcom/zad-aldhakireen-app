#!/bin/bash
set -x
cat > drive.py <<'PY'
import subprocess, time, xml.etree.ElementTree as ET, re, os, sys
def sh(*a): return subprocess.run(a,capture_output=True,text=True)
def dump(name="cur.xml"):
    sh("adb","shell","uiautomator","dump","/sdcard/ui.xml")
    sh("adb","pull","/sdcard/ui.xml",name)
    try: return ET.parse(name)
    except Exception: return None
def center(b):
    m=re.findall(r'\d+',b); x1,y1,x2,y2=map(int,m); return (x1+x2)//2,(y1+y2)//2
def nodes(t):
    out=[]
    if t is None: return out
    for n in t.iter('node'):
        v=((n.get('text') or '')+' '+(n.get('content-desc') or '')).strip()
        if v and n.get('bounds'): out.append((v,n.get('bounds'),n.get('class') or '',n.get('clickable')))
    return out
def find(texts,ymax=2280):
    t=dump()
    for txt in texts:
        for v,b,c,cl in nodes(t):
            if txt.lower() in v.lower():
                x,y=center(b)
                if 100<y<ymax: return (txt,v,x,y)
    return None
def tap_xy(x,y,wait=3):
    print("TAPXY",x,y,flush=True); sh("adb","shell","input","tap",str(x),str(y)); time.sleep(wait)
def tap_text(texts,wait=3):
    r=find(texts)
    if r: print("TAP",r,flush=True); tap_xy(r[2],r[3],wait); return True
    print("NOTFOUND",texts,flush=True); return False
def swipe(up=True):
    if up: sh("adb","shell","input","swipe","540","1750","540","750","550")
    else: sh("adb","shell","input","swipe","540","750","540","1750","550")
    time.sleep(2.5)
def tap_search(texts):
    # scroll to top first
    for _ in range(3): swipe(up=False)
    for attempt in range(7):
        r=find(texts)
        if r: print("TAP-SEARCH",r,flush=True); tap_xy(r[2],r[3],4); return True
        swipe(up=True)
    print("NOTFOUND-SEARCH",texts,flush=True); return False
def shot(name):
    dump(name.replace('.png','.xml'))
    with open(name,'wb') as f: subprocess.run(["adb","exec-out","screencap","-p"],stdout=f)
    t=dump(name.replace('.png','.xml'))
    print("SHOT",name,[v for v,b,c,cl in nodes(t)][:25],flush=True)
def back(wait=3):
    sh("adb","shell","input","keyevent","4"); time.sleep(wait)
def switch():
    t=dump()
    if t:
        for n in t.iter('node'):
            if n.get('checkable')=='true' and n.get('checked')=='false':
                x,y=center(n.get('bounds')); tap_xy(x,y); return True
    return False
def go_tools():
    # bottom nav tools far left; try text then coords, with backs
    for i in range(4):
        if tap_text(["الأدوات"],3):
            # verify tools-ish screen by dump print
            shot("tools-home.png"); return True
        back(2)
    tap_xy(108,2200,4); shot("tools-home.png"); return True
def edit_and_type(value):
    t=dump()
    if t:
        for n in t.iter('node'):
            if 'EditText' in (n.get('class') or ''):
                x,y=center(n.get('bounds')); tap_xy(x,y,2)
                sh("adb","shell","input","text",value); time.sleep(2)
                back(2); return True
    return False

# --- install + onboarding (not recorded) ---
sh("adb","install","-r","zad.apk")
for p in ["POST_NOTIFICATIONS","ACCESS_FINE_LOCATION","ACCESS_COARSE_LOCATION"]:
    sh("adb","shell","pm","grant","com.zad.dhakireen","android.permission."+p)
sh("adb","shell","monkey","-p","com.zad.dhakireen","-c","android.intent.category.LAUNCHER","1")
time.sleep(9)
tap_xy(542,1092,2)          # العربية
tap_xy(540,1880,3)          # متابعة
tap_xy(541,1969,4)          # السماح بالموقع
tap_text(["السماح بالتنبيهات"],4)
# alarms settings screen possibly
if find(["Alarms","المنبهات","reminders"]):
    if not switch(): tap_xy(950,1072,3)
    back(4)
for i in range(6):
    if find(["أقسام التطبيق","الرئيسية"]): break
    if not tap_text(["متابعة","ابدأ","البدء","التالي","دخول","تم"],3):
        tap_xy(540,1969,3)
shot("home.png")
go_tools()
# dump tools list across scrolls
seen=[]
for i in range(5):
    t=dump(f"tools-list{i}.xml")
    with open(f"tools-list{i}.png",'wb') as f: subprocess.run(["adb","exec-out","screencap","-p"],stdout=f)
    for v,b,c,cl in nodes(t):
        if v not in seen: seen.append(v)
    swipe(up=True)
print("TOOLS-DISCOVERED",seen,flush=True)
with open("tools-discovered.txt","w") as f: f.write("\n".join(seen))
for _ in range(4): swipe(up=False)

TOOLS=[
 ("prayer-times",["مواقيت الصلاة","مواقيت"]),
 ("qibla",["القبلة","بوصلة القبلة"]),
 ("tasbih",["السبحة الإلكترونية","السبحة","عداد الذكر","العداد"]),
 ("zakat",["حاسبة الزكاة","الزكاة"]),
 ("khatma",["الختمة","ختمة القرآن"]),
 ("date-convert",["تحويل التاريخ","التاريخ الهجري","التقويم الهجري","تحويل"]),
 ("names",["أسماء الله الحسنى","أسماء الله"]),
 ("radio",["الإذاعة","إذاعة القرآن","الراديو"]),
 ("prayer-track",["تتبع الصلاة","متابعة الصلاة","صلواتي","تتبع"]),
 ("ramadan",["رمضان"]),
 ("mosques",["المساجد القريبة","المساجد"]),
 ("adhkar-tool",["أذكار الصباح","الأذكار"]),
]
def interact(key):
    shot(f"tool-{key}-1.png")
    if key=="tasbih":
        for _ in range(6): tap_xy(540,1250,1)
        shot(f"tool-{key}-2.png")
    elif key=="zakat":
        edit_and_type("100000")
        tap_text(["احسب","حساب","احسب الزكاة"],3)
        shot(f"tool-{key}-2.png")
    elif key=="date-convert":
        tap_text(["حوّل","تحويل","احسب"],3)
        shot(f"tool-{key}-2.png")
    elif key=="radio":
        tap_text(["تشغيل","استمع","ابدأ"],3)
        time.sleep(4); shot(f"tool-{key}-2.png")
        tap_text(["إيقاف","توقف"],2)
    else:
        swipe(up=True); shot(f"tool-{key}-2.png")
        swipe(up=False)
    time.sleep(2)

def record_part(part, subset):
    sh("adb","shell","screenrecord","--time-limit","170",f"/sdcard/{part}.mp4")
    # screenrecord blocks; run via Popen instead
def start_rec(part):
    return subprocess.Popen(["adb","shell","screenrecord","--time-limit","170",f"/sdcard/{part}.mp4"])
def stop_rec(p,part):
    sh("adb","shell","pkill","-INT","screenrecord"); time.sleep(3)
    try: p.wait(timeout=10)
    except Exception: p.kill()
    sh("adb","pull",f"/sdcard/{part}.mp4",f"{part}.mp4")

half=(len(TOOLS)+1)//2
for part,subset in [("part1",TOOLS[:half]),("part2",TOOLS[half:])]:
    go_tools()
    p=start_rec(part); time.sleep(2)
    shot(f"{part}-tools.png"); swipe(up=True); swipe(up=False)
    for key,texts in subset:
        print("TOOL-START",key,flush=True)
        ok=tap_search(texts)
        if ok:
            interact(key)
        else:
            shot(f"tool-{key}-missing.png")
        go_tools()
    stop_rec(p,part)
shot("final.png")
print("DONE",flush=True)
PY
python3 drive.py
ls -lh *.mp4 *.png *.xml *.txt 2>/dev/null
