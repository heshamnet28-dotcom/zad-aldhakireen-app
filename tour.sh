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
        if v and n.get('bounds'): out.append((v,n.get('bounds'),n.get('package') or ''))
    return out
def screen():
    ns=nodes(dump()); return ns, " | ".join(v for v,b,p in ns)
def has(*subs):
    _,j=screen(); return any(s in j for s in subs)
def find(texts,ymin=120,ymax=2280):
    ns,_=screen()
    for txt in texts:
        for v,b,p in ns:
            if txt.lower() in v.lower():
                x,y=center(b)
                if ymin<y<ymax: return (txt,v,x,y)
    return None
def tap(x,y,wait=2.0):
    print("TAPXY",x,y,flush=True); sh("adb","shell","input","tap",str(x),str(y)); time.sleep(wait)
def swipe_up(wait=1.1): sh("adb","shell","input","swipe","540","1750","540","800","450"); time.sleep(wait)
def swipe_down(wait=1.1): sh("adb","shell","input","swipe","540","800","540","1750","450"); time.sleep(wait)
def back(wait=1.5): sh("adb","shell","input","keyevent","4"); time.sleep(wait)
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
def safe_back(wait=1.5):
    back(wait); ensure_app()
def tap_text(texts,wait=2.2,scrolls=2,label=""):
    for i in range(scrolls+1):
        r=find(texts)
        if r: print("TAP",label,r,flush=True); tap(r[2],r[3],wait); return True
        if i<scrolls: swipe_up()
    print("NOTFOUND",label,texts,flush=True); shot(f"missing-{label}.png"); return False
def step(label,x,y,wait=2.5):
    _,before=screen(); tap(x,y,wait); _,after=screen()
    print("STEP",label,"changed=",before!=after,after[:200],flush=True)
    if before==after:
        tap(x,y,wait); _,after2=screen()
        print("STEP-RETRY",label,"changed=",before!=after2,after2[:200],flush=True)
    shot(f"step-{label}.png")

print(sh("adb","uninstall","com.zad.dhakireen").stdout,flush=True)
print(sh("adb","install","-r","zad.apk").stdout,flush=True)
# NO pre-granted permissions: onboarding must behave like a real first run

subprocess.Popen(["adb","shell","screenrecord","--time-limit","178","/sdcard/tour3min.mp4"])
time.sleep(1.2)
sh("adb","shell","monkey","-p","com.zad.dhakireen","-c","android.intent.category.LAUNCHER","1")
time.sleep(6); shot("01-start.png")

# --- deterministic onboarding (proven coords, 1080x2400) ---
step("lang-ar",542,1092,1.5)
step("lang-next",540,1880,2.5)
step("location",541,1969,3)
# system permission dialog may appear: allow it
if tap_text(["While using the app","أثناء استخدام التطبيق","Allow","السماح"],wait=2.5,scrolls=0,label="loc-perm"):
    pass
step("notifications",541,2013,3)
if tap_text(["Allow","السماح"],wait=2.5,scrolls=0,label="notif-perm"):
    pass
# alarms settings screen
_,j=screen(); print("AFTER-NOTIF",j[:300],flush=True); shot("04-after-notif.png")
if "Alarms" in j or "reminders" in j or "المنبهات" in j:
    tap(950,1072,2); shot("04-alarms-on.png"); back(2.5)
# gender
tap_text(["أخي المسلم"],wait=1.5,scrolls=0,label="gender")
tap_text(["متابعة"],wait=2.5,scrolls=0,label="gender-next")
# name
_,j=screen(); print("NAME-SCREEN?",j[:200],flush=True)
if "اكتب اسمك هنا" in j or "كيف نناديك" in j:
    tap(540,1586,1.8)
    for k in ["36","33","47","36","29","41"]:  # H E S H A M
        sh("adb","shell","input","keyevent",k); time.sleep(0.35)
    time.sleep(1); shot("04-name-typed.png")
    if not has("Hesham"):
        sh("adb","shell","input","text","Hesham"); time.sleep(1); shot("04-name-typed2.png")
    back(1.2)  # hide keyboard only
    tap(544,1883,3)  # متابعة
    if has("كيف نناديك"):
        tap(541,1993,3)  # تخطي
