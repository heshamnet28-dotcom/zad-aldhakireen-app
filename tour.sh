#!/bin/bash
set -x
cat > drive.py <<'PY'
import subprocess, time, xml.etree.ElementTree as ET, re, os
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
        if v and n.get('bounds'): out.append((v,n.get('bounds'),n.get('class') or ''))
    return out
def find(texts,ymin=120,ymax=2250):
    t=dump()
    for txt in texts:
        for v,b,c in nodes(t):
            if txt.lower() in v.lower():
                x,y=center(b)
                if ymin<y<ymax: return (txt,v,x,y)
    return None
def tap(x,y,wait=2.2):
    print("TAPXY",x,y,flush=True); sh("adb","shell","input","tap",str(x),str(y)); time.sleep(wait)
def swipe_up(wait=1.2): sh("adb","shell","input","swipe","540","1750","540","800","450"); time.sleep(wait)
def swipe_down(wait=1.2): sh("adb","shell","input","swipe","540","800","540","1750","450"); time.sleep(wait)
def back(wait=1.6): sh("adb","shell","input","keyevent","4"); time.sleep(wait)
def tap_text(texts,wait=2.5,scrolls=3,label=""):
    for i in range(scrolls+1):
        r=find(texts)
        if r: print("TAP",label,r,flush=True); tap(r[2],r[3],wait); return True
        if i<scrolls: swipe_up()
    print("NOTFOUND",label,texts,flush=True); shot(f"missing-{label}.png"); return False
def home():
    tap(972,2200,2)
def record_start(name,limit=168):
    subprocess.Popen(["adb","shell","screenrecord","--time-limit",str(limit),f"/sdcard/{name}"])
    time.sleep(1.5)
def record_stop(name):
    sh("adb","shell","pkill","-INT","screenrecord"); time.sleep(3)
    sh("adb","pull",f"/sdcard/{name}",name)

# ---------- install app fresh ----------
sh("adb","uninstall","com.zad.dhakireen")
sh("adb","install","-r","zad.apk")
for p in ["POST_NOTIFICATIONS","ACCESS_FINE_LOCATION","ACCESS_COARSE_LOCATION"]:
    sh("adb","shell","pm","grant","com.zad.dhakireen",f"android.permission.{p}")

# ---------- VIDEO 1: 3-min tour ----------
record_start("tour3min.mp4",168)
sh("adb","shell","monkey","-p","com.zad.dhakireen","-c","android.intent.category.LAUNCHER","1")
time.sleep(7); shot("01-start.png")
tap(542,1092,2)          # العربية
tap(540,1880,3)          # متابعة
shot("02-location.png")
tap(541,1969,3.5)        # السماح بالموقع
shot("03-notifications.png")
tap(541,2013,3.5)        # السماح بالتنبيهات
tap(950,1072,2.5)        # مفتاح المنبهات
back(2.5)
# name / further onboarding screens
for i in range(5):
    shot(f"04-onboard{i}.png")
    t=dump(); ns=nodes(t)
    # text field?
    for v,b,c in ns:
        if 'EditText' in c:
            x,y=center(b); tap(x,y,1.5)
            sh("adb","shell","input","text","Hesham"); time.sleep(1.5)
            sh("adb","shell","input","keyevent","111"); time.sleep(1)
            break
    if not tap_text(["ابدأ","متابعة","التالي","حفظ","تخطي","إنهاء","دخول"],wait=3,scrolls=0,label=f"onboard{i}"):
        break
    if find(["أقسام التطبيق","الرئيسية"],ymax=2250): break
time.sleep(2); shot("05-home.png"); swipe_up(2); swipe_down(1.5)

# 1) Adhkar -> morning -> counter circle
tap(756,2200,3); shot("06-adhkar.png")
tap_text(["أذكار الصباح"],wait=3,scrolls=1,label="morning")
shot("07-morning.png")
tap_text(["آية الكرسي","الكرسي"],wait=2.5,scrolls=4,label="kursi")
shot("08-kursi.png")
for _ in range(3): tap(540,1780,1.2)   # الدائرة/العداد
swipe_up(2)
for _ in range(2): tap(540,1780,1.2)
shot("09-counter.png"); back(1.8); home()

