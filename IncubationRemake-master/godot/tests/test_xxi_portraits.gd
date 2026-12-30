extends TestSuite

## Oracle boundary: specification-only. portraits_1218: the officers' new briefing portraits exist only when `--xxi-portraits=`
## names a pack, never without it, and have their own off switch; a missing or unreadable file leaves the 1997 bitmap.

const PORTRAITS = preload("res://game/screens/xxi_portraits.gd")
const PACK: String = "user://portraits1218_pack"


func run(h: TestHarness) -> void:
	h.begin("xxi_portraits", TestHarness.ORACLE_SPEC)
	h.equal("args.none", PORTRAITS.dir_from_args(PackedStringArray(["--hd=x"])), "", "no flag, no pack")
	h.equal("args.pack", PORTRAITS.dir_from_args(PackedStringArray(["--xxi-portraits=a", "--xxi-portraits=b"])), "b",
		"the last one wins")
	h.check("off.portraits", PORTRAITS.is_off(PackedStringArray(["--xxi-off=map,portraits"])), "named off")
	h.check("off.briefing", PORTRAITS.is_off(PackedStringArray(["--xxi-off=briefing"])), "the whole briefing skin is off")
	h.check("off.unrelated", not PORTRAITS.is_off(PackedStringArray(["--xxi-off=menu"])), "menu is not ours")
	var _made: int = DirAccess.make_dir_recursive_absolute(PACK)
	var image: Image = Image.create(30, 40, false, Image.FORMAT_RGB8)
	image.fill(Color(0.3, 0.5, 0.3))
	var _saved: int = image.save_jpg(PACK.path_join("ruther.jpg"), 0.9)
	var pack: RefCounted = PORTRAITS.new()
	pack.call("open", PACK)
	h.equal("pack.count", pack.call("count"), 1, "only the file present is taken (reich.jpg is absent)")
	var got: Texture2D = pack.call("portrait", "Ruther")
	h.check("pack.ruther_any_case", got != null and got.get_width() == 30 and got.get_height() == 40, "Ruther found, 30x40")
	h.check("pack.reich_missing", pack.call("portrait", "Reich") == null, "no file: the bitmap stays")
	h.check("pack.other_name", pack.call("portrait", "Simon") == null, "only the two officers")
