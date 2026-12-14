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
        if v and n.get('bounds'): out.append((v,n.get('bounds'),n.get('class') or ''))
    return out
def screen_texts():
    return [v for v,b,c in nodes(dump())]
def has(*subs):
    ts=screen_texts()
    return any(s in t for s in subs for t in ts)
def find(texts,ymin=120,ymax=2280,exact=False):
    t=dump()
    for txt in texts:
        for v,b,c in nodes(t):
            ok = (v.strip()==txt) if exact else (txt.lower() in v.lower())
            if ok:
                x,y=center(b)
                if ymin<y<ymax: return (txt,v,x,y)
    return None
def tap(x,y,wait=2.0):
    print("TAPXY",x,y,flush=True); sh("adb","shell","input","tap",str(x),str(y)); time.sleep(wait)
def swipe_up(wait=1.1): sh("adb","shell","input","swipe","540","1750","540","800","450"); time.sleep(wait)
def swipe_down(wait=1.1): sh("adb","shell","input","swipe","540","800","540","1750","450"); time.sleep(wait)
def back(wait=1.5): sh("adb","shell","input","keyevent","4"); time.sleep(wait)
def tap_text(texts,wait=2.2,scrolls=2,label="",exact=False):
    for i in range(scrolls+1):
        r=find(texts,exact=exact)
        if r: print("TAP",label,r,flush=True); tap(r[2],r[3],wait); return True
        if i<scrolls: swipe_up()
    print("NOTFOUND",label,texts,flush=True); shot(f"missing-{label}.png"); return False
def record_start(name,limit=178):
    subprocess.Popen(["adb","shell","screenrecord","--time-limit",str(limit),f"/sdcard/{name}"])
    time.sleep(1.2)
def record_stop(name):
    sh("adb","shell","pkill","-INT","screenrecord"); time.sleep(3)
    sh("adb","pull",f"/sdcard/{name}",name)

print("PACKAGES",sh("adb","shell","pm","list","packages").stdout,flush=True)
sh("adb","uninstall","com.zad.dhakireen")
print(sh("adb","install","-r","zad.apk").stdout,flush=True)
for p in ["POST_NOTIFICATIONS","ACCESS_FINE_LOCATION","ACCESS_COARSE_LOCATION"]:
    sh("adb","shell","pm","grant","com.zad.dhakireen",f"android.permission.{p}")

# ---------- VIDEO 1: tour ----------
record_start("tour3min.mp4",178)
sh("adb","shell","monkey","-p","com.zad.dhakireen","-c","android.intent.category.LAUNCHER","1")
time.sleep(6); shot("01-start.png")

# onboarding state machine
for i in range(14):
    ts=screen_texts(); joined=" | ".join(ts)
    print("ONBOARD",i,joined[:300],flush=True)
    shot(f"04-onboard{i}.png")
    if "اختر اللغة" in joined:
        tap(542,1092,1.5); tap_text(["متابعة"],wait=2.5,scrolls=0,label="lang-next"); continue
    if "السماح بتحديد الموقع" in joined:
        tap_text(["السماح بتحديد الموقع"],wait=3,scrolls=0,label="loc"); continue
    if "السماح بالتنبيهات" in joined:
        tap_text(["السماح بالتنبيهات"],wait=3,scrolls=0,label="notif"); continue
    if "Alarms" in joined or "المنبهات" in joined or "reminders" in joined:
        tap(950,1072,2); back(2.5); continue
    if "حدد الجنس" in joined or "أخي المسلم" in joined:
        tap_text(["أخي المسلم"],wait=1.5,scrolls=0,label="gender")
        tap_text(["متابعة"],wait=2.5,scrolls=0,label="gender-next"); continue
    if "اكتب اسمك هنا" in joined or "كيف نناديك" in joined:
        tap(540,1586,1.8)
        # type Hesham via keyevents H E S H A M
        for k in ["36","33","47","36","29","41"]:
            sh("adb","shell","input","keyevent",k); time.sleep(0.35)
        time.sleep(1); shot("04-name-typed.png")
        if not has("Hesham"):
            sh("adb","shell","input","text","Hesham"); time.sleep(1); shot("04-name-typed2.png")
        back(1.2)  # hide keyboard
        tap(544,1883,3)  # متابعة
        if has("كيف نناديك"):
            tap(541,1993,3)  # تخطي
        continue
    if "الرئيسية" in joined and "الأذكار" in joined and "متابعة" not in joined:
        break
    if tap_text(["ابدأ الاستخدام","ابدأ","متابعة","التالي","حفظ","إنهاء","دخول التطبيق","تخطي"],wait=2.5,scrolls=0,label=f"onboard{i}"):
        continue
    break
time.sleep(2); shot("05-home.png"); swipe_up(1.8); swipe_down(1.2)
tap(972,2200,2)  # الرئيسية

# 1) Adhkar -> morning -> kursi counter
tap(756,2200,2.5); shot("06-adhkar.png")
if not tap_text(["أذكار الصباح"],wait=2.5,scrolls=1,label="morning"):
    tap(930,430,2.5)
shot("07-morning.png")
tap_text(["آية الكرسي","الكرسي"],wait=2,scrolls=4,label="kursi")
shot("08-kursi.png")
for _ in range(3): tap(540,1780,1.0)
swipe_up(1.8)
for _ in range(2): tap(540,1780,1.0)
shot("09-counter.png"); back(1.5); tap(972,2200,2)

