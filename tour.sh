#!/bin/bash
set -x
cat > drive.py <<'PY'
import subprocess, time, xml.etree.ElementTree as ET, re
def sh(*a): return subprocess.run(a,capture_output=True,text=True)
def dump(name="cur.xml"):
    sh("adb","shell","uiautomator","dump","/sdcard/ui.xml")
    sh("adb","pull","/sdcard/ui.xml",name)
    try: return ET.parse(name)
    except Exception: return None
def shot(name):
    with open(name,"wb") as f: subprocess.run(["adb","exec-out","screencap","-p"],stdout=f)
    dump(name.replace(".png",".xml"))
def center(b):
    m=list(map(int,re.findall(r'\d+',b))); return (m[0]+m[2])//2,(m[1]+m[3])//2
def nodes(t):
    out=[]
    if t is None: return out
    for n in t.iter('node'):
        v=((n.get('text') or '')+' '+(n.get('content-desc') or '')).strip()
        if v and n.get('bounds'): out.append((v,n.get('bounds'),n.get('clickable')=='true'))
    return out
def screen():
    ns=nodes(dump()); return ns, " | ".join(v for v,b,c in ns)
def find(texts,ymin=120,ymax=2280):
    ns,_=screen()
    # exact match first (clickable preferred), then substring; avoids
    # tapping dialog title text or DON'T ALLOW when searching ALLOW
    for exact in (True,False):
        for txt in texts:
            cands=[]
            for v,b,c in ns:
                ok = (v.strip().lower()==txt.lower()) if exact else (txt.lower() in v.lower())
                if ok:
                    x,y=center(b)
                    if ymin<y<ymax: cands.append((0 if c else 1,txt,v,x,y))
            if cands:
                cands.sort(); _,txt,v,x,y=cands[0]; return (txt,v,x,y)
    return None
def tap(x,y,wait=1.8):
    print("TAPXY",x,y,flush=True); sh("adb","shell","input","tap",str(x),str(y)); time.sleep(wait)
def swipe_up(wait=1.0): sh("adb","shell","input","swipe","540","1750","540","800","450"); time.sleep(wait)
def back(wait=1.4): sh("adb","shell","input","keyevent","4"); time.sleep(wait)
def in_app():
    out=sh("adb","shell","dumpsys","window","windows").stdout
    m=re.findall(r'mCurrentFocus=Window\{[^}]*? ([a-zA-Z0-9_.]+)/',out)
    if not m:
        out2=sh("adb","shell","dumpsys","activity","activities").stdout
        m=re.findall(r'topResumedActivity=ActivityRecord\{[^}]*? ([a-zA-Z0-9_.]+)/',out2)
    print("FOCUS",m[:2],flush=True)
    return bool(m) and m[0]=="com.zad.dhakireen"
def ensure_app():
    if not in_app():
        print("REOPEN APP",flush=True)
        sh("adb","shell","monkey","-p","com.zad.dhakireen","-c","android.intent.category.LAUNCHER","1")
        time.sleep(4)
def safe_back(wait=1.4):
    back(wait); ensure_app()
def tap_text(texts,wait=2.0,scrolls=2,label=""):
    for i in range(scrolls+1):
        r=find(texts)
        if r: print("TAP",label,r,flush=True); tap(r[2],r[3],wait); return True
        if i<scrolls: swipe_up()
    print("NOTFOUND",label,texts,flush=True); shot(f"missing-{label}.png"); return False

print(sh("adb","uninstall","com.zad.dhakireen").stdout,flush=True)
print(sh("adb","install","-r","zad.apk").stdout,flush=True)
# NO pre-granted permissions: real first-run onboarding

subprocess.Popen(["adb","shell","screenrecord","--time-limit","178","/sdcard/tour3min.mp4"])
time.sleep(1.2)
sh("adb","shell","monkey","-p","com.zad.dhakireen","-c","android.intent.category.LAUNCHER","1")
time.sleep(6); shot("01-start.png")

