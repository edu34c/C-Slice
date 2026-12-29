#!/bin/bash
echo Making the haxelib and setuping folder in same time...
#haxelib newrepo
echo Installing dependencies...

#Universal
# HaxeFlixel 6.1.0: reconciled fork commit, retaining C-Slice cursor/include.xml changes.
haxelib git flixel https://github.com/edu34c/c-slice-1.0.0-flixel.git 9c529a7b4e1310f29a11edd2d1698051b6f52dce --quiet --skip-dependencies
haxelib git grig.audio https://gitlab.com/haxe-grig/grig.audio.git cbf91e2180fd2e374924fe74844086aab7891666 --quiet --skip-dependencies
haxelib install tink_core 1.26.0
haxelib git flxanimate https://github.com/Psych-Slice/FlxAnimate.git 82a720663f9ed6328d91a727c2b17501d91e3b11 --quiet --skip-dependencies
haxelib git funkin.vis https://github.com/FunkinCrew/funkVis 22b1ce089dd924f15cdc4632397ef3504d464e90 --quiet --skip-dependencies
haxelib git hxcpp https://github.com/Psych-Slice/hxcpp.git 65b851f749a10c1df34f2ef55836bdec67ee81c2 --quiet --skip-dependencies

haxelib git openfl https://github.com/edu34c/openfl.git 99ceb647b3b39f9e059250cdb155e630165a501d --quiet --skip-dependencies
haxelib git lime https://github.com/Psych-Slice/lime-pslice.git c6ed780a33cfc07d3fd2fd7325c1428236bc4b61 --quiet
python3 setup/patch_android_gles.py

haxelib install flixel-addons 3.3.2 --quiet --skip-dependencies
haxelib install flixel-tools 1.5.1 --quiet --skip-dependencies
haxelib install hscript-iris 1.1.3 --quiet 
haxelib install tjson 1.4.0 --quiet 

#Specific
haxelib git hxdiscord_rpc https://github.com/MAJigsaw77/hxdiscord_rpc f9353b9edce10f4605d125dd1bda24ac36898bfb --quiet --skip-dependencies
haxelib git firebase https://github.com/Psych-Slice/firebase.git --quiet
haxelib install hxvlc 2.2.2 --quiet --skip-dependencies
haxelib install extension-haptics 1.0.4 --quiet --skip-dependencies
haxelib git extension-firebase-crashlytics https://github.com/mikolka9144/extension-firebase-crashlytics.git d9e783f83e0c2b15b6ef0770672f677f00e98153 --quiet --skip-dependencies
haxelib install extension-androidtools 2.2.2 --quiet --skip-dependencies
haxelib git linc_luajit https://github.com/Psych-Slice/linc_luajit-mobile.git --quiet
echo Finished!
