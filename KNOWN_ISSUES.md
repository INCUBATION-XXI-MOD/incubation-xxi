# Known issues

This list comes from the last test build (QA06, 29 December 2026), which used the full XXI
graphics packs. Those packs are not in this repository, so without them many of the picture
issues below will look different or will not appear.

## Not proven
- Nobody has shown that the campaign can be finished. The test driver never won mission C103, and missions from C104 on and both endings were not checked by normal play.
- Combat can stall for up to about half a second, mostly right after a movement playback.
- 8 of the 18 fixture files of the automated tests are missing, so some tests fail or are skipped.

## Controls and screens
- To take several soldiers off with the same remove cross, leave half a second between clicks.
- A click on a soldier's body can miss; click the floor square under the soldier.
- The first load of a mission is long (about 45 seconds on the test PC); later loads take a few seconds.
- The enemy turn cannot be shortened.
- F9 is quick load and does not ask first.

## Pictures
- Soldiers partly hidden at the start of mission 142.
- Some maps are dark, especially 102-104, 154, 155, 157, 162, 173 and S_070.
- Plain or thin-looking floors and walls on maps 162, 163, 173 and 174; maps 156 and 161 are better but still simple.
- In the enemy turn some views are very dark or show no unit, especially indoors (for example map 117).
- On map 122 the camera can leave the squad out of the picture.
- The bomber fly-by and the paratroop drop are hard to read.
- Alien figures look soft and toy-like, soldier poses look stiff and the soldier armour looks like plastic.
- The tower in the foreground of the campaign map is pixelated.
- The hit-chance marker can cover the alien you aim at.
- The briefing screen can show an opening picture that does not match the mission.
- A message can read "1 experience points".
- Textures and interface parts that have no replacement show the original detail, read from your own copy.
- Weak views or scenery on maps 106, 115, 116, 151, 167 and S_072.
- Some flat roofs look like black slabs (for example mission 110).
- The city behind the maps looks like a flat backdrop.
- Shot effects (muzzle flash, smoke, tracers) are simple.
- Some Bratt and Rutherford weapons still use the earlier figure.

## Not done yet
- Soldiers with the same name have no distinguishing number.
- The soldier armour look was not improved.
- The briefing's "Location" picture is general artwork of the place, not the mission's real opening view.
- The deploy hint and the digit 5 in the action circle are unchanged.
