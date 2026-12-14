#!/bin/bash
set -x
cat > tap.py <<'PY'
import subprocess, sys, time, xml.etree.ElementTree as ET, re
def dump(name):
    subprocess.run(["adb","shell","uiautomator","dump","/sdcard/ui.xml"],capture_output=True)
    subprocess.run(["adb","pull","/sdcard/ui.xml",name],capture_output=True)
    try: return ET.parse(name)
    except Exception: return None
def center(bounds):
    m=re.findall(r'\d+',bounds); x1,y1,x2,y2=map(int,m); return (x1+x2)//2,(y1+y2)//2
def tap_text(texts, name="cur.xml"):
    t=dump(name)
    if t is None: return False
    for txt in texts:
        for n in t.iter('node'):
            v=(n.get('text') or '')+' '+(n.get('content-desc') or '')
            if txt in v and n.get('bounds'):
                x,y=center(n.get('bounds'))
                print("TAP",txt,x,y); subprocess.run(["adb","shell","input","tap",str(x),str(y)]); time.sleep(3); return True
    print("NOTFOUND",texts); return False
def tap_switch(name="cur.xml"):
    t=dump(name)
    if t is None: return False
    for n in t.iter('node'):
        if n.get('checkable')=='true' and n.get('checked')=='false':
            x,y=center(n.get('bounds')); print("SWITCH",x,y)
            subprocess.run(["adb","shell","input","tap",str(x),str(y)]); time.sleep(2); return True
    return False
def shot(name):
    with open(name,'wb') as f: subprocess.run(["adb","exec-out","screencap","-p"],stdout=f)
if __name__=='__main__':
    cmd=sys.argv[1]
    if cmd=='tap': tap_text(sys.argv[2:])
    elif cmd=='switch': tap_switch()
    elif cmd=='dump': dump(sys.argv[2]); shot(sys.argv[2].replace('.xml','.png'))
PY
adb install -r zad.apk
adb shell pm grant com.zad.dhakireen android.permission.POST_NOTIFICATIONS || true
adb shell pm grant com.zad.dhakireen android.permission.ACCESS_FINE_LOCATION || true
adb shell pm grant com.zad.dhakireen android.permission.ACCESS_COARSE_LOCATION || true
adb shell monkey -p com.zad.dhakireen -c android.intent.category.LAUNCHER 1
sleep 8
python3 tap.py dump s0.xml
python3 tap.py tap "العربية"
python3 tap.py tap "متابعة"
python3 tap.py dump s1.xml
python3 tap.py tap "السماح بتحديد الموقع"
python3 tap.py dump s2.xml
python3 tap.py tap "السماح بالتنبيهات"
python3 tap.py dump s3.xml
python3 tap.py switch
python3 tap.py dump s4.xml
adb shell input keyevent 4
sleep 3
for i in 5 6 7 8 9 10 11 12; do python3 tap.py dump s$i.xml; python3 tap.py tap "متابعة" "ابدأ" "البدء" "التالي" "إنهاء" "تم" "دخول التطبيق" || true; sleep 2; done
python3 tap.py dump home1.xml
adb shell input swipe 540 1700 540 700 600
sleep 3
python3 tap.py dump home2.xml
adb shell input swipe 540 1700 540 700 600
sleep 3
python3 tap.py dump home3.xml
ls -lh
git config user.email "tour@local"; git config user.name "tour"
git checkout -B tour-result
git add -f *.png *.xml *.mp4 2>/dev/null || true
git commit -m "Tour result $(date +%s)" || true
git push -f origin tour-result || true
