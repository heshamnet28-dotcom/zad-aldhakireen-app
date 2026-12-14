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
    best=None
    for txt in texts:
        for n in t.iter('node'):
            v=(n.get('text') or '')+' '+(n.get('content-desc') or '')
            if txt in v and n.get('bounds'):
                x,y=center(n.get('bounds'))
                if 150<y<2250: return (txt,x,y)
    return None
def tap_xy(x,y): subprocess.run(["adb","shell","input","tap",str(x),str(y)]); time.sleep(3)
def tap_text(texts):
    r=find(texts)
    if r: print("TAP",r); tap_xy(r[1],r[2]); return True
    print("NOTFOUND",texts); return False
def tap_search(texts):
    for attempt in range(5):
        r=find(texts)
        if r: print("TAP",r); tap_xy(r[1],r[2]); return True
        subprocess.run(["adb","shell","input","swipe","540","1700","540","700","500"]); time.sleep(2)
    for attempt in range(5):
        subprocess.run(["adb","shell","input","swipe","540","700","540","1700","500"]); time.sleep(1)
        r=find(texts)
        if r: print("TAP",r); tap_xy(r[1],r[2]); return True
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
adb install -r zad.apk
adb shell pm grant com.zad.dhakireen android.permission.POST_NOTIFICATIONS || true
adb shell pm grant com.zad.dhakireen android.permission.ACCESS_FINE_LOCATION || true
adb shell pm grant com.zad.dhakireen android.permission.ACCESS_COARSE_LOCATION || true
adb shell monkey -p com.zad.dhakireen -c android.intent.category.LAUNCHER 1
sleep 8
python3 tap.py tap "العربية"
python3 tap.py tap "متابعة"
python3 tap.py tap "السماح بتحديد الموقع"
python3 tap.py tap "السماح بالتنبيهات"
python3 tap.py switch
adb shell input keyevent 4
sleep 3
for i in 1 2 3 4 5 6; do python3 tap.py tap "متابعة" "ابدأ" "البدء" "التالي" "إنهاء" "دخول التطبيق"; sleep 1; done
python3 tap.py shot home.png
section () {
  echo "SECTION $1"
  python3 tap.py search "$1" "$2"
  sleep 4
  python3 tap.py shot "sec-$3.png"
  adb shell input swipe 540 1700 540 700 600; sleep 3
  adb shell input swipe 540 1700 540 700 600; sleep 3
  adb shell input keyevent 4; sleep 3
  adb shell monkey -p com.zad.dhakireen -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 2
}
# Part 1
adb shell screenrecord --time-limit 170 /sdcard/part1.mp4 &
sleep 2
sleep 4
adb shell input swipe 540 1700 540 700 600; sleep 3
adb shell input swipe 540 700 540 1700 600; sleep 3
section "المصحف" "القرآن الكريم" mushaf
section "الأذكار" "أذكار" adhkar
section "مواقيت الصلاة" "الصلاة" prayer
sleep 3
adb shell pkill -INT screenrecord; sleep 3
adb pull /sdcard/part1.mp4 part1.mp4 || true
# Part 2
adb shell screenrecord --time-limit 170 /sdcard/part2.mp4 &
sleep 2
section "القبلة" "بوصلة القبلة" qibla
section "المكتبة" "الموسوعة" library
section "الأطفال" "ركن الأطفال" kids
section "أسماء الله" "الأسماء الحسنى" names
section "الإعدادات" "الضبط" settings
sleep 4
adb shell pkill -INT screenrecord; sleep 3
adb pull /sdcard/part2.mp4 part2.mp4 || true
python3 tap.py shot final.png
ls -lh *.mp4 *.png *.xml