# 2) Library -> prophets -> hadith
tap(324,2200,3); shot("10-library.png")
tap_text(["الأنبياء","قصص الأنبياء"],wait=3,scrolls=1,label="prophets")
shot("11-prophets.png"); tap(540,700,3); shot("12-prophet-item.png"); swipe_up(2)
back(1.8); back(1.8)
tap(324,2200,2.5)
tap_text(["أحاديث","الأحاديث"],wait=3,scrolls=1,label="hadith")
shot("13-hadith.png"); tap(540,700,3); shot("14-hadith-item.png"); swipe_up(2)
back(1.8); home()

# 3) Mushaf
tap(540,2200,3); shot("15-mushaf.png")
tap_text(["الفاتحة","البقرة"],wait=3,scrolls=1,label="surah")
shot("16-surah.png"); swipe_up(2.5); back(1.8); home()

# 4) Tools: audio/radio, salawat, tasbih, salawat notifications, settings
tap(108,2200,3); shot("17-tools.png")
tap_text(["الصوتيات"],wait=3,scrolls=1,label="audio")
shot("18-audio.png")
tap_text(["الإذاعة","بث مباشر","راديو"],wait=3,scrolls=2,label="radio")
shot("19-radio.png"); time.sleep(2); back(1.8); back(1.8)
tap(108,2200,2.5)
tap_text(["الصلاة على النبي","الصلاة على رسول"],wait=3,scrolls=3,label="salawat")
shot("20-salawat.png")
for _ in range(3): tap(540,1500,1.1)
shot("21-salawat-counter.png"); back(1.8)
tap(108,2200,2.5)
tap_text(["التسبيح","السبحة"],wait=3,scrolls=3,label="tasbih")
shot("22-tasbih.png")
for _ in range(4): tap(540,1500,1.0)
back(1.8)
tap(108,2200,2.5)
tap_text(["الإعدادات"],wait=3,scrolls=2,label="settings")
shot("23-settings.png"); swipe_up(2)
tap_text(["إشعارات الصلاة على النبي","الصلاة على النبي","إشعارات"],wait=3,scrolls=3,label="salawat-notif")
shot("24-salawat-notif.png"); swipe_up(2); shot("25-final.png")
record_stop("tour3min.mp4")

# ---------- VIDEO 2: download + install ----------
sh("adb","uninstall","com.zad.dhakireen")
sh("adb","push","zad.apk","/sdcard/Download/zad-aldhakireen.apk")
for pkg in ["com.android.chrome","org.chromium.webview_shell","com.google.android.packageinstaller","com.android.packageinstaller"]:
    sh("adb","shell","appops","set","--uid",pkg,"REQUEST_INSTALL_PACKAGES","allow")
record_start("install2.mp4",150)
sh("adb","shell","am","start","-a","android.intent.action.VIEW","-d","https://heshamnet28-dotcom.github.io/zad-aldhakireen-app/")
time.sleep(8); shot("i01-page.png"); swipe_up(2.5); shot("i02-steps.png"); swipe_up(2.5); swipe_down(1.5); swipe_down(1.5)
# big download button (y>800)
r=None; t=dump()
for v,b,c in nodes(t):
    if "حمّل التطبيق" in v or "حمل التطبيق" in v:
        x,y=center(b)
        if y>800: r=(x,y)
if r: tap(r[0],r[1],5)
else: tap_text(["حمّل التطبيق","حمل التطبيق"],wait=5,scrolls=0,label="download-btn")
shot("i03-downloading.png")
tap_text(["Download anyway","Keep","تنزيل على أي حال","الاحتفاظ"],wait=3,scrolls=0,label="keep")
time.sleep(6); shot("i04-after-download.png")
print(sh("adb","shell","ls","-lt","/sdcard/Download/").stdout,flush=True)
# open installer from downloaded file
sh("adb","shell","am","start","-a","android.intent.action.VIEW","-d","file:///sdcard/Download/zad-aldhakireen.apk","-t","application/vnd.android.package-archive","--grant-read-uri-permission")
time.sleep(5); shot("i05-installer.png")
tap_text(["Install","تثبيت"],wait=8,scrolls=0,label="install-btn")
shot("i06-installed.png")
if not tap_text(["Open","فتح"],wait=5,scrolls=0,label="open-btn"):
    sh("adb","shell","monkey","-p","com.zad.dhakireen","-c","android.intent.category.LAUNCHER","1"); time.sleep(6)
shot("i07-app-open.png"); time.sleep(3)
record_stop("install2.mp4")
print("DONE",flush=True)
PY
python3 drive.py
ls -lh *.mp4 *.png 2>/dev/null | head -60
