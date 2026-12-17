"""Relink the unchanged Godot host with the app's bounded haptic cancellation adapter."""
from pathlib import Path
import subprocess, re
root=Path(__file__).resolve().parents[2]
build=root/'build/oct08-update/native'
build.mkdir(parents=True,exist_ok=True)
sdk=subprocess.check_output(['xcrun','--sdk','iphoneos','--show-sdk-path'],text=True).strip()
subprocess.run(['xcrun','clang','-arch','arm64','-isysroot',sdk,'-miphoneos-version-min=15.0','-fobjc-arc','-c',str(root/'tools/ios/SpaceWarpHaptics.m'),'-o',str(build/'SpaceWarpHaptics.o')],check=True)
old=root/'build/ios-testing/AlienInvasion.app/AlienInvasion'
deps=subprocess.check_output(['otool','-L',str(old)],text=True)
frameworks=sorted(set(re.findall(r'/System/Library/Frameworks/(\w+)\.framework/',deps)))
cmd=['xcrun','clang++','-arch','arm64','-isysroot',sdk,'-miphoneos-version-min=15.0','-ObjC','-Wl,-dead_strip',str(build/'SpaceWarpHaptics.o'),str(root/'build/ios/AlienInvasion.xcframework/ios-arm64/libgodot.a'),str(root/'build/ios-derived/Build/Products/Debug-iphoneos/libMoltenVK.a'),'-L/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/iphoneos','-L'+sdk+'/usr/lib/swift','-lswiftCore','-lc++','-lz','-liconv','-lresolv','-o',str(build/'AlienInvasion')]
objects=root/'build/ios-derived/Build/Intermediates.noindex/AlienInvasion.build/Debug-iphoneos/AlienInvasion.build/Objects-normal/arm64'
cmd += [str(p) for p in objects.glob('dummy-*.o')]
for f in frameworks:cmd+=['-framework',f]
subprocess.run(cmd,check=True)
print(build/'AlienInvasion')
