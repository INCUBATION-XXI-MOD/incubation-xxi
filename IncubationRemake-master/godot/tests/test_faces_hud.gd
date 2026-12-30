extends TestSuite

## Stock faces of the XXI HUD (`s1`..`s8`): Bratt is fixed, a squad never shares a face.
## Oracle boundary: **specification-only** (the remake's own presentation).


func run(h: TestHarness) -> void:
	h.begin("faces_hud", TestHarness.ORACLE_SPEC)
	h.check("faces.bratt_fixed", XxiHudSkin.face_for("Bratt", XxiHudSkin.BRATT_TYPE, ["s1"]) == "s1")
	var taken: Array = []
	for i: int in 7:
		var face: String = XxiHudSkin.face_for("Soldier", 1, taken)
		h.check("faces.free_%d" % i, face != "s1" and not taken.has(face))
		taken.append(face)
	h.check("faces.full_squad_still_gets_one", taken.has(XxiHudSkin.face_for("Extra", 1, taken)))
	h.check("faces.stable", XxiHudSkin.face_for("Ann", 1, []) == XxiHudSkin.face_for("Ann", 1, []))