# remaining onboarding buttons until home
for i in range(8):
    _,j=screen(); print("ONBOARD-TAIL",i,j[:250],flush=True); shot(f"04-tail{i}.png")
    if "الرئيسية" in j and "الأذكار" in j and "متابعة" not in j: break
    if not tap_text(["ابدأ الاستخدام","ابدأ","متابعة","التالي","حفظ","إنهاء","دخول التطبيق","تخطي"],wait=2.5,scrolls=0,label=f"tail{i}"):
        break
ensure_app(); time.sleep(1.5); shot("05-home.png")
swipe_up(1.6); swipe_down(1.0)
tap(972,2200,2)  # الرئيسية

# 1) Adhkar -> morning -> kursi counter
tap(756,2200,2.5); shot("06-adhkar.png")
if not tap_text(["أذكار الصباح"],wait=2.5,scrolls=1,label="morning"):
    tap(930,430,2.5)
shot("07-morning.png")
tap_text(["آية الكرسي","الكرسي"],wait=2,scrolls=4,label="kursi")
shot("08-kursi.png")
for _ in range(3): tap(540,1780,0.9)
swipe_up(1.6)
for _ in range(2): tap(540,1780,0.9)
shot("09-counter.png"); safe_back(1.5); tap(972,2200,2)

# 2) Library -> prophets, hadith
tap(324,2200,2.5); shot("10-library.png")
tap_text(["قصص الأنبياء","الأنبياء"],wait=2.5,scrolls=1,label="prophets")
shot("11-prophets.png"); tap(540,700,2.5); shot("12-prophet-item.png"); swipe_up(1.6)
safe_back(1.5); safe_back(1.5); tap(324,2200,2)
tap_text(["الأحاديث النبوية","أحاديث","الأحاديث"],wait=2.5,scrolls=2,label="hadith")
shot("13-hadith.png"); tap(540,700,2.5); shot("14-hadith-item.png"); swipe_up(1.6)
safe_back(1.5); tap(972,2200,2)

# 3) Mushaf
tap(540,2200,2.5); shot("15-mushaf.png")
tap_text(["الفاتحة","البقرة"],wait=2.5,scrolls=1,label="surah")
shot("16-surah.png"); swipe_up(1.8); safe_back(1.5); tap(972,2200,2)

# 4) Tools: audio/radio
tap(108,2200,2.5); shot("17-tools.png")
tap_text(["الصوتيات"],wait=2.5,scrolls=1,label="audio")
shot("18-audio.png")
tap_text(["الإذاعة","بث مباشر","راديو","المكتبة الصوتية"],wait=2.5,scrolls=2,label="radio")
shot("19-radio.png"); time.sleep(1.2); safe_back(1.5); safe_back(1.5); tap(108,2200,2)

# salawat + tasbih
tap_text(["الصلاة على النبي","الصلاة على رسول"],wait=2.5,scrolls=3,label="salawat")
shot("20-salawat.png")
for _ in range(3): tap(540,1500,0.8)
shot("21-salawat-counter.png"); safe_back(1.5); tap(108,2200,2)
tap_text(["التسبيح","السبحة"],wait=2.5,scrolls=3,label="tasbih")
shot("22-tasbih.png")
for _ in range(4): tap(540,1500,0.7)
safe_back(1.5); tap(108,2200,2)

# settings -> salawat notifications
tap_text(["الإعدادات"],wait=2.5,scrolls=2,label="settings")
shot("23-settings.png"); swipe_up(1.6)
tap_text(["إشعارات الصلاة على النبي","الصلاة على النبي","إشعارات"],wait=2.5,scrolls=3,label="salawat-notif")
shot("24-salawat-notif.png"); swipe_up(1.6); shot("25-final.png")

sh("adb","shell","pkill","-INT","screenrecord"); time.sleep(3)
sh("adb","pull","/sdcard/tour3min.mp4","tour3min.mp4")
print("DONE",flush=True)
PY
python3 drive.py
ls -lh *.mp4 *.png 2>/dev/null | head -60
