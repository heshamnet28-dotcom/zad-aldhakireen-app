#!/bin/bash
set -x
adb install -r zad.apk
adb shell pm grant com.zad.dhakireen android.permission.POST_NOTIFICATIONS || true
adb shell pm grant com.zad.dhakireen android.permission.ACCESS_FINE_LOCATION || true
adb shell pm grant com.zad.dhakireen android.permission.ACCESS_COARSE_LOCATION || true
adb shell monkey -p com.zad.dhakireen -c android.intent.category.LAUNCHER 1
sleep 8
adb shell input tap 542 1092
sleep 2
adb shell input tap 540 1880
sleep 3
adb shell input tap 541 1969
sleep 4
for i in 1 2 3 4 5 6 7 8; do adb exec-out screencap -p > step$i.png; adb shell uiautomator dump /sdcard/ui$i.xml; adb pull /sdcard/ui$i.xml ui$i.xml; adb shell input tap 540 1969; sleep 3; done
adb exec-out screencap -p > final.png
adb shell uiautomator dump /sdcard/uifinal.xml; adb pull /sdcard/uifinal.xml uifinal.xml
ls -lh
