#!/bin/bash
set -x
cat > tap.py <<'PY'
import subprocess, sys, time, xml.etree.ElementTree as ET, re
def dump(name="cur.xml"):
    subprocess.run(["adb","shell","uiautomator","dump","/sdcard/ui.xml"],capture_output=True)
    subprocess.run(["adb","pull","/sdcard/ui.xml",name],capture_output=True)
    try: return ET.parse(name)
    except Exception: return None
def center(b):
    m=re.findall(r'\d+',b); x1,y1,x2,y2=map(int,m); return (x1+x2)//2,(y1+y2)//2
def find(texts):
    t=dump()
    if t is None: return None
    for txt in texts:
        for n in t.iter('node'):
            v=(n.get('text') or '')+' '+(n.get('content-desc') or '')
            if txt.lower() in v.lower() and n.get('bounds'):
                x,y=center(n.get('bounds'))
                if 120<y<2280: return (txt,x,y)
    return None
def tap_xy(x,y): subprocess.run(["adb","shell","input","tap",str(x),str(y)]); time.sleep(3)
def tap_text(texts):
    r=find(texts)
    if r: print("TAP",r); tap_xy(r[1],r[2]); return True
    print("NOTFOUND",texts); return False
def tap_search(texts):
    for attempt in range(6):
        r=find(texts)
        if r: print("TAP",r); tap_xy(r[1],r[2]); return True
        subprocess.run(["adb","shell","input","swipe","540","1700","540","700","500"]); time.sleep(2)
    print("NOTFOUND-SEARCH",texts); return False
def switch():
    t=dump()
    if t:
        for n in t.iter('node'):
            if n.get('checkable')=='true' and n.get('checked')=='false':
                x,y=center(n.get('bounds')); tap_xy(x,y); return True
    return False
def shot(name):
    dump(name.replace('.png','.xml'))
    with open(name,'wb') as f: subprocess.run(["adb","exec-out","screencap","-p"],stdout=f)
if __name__=='__main__':
    c=sys.argv[1]
    if c=='tap': tap_text(sys.argv[2:])
    elif c=='search': tap_search(sys.argv[2:])
    elif c=='switch': switch()
    elif c=='shot': shot(sys.argv[2])
PY

# Fresh state: remove app, prepare fallback APK in Downloads
adb uninstall com.zad.dhakireen || true
adb shell mkdir -p /sdcard/Download
adb push zad.apk /sdcard/Download/zad-aldhakireen.apk
adb shell rm -f /sdcard/Download/zad-aldhakireen.apk.crdownload
for pkg in com.android.chrome com.android.browser com.google.android.apps.chrome org.chromium.chrome; do
  adb shell appops set $pkg REQUEST_INSTALL_PACKAGES allow || true
done
adb shell settings put secure install_non_market_apps 1 || true

# Start recording
adb shell screenrecord --time-limit 170 /sdcard/install.mp4 &
sleep 2

# Open download page in device browser
adb shell am start -a android.intent.action.VIEW -d "https://heshamnet28-dotcom.github.io/zad-aldhakireen-app/"
sleep 10
# Browser first-run dialogs if any
python3 tap.py tap "Use without an account" "No thanks" "Accept & continue" "Continue" "متابعة بدون حساب" "لا شكرًا"
sleep 3
python3 tap.py shot page1.png
sleep 3
adb shell input swipe 540 1700 540 700 600; sleep 3
python3 tap.py shot page2.png
adb shell input swipe 540 700 540 1700 600; sleep 3

# Tap download button
python3 tap.py search "تحميل التطبيق" "حمّل التطبيق" "تحميل" "تنزيل" "Download"
sleep 5
python3 tap.py tap "Download anyway" "Keep" "تنزيل على أي حال" "الاحتفاظ" "OK" "موافق"
sleep 3
python3 tap.py shot downloading.png

# Wait for download to finish (new apk in Download, size stable)
for i in $(seq 1 20); do
  adb shell ls -l /sdcard/Download/
  if adb shell ls /sdcard/Download/ | grep -qi '\.apk'; then break; fi
  sleep 3
done
sleep 8
python3 tap.py tap "Open" "فتح"
sleep 4
python3 tap.py shot after-download.png

# If installer not showing, open the APK file directly
python3 tap.py tap "Install" "تثبيت" || true
sleep 3
python3 tap.py shot installer1.png
if ! adb shell dumpsys window windows | grep -qi packageinstaller; then
  adb shell am start -a android.intent.action.VIEW -d "file:///sdcard/Download/zad-aldhakireen.apk" -t "application/vnd.android.package-archive" --grant-read-uri-permission || true
  sleep 5
  python3 tap.py shot installer2.png
fi

# Unknown-sources permission flow if it appears
python3 tap.py tap "Settings" "الإعدادات"
sleep 3
python3 tap.py switch
sleep 2
adb shell input keyevent 4; sleep 3
python3 tap.py shot installer3.png

# Install
python3 tap.py tap "Install" "تثبيت"
sleep 12
python3 tap.py shot installed.png

# Fallback: silent install if UI install failed
if ! adb shell pm list packages | grep -q com.zad.dhakireen; then
  echo "UI install failed, fallback adb install"
  adb install -r zad.apk
  sleep 3
fi

# Open app
python3 tap.py tap "Open" "فتح"
sleep 6
if ! adb shell dumpsys window windows | grep -q com.zad.dhakireen; then
  adb shell monkey -p com.zad.dhakireen -c android.intent.category.LAUNCHER 1
  sleep 8
fi
python3 tap.py shot app-open.png
sleep 4

adb shell pkill -INT screenrecord; sleep 3
adb pull /sdcard/install.mp4 install.mp4 || true
python3 tap.py shot final.png
ls -lh *.mp4 *.png *.xml