# 2) Library -> prophets, hadith
tap(324,2200,2.5); shot("10-library.png")
tap_text(["الأنبياء","قصص الأنبياء"],wait=2.5,scrolls=1,label="prophets")
shot("11-prophets.png"); tap(540,700,2.5); shot("12-prophet-item.png"); swipe_up(1.8)
back(1.5); back(1.5); tap(324,2200,2)
tap_text(["أحاديث","الأحاديث"],wait=2.5,scrolls=2,label="hadith")
shot("13-hadith.png"); tap(540,700,2.5); shot("14-hadith-item.png"); swipe_up(1.8)
back(1.5); tap(972,2200,2)

# 3) Mushaf
tap(540,2200,2.5); shot("15-mushaf.png")
tap_text(["الفاتحة","البقرة"],wait=2.5,scrolls=1,label="surah")
shot("16-surah.png"); swipe_up(2); back(1.5); tap(972,2200,2)

# 4) Tools: audio/radio
tap(108,2200,2.5); shot("17-tools.png")
tap_text(["الصوتيات"],wait=2.5,scrolls=1,label="audio")
shot("18-audio.png")
tap_text(["الإذاعة","بث مباشر","راديو","المكتبة الصوتية"],wait=2.5,scrolls=2,label="radio")
shot("19-radio.png"); time.sleep(1.5); back(1.5); back(1.5); tap(108,2200,2)

# salawat + tasbih (search in tools, scroll)
tap_text(["الصلاة على النبي","الصلاة على رسول"],wait=2.5,scrolls=3,label="salawat")
shot("20-salawat.png")
for _ in range(3): tap(540,1500,0.9)
shot("21-salawat-counter.png"); back(1.5); tap(108,2200,2)
tap_text(["التسبيح","السبحة"],wait=2.5,scrolls=3,label="tasbih")
shot("22-tasbih.png")
for _ in range(4): tap(540,1500,0.8)
back(1.5); tap(108,2200,2)

# settings -> salawat notifications
tap_text(["الإعدادات"],wait=2.5,scrolls=2,label="settings")
shot("23-settings.png"); swipe_up(1.8)
tap_text(["إشعارات الصلاة على النبي","الصلاة على النبي","إشعارات"],wait=2.5,scrolls=3,label="salawat-notif")
shot("24-salawat-notif.png"); swipe_up(1.8); shot("25-final.png")
record_stop("tour3min.mp4")

# ---------- VIDEO 2: download + install ----------
sh("adb","uninstall","com.zad.dhakireen")
sh("adb","shell","mkdir","-p","/sdcard/Download")
sh("adb","push","zad.apk","/sdcard/Download/zad-aldhakireen.apk")
for pkg in ["com.android.chrome","org.chromium.webview_shell","com.google.android.documentsui","com.android.documentsui","com.google.android.packageinstaller","com.android.packageinstaller"]:
    sh("adb","shell","appops","set","--uid",pkg,"REQUEST_INSTALL_PACKAGES","allow")
record_start("install2.mp4",150)
sh("adb","shell","am","start","-a","android.intent.action.VIEW","-d","https://heshamnet28-dotcom.github.io/zad-aldhakireen-app/")
time.sleep(7); shot("i01-page.png"); swipe_up(2.2); shot("i02-steps.png"); swipe_up(2.2); swipe_down(1.2); swipe_down(1.2); swipe_down(1.2)
r=None; t=dump()
for v,b,c in nodes(t):
    if "حمّل التطبيق" in v or "حمل التطبيق" in v:
        x,y=center(b)
        if y>700: r=(x,y)
if r: tap(r[0],r[1],4)
else: tap_text(["حمّل التطبيق","حمل التطبيق"],wait=4,scrolls=0,label="download-btn")
shot("i03-downloading.png")
tap_text(["Download anyway","Keep","تنزيل على أي حال","الاحتفاظ"],wait=3,scrolls=0,label="keep")
time.sleep(4); shot("i04-after-download.png")
# open Downloads in Files app and tap the apk (real installer UI)
sh("adb","shell","am","start","-a","android.intent.action.VIEW","-d","content://com.android.externalstorage.documents/root/primary","-t","vnd.android.document/root")
time.sleep(3); shot("i05-files.png")
tap_text(["Download","التنزيلات","Downloads"],wait=2.5,scrolls=1,label="downloads-folder")
shot("i06-downloads.png")
tap_text(["zad-aldhakireen.apk","zad-aldhakireen"],wait=4,scrolls=1,label="apk-file")
shot("i07-installer.png")
# unknown-source gate if present
if has("Allow from this source","السماح من هذا المصدر","Install unknown apps"):
    tap_text(["Settings","الإعدادات"],wait=2.5,scrolls=0,label="unknown-settings")
    tap(950,700,2); back(2.5); shot("i07b-allowed.png")
tap_text(["Install","تثبيت"],wait=9,scrolls=0,label="install-btn")
shot("i08-installed.png")
if not tap_text(["Open","فتح"],wait=5,scrolls=0,label="open-btn"):
    if "com.zad.dhakireen" not in sh("adb","shell","pm","list","packages","com.zad.dhakireen").stdout:
        print("FALLBACK silent install",flush=True); sh("adb","install","-r","zad.apk")
    sh("adb","shell","monkey","-p","com.zad.dhakireen","-c","android.intent.category.LAUNCHER","1"); time.sleep(6)
shot("i09-app-open.png"); time.sleep(2.5)
record_stop("install2.mp4")
print("DONE",flush=True)
PY
python3 drive.py
ls -lh *.mp4 *.png 2>/dev/null | head -60