# --- onboarding state machine (coords from v5 dumps, 1080x2400) ---
name_done=False
for i in range(16):
    _,j=screen(); print("ONBOARD",i,j[:220],flush=True)
    if "الرئيسية" in j and "الأدوات" in j and "متابعة" not in j and "اختر اللغة" not in j:
        print("HOME REACHED",flush=True); break
    if "WHILE USING THE APP" in j:
        tap(540,1434,2.5); shot("step-loc-perm.png"); continue
    if "ALLOW" in j and "notifications" in j:
        tap(540,1274,2.5); shot("step-notif-perm.png"); continue
    if "Alarms" in j or "reminders" in j or "المنبهات" in j:
        tap(950,1072,1.8); shot("step-alarms.png"); back(2.2); continue
    if "اختر اللغة" in j:
        tap(542,1092,1.2); tap(540,1880,2.5); shot("step-lang.png"); continue
    if "تحديد الموقع" in j:
        tap(541,1969,3); shot("step-location.png"); continue
    if "التنبيهات" in j and "السماح بالتنبيهات" in j:
        tap(541,2013,3); shot("step-notifications.png"); continue
    if "حدد الجنس" in j:
        tap(747,1333,1.2); tap(540,1810,2.5); shot("step-gender.png"); continue
    if "كيف نناديك" in j:
        if not name_done:
            tap(540,1586,1.6)
            for k in ["36","33","47","36","29","41"]:  # H E S H A M
                sh("adb","shell","input","keyevent",k); time.sleep(0.3)
            time.sleep(0.8); shot("step-name-typed.png")
            back(1.0)  # hide keyboard only
            name_done=True
            tap(544,1883,2.5)  # متابعة
        else:
            tap(541,1993,2.5)  # تخطي
        shot("step-name.png"); continue
    if tap_text(["ابدأ الاستخدام","ابدأ","متابعة","التالي","حفظ","إنهاء","دخول التطبيق","تخطي"],wait=2.2,scrolls=0,label=f"tail{i}"):
        shot(f"step-tail{i}.png"); continue
    print("ONBOARD STUCK",flush=True); shot("missing-onboard.png"); break
ensure_app(); time.sleep(1.2); shot("05-home.png")

NAV={"home":(972,2180),"adhkar":(756,2180),"mushaf":(540,2180),"library":(324,2180),"tools":(108,2180)}
def nav(k,wait=2.2):
    ensure_app(); x,y=NAV[k]; tap(x,y,wait)

# 1) Adhkar -> morning -> kursi counter
nav("adhkar"); shot("06-adhkar.png")
if not tap_text(["أذكار الصباح"],wait=2.2,scrolls=1,label="morning"):
    tap(930,430,2.2)
shot("07-morning.png")
tap_text(["آية الكرسي","الكرسي"],wait=1.6,scrolls=4,label="kursi")
shot("08-kursi.png")
for _ in range(3): tap(540,1780,0.8)
swipe_up(1.4)
for _ in range(2): tap(540,1780,0.8)
shot("09-counter.png")

# 2) Library -> prophets, hadith
nav("library"); shot("10-library.png")
tap_text(["قصص الأنبياء","الأنبياء"],wait=2.2,scrolls=2,label="prophets")
shot("11-prophets.png"); tap(540,700,2.2); shot("12-prophet-item.png"); swipe_up(1.4)
safe_back(); nav("library")
tap_text(["الأحاديث النبوية","الأحاديث","أحاديث"],wait=2.2,scrolls=3,label="hadith")
shot("13-hadith.png"); tap(540,700,2.2); shot("14-hadith-item.png"); swipe_up(1.4)

# 3) Mushaf
nav("mushaf"); shot("15-mushaf.png")
tap_text(["الفاتحة","البقرة"],wait=2.2,scrolls=1,label="surah")
shot("16-surah.png"); swipe_up(1.6)

# 4) Tools grid -> audio/radio (الصوتيات tile 151,466)
nav("tools"); shot("17-tools.png")
tap(151,466,2.2); shot("18-audio.png")
tap_text(["الإذاعة","بث مباشر","راديو","المكتبة الصوتية"],wait=2.2,scrolls=1,label="radio")
shot("19-radio.png"); time.sleep(1.0)

# 5) Salawat + tasbih: search inside العبادات والمواسم then أنشطتي
def find_in_tools(texts,label,wait=2.2):
    for tile in [(929,844),(151,844)]:  # العبادات والمواسم, أنشطتي
        nav("tools"); tap(tile[0],tile[1],2.2)
        if tap_text(texts,wait=wait,scrolls=3,label=label+"-try"):
            return True
    shot(f"missing-{label}.png"); return False

find_in_tools(["الصلاة على النبي","الصلاة على رسول"],"salawat")
shot("20-salawat.png")
for _ in range(3): tap(540,1500,0.7)
shot("21-salawat-counter.png")

find_in_tools(["التسبيح","السبحة","سبحة"],"tasbih")
shot("22-tasbih.png")
for _ in range(4): tap(540,1500,0.6)

# 6) Settings (tile 657,1226) -> inner الإعدادات -> salawat notifications
nav("tools"); tap(657,1226,2.2); shot("23-settings.png")
tap(893,551,2.2)  # inner settings tile from v5 dump
shot("23b-settings-inner.png")
tap_text(["إشعارات الصلاة على النبي","الصلاة على النبي","إشعارات"],wait=2.2,scrolls=4,label="salawat-notif")
shot("24-salawat-notif.png"); swipe_up(1.4); shot("25-final.png")

sh("adb","shell","pkill","-INT","screenrecord"); time.sleep(3)
sh("adb","pull","/sdcard/tour3min.mp4","tour3min.mp4")
print("DONE",flush=True)
PY
python3 drive.py
ls -lh *.mp4 *.png 2>/dev/null | head -60
