class_name XxiFx
extends Node3D

## Modern hit, wound and death effects -- the `--xxi-fx` layer of the 21st Century Edition (iteration 2,
## Sprint 20; iteration 3, Sprint 25).
##
## **Iteration 3** (Sprint 25) changes the approach where iteration 2's look failed:
## * **Blood lies in the floor**, not on it: on a material-set floor (`--xxi-mat`) the pools and splats go into
##   a table the floor shader reads ([constant GLOBAL_POOLS], `xxi_fx_pools.gdshaderinc`), so they take the
##   floor's own water response -- its lamps' streaks and the reflection pass -- over a dark heart and a lighter
##   rim, grow over about a second and dry to a matte stain. Without a material-set floor they are drawn as
##   iteration 2's marks.
## * **Light pulses** at the muzzle (one a round, from the cartridge case the round throws) and at the impact,
##   wider and longer; they no longer drive [XxiLighting]'s shadowed weapon-fire light
##   ([method EffectLights.pool_top]), so they cost no shadowed slot.
## * **A marine hit** is a directional burst sized for the game camera: a hot flash, bright streaks that fall and
##   skip, dark armour flecks, glowing fragments, and a scorch on the armour's hit side for a moment.
## * **Casings** fly the record's own arc as a lit brass body, land, glint once and lie a few seconds.
## * **Creature death shards** (the 1997 `A_SPLAT*` and species pieces) are left out of the picture
##   ([method BlobModels.set_hidden]; a dark wet re-skin still read as faceted cards), and the game's own
##   cartridge cases are drawn as lit brass ([method BlobModels.set_skin]) -- records and timing untouched.
##
## **Sprint 67** (qa/sprint67/NOTES.md) adds two parts, each switched off by `--xxi-off=` ([XxiLighting]'s
## names), which then leaves the picture exactly as iteration 3 drew it:
## * `fxblood` -- **the game's own blood cards drawn as blood.** In the lit hall the 1997 `A_BLUT*` cards took
##   the hit's light pulse in full and read as a salmon-pink cloud. While the layer is on they are left out of
##   the picture ([method BlobModels.set_hidden]) and every live card record is drawn instead as the layer's
##   liquid -- a droplet with a few satellites and a faint mist, lit and capped as its other droplets are --
##   at the record's own position, frame by frame, for exactly the record's life ([method _draw_cards]). When a
##   record dies in the air its droplet falls on and may leave a speck (purely visual; nothing waits on it).
## * `fxmuzzle` -- **a muzzle flash per round.** Each round whose cartridge case the game throws gets, at the
##   case's own delay: a short directional flash at the muzzle (a forward streak and two side petals, one game
##   tick long), a few sparks thrown forward and a wisp of smoke that lingers ([method _muzzle]). The direction
##   is the round's own (the case is thrown square to it, `BlobPrograms.tracer_bullet`).
## Both draw from their own generator ([member _rng2]), so the iteration-3 effects draw exactly the values they
## drew before, whichever of the two is on.
##
## **Sprint 68** (qa/sprint68/NOTES.md) adds four more parts, each off with `--xxi-off=`, which then leaves the
## picture exactly as sprint 67 drew it; they draw from a third generator ([member _rng3]):
## * `fximpact` -- **a round's impact.** The puff the game's tracer leaves where it ends (a standing zoom bob of
##   the anim sheet's row 1, up to two metres across: the "round orange fireball" of the sprint 67 board) is left
##   out of the picture and its halo with it, its light kept ([member _hidden], [member _halo_gain]); the layer
##   draws a short white-hot core, a few sparks thrown on along the round's own heading (its tracer's) and a wisp
##   of smoke instead, and -- where a creature was just hit -- some of the creature's blood in place of the sparks.
##   A creature hit ([constant HIT_BLOOD]) adds a short bright core on the body and a dense dark spray thrown away
##   from the shooter ([method _hit_spray]).
## * `fxdeath` -- **a creature's death** as its own matter: a dark mist that hangs and thins, fragments thrown up
##   that tumble and fall, heavy drops, and one more stain under the body that stays ([method _death_burst]).
## * `fxclose` -- **the muzzle at close range.** The game's five muzzle puffs of a burst (drawn dimmed since
##   sprint 67) and their halos fade with the camera's nearness, and the layer's own flash is held down in size
##   and peak there, so at the closest zoom the flash no longer floods the picture ([method _close_gain]). At the
##   game camera's distance nothing changes.
## * `fxtracer` -- **the shot in flight.** The game's tracer streak (`A_LINE5`, one tick long) is left out of the
##   picture and drawn as a glowing tracer: a hot head running from where the record is born to where it ends,
##   over exactly the record's life, with a trail back towards the muzzle, which then fades in a few frames
##   ([method _draw_tracer]; purely visual, nothing waits on it).
##
## **Sprint 80** (qa/sprint80/NOTES.md) makes the fight read at the game camera (a unit about 75 pixels tall) with
## five more parts, each off with `--xxi-off=`, which then leaves the picture exactly as sprint 68 drew it; what they
## draw at random comes from a fourth generator ([member _rng4]):
## * `fxreach` -- **sizes tied to the camera's distance.** The sparks, the cores and flashes, the drops, the
##   fragments, the spurts and jets, the tracer's width and the layer's own muzzle flash are drawn larger in the
##   world the farther the camera is, so they keep a readable size on screen ([method reach_level]: exactly 1 up to
##   [constant REACH_NEAR] metres, so the closest zoom keeps sprint 68's look; bounded by [constant REACH_MAX]).
##   Drawing only: nothing thrown, timed or drawn at random changes.
## * `fxglow` -- **light on the surroundings.** A short light lies on the floor under a round's muzzle, a round's
##   impact, a creature hit and a creature's death (an additive disc on the floor, [constant P_GROUND]); the hit's
##   and the death's light pulses are stronger and reach the bodies there (the shooter, the target).
## * `fxburst` -- **the hit and the death that read.** A hit throws jets of the creature's blood away from the
##   shooter, longer than a cell at the game camera ([method _hit_jets]); a death adds a short flash on the body,
##   heavier chunks that fall and stain, and a wide stain round the body ([method _death_flash]).
## * `fxtrail` -- **the round's path.** Once a tracer's head is home, an afterglow lies along the whole path from
##   the muzzle and fades ([constant P_AFTER]; purely visual, nothing waits on it).
## * `fxnear` -- **the muzzle at the closest zoom.** The game's muzzle puffs of a burst go to nothing near the
##   camera (sprint 68 only dimmed them) and the layer's flash is drawn fuller there: a hot volume, a cone of
##   streaks and a larger core ([method _draw_muzzle]).
##
## **Sprint 81** (qa/sprint81/NOTES.md) closes the effects' round with three more parts, each off with `--xxi-off=`,
## which then leaves the picture exactly as sprint 80 drew it; what they draw at random comes from a fifth generator
## ([member _rng5]):
## * `fxblank` -- **a shot from beside the creature.** The game draws no tracer and no impact there: the muzzle and
##   the strike become one short event -- a white-hot bolt from the muzzle to the creature's near side, a light lying
##   on the floor between the two bodies, one short strong pulse on both and a spray that leaves the creature's far
##   side and lands beyond it ([method _point_blank]).
## * `fxpeak` -- **a death that does not blow out.** The death's flash is drawn no larger than its own size and eased
##   with the camera's distance, so the body and the burst stay readable at the game camera; the afterglows of a
##   burst together are no brighter than one, and they are held down near the camera.
## * `fxrest` -- **the aftermath with form.** The blood in the floor has an uneven edge, a darker core and a thin rim
##   (its meniscus) that takes the hall's cold light, so it reads on a dark floor; a few of the death's chunks stay
##   lying where they land as fragments ([constant M_LUMP]), for as long as the stain does.
##
## **Presentation only, and added on top.** The game's own effects keep playing as they do: this node only
## *watches* the effect pool's records as [BlobSprites] draws them, recognises the births that mean "a
## creature was hit", "a marine was hit", "a unit died" and "a cartridge case was thrown" from the creators'
## own signatures (docs/42 section 4.8, docs/28 section 7.6), and adds its own particles, floor marks and light
## pulses beside them. It writes nothing back: not to the pool, not to [World], not to a save. What it changes of
## the game's own picture, while it is on: how bright a marine hit's white puffs are drawn (see [constant
## MUTE]), so the armour's sparks are not hidden under them; the death debris left out and the cartridge cases
## drawn as lit brass (iteration 3, [constant SHARD_PREFIXES], [constant CASE_PREFIX]). The records themselves
## are untouched.
##
## * **Never the gameplay generator.** Every random number comes from [member _rng], a private
##   [RandomNumberGenerator] with a fixed seed -- not [member World.rng], not the pool's [IncRandom]
##   (docs/92 section 10.3) -- and **every value is drawn when an event is played**, never while it
##   animates, so the same events look the same whatever the frame rate.
## * **Never saved, never hashed.** Nothing here is reachable from `core/`.
## * **Off unless asked, and only in ENHANCED.** [method requested] reads the command line; [BlobSprites]
##   creates this node only then, and [method set_active] switches it on only for the ENHANCED preset.
##
## **What triggers what** (the signatures are the creators' own, not guesses):
## | Birth | Creator | Meaning here |
## |---|---|---|
## | 12 x kind 17, class 0 (`A_BLUT4`), slow | `BloodFlood` mode 0 | hit on a creature |
## | 15 / 35 x kind 17, or 30 x kind 17/43 life 15 | `BloodFlood` modes 1, 2; `death_blood_burst` | creature death |
## | 12 x kind 60, row 5 (grey puff), slow | `BloodFlood` mode 0, bloodless | hit on a player's unit |
## | 15 / 35 x kind 60 row 5; kind 59 row 1 life 20 | modes 1, 2; `death_puff` | death of a player's unit |
## | 4 x kind 50, row 1, slow | `0x00421360` mode 0 | hit on a large creature |
## | kind 11, class 0, life 20 (`A_CASE`) | the burst and tracer creators | a cartridge case thrown |
##
## **The colours are the game's own, read from the cache's originals** (never from an `--hd` page, project
## rule 4): the blood is the mean lit texel of the page `A_BLUT4` is textured with, a casing that of `A_CASE`'s
## page, the large creatures' spray, the sparks and the smoke are anim tiles, as [EffectLights] reads them. A
## colour that cannot be read skips the effects that need it, with one named warning -- never a stand-in.
##
## **What it needs from the mission is handed over explicitly** ([method bind]): the floor height of a cell,
## the colours, the game's turn counter (marks age with the turns) and the mission's [EffectLights] (the light
## pulses). [method bind_host] does that once for the real game through the host's public read-only accessors
## (`floor_metres`, `shown_turn`, `effect_atlas`, `prototype_page`, `is_mission_cloud`,
## `mission_effect_lights`, and since iteration 3 `prototype_faces`, `floor_takes_pools`,
## `mission_effect_models` in `main.gd`).

const FLAG: String = "--xxi-fx"

const HIT_BLOOD: int = 0
const HIT_ARMOUR: int = 1
const DEATH_BLOOD: int = 2
const DEATH_ARMOUR: int = 3
const CASING: int = 4
## Sprint 301: an explosion (`aBlob_CreateFireExplosion`).
const EXPLOSION: int = 5

## docs/42 section 4.8.1 -- the signatures. `BloodFlood` writes 12 records in mode 0, 15 in mode 1 and 35 in
## mode 2; the large spray 4, 15 and 35; `death_blood_burst` 30 of life 15; `death_puff` one.
const CARD_KINDS: Array[int] = [17, 43]
const PUFF_KIND: int = 60
const PUFF_ROW: int = 5
const DEATH_PUFF_KIND: int = 59
const DEATH_PUFF_ROW: int = 1
const DEATH_PUFF_LIFE: int = 20
const LARGE_KIND: int = 50
const LARGE_ROW: int = 1
const HIT_COUNT: int = 12
const LARGE_HIT_COUNT: int = 4
const SPRAY_DEATH_COUNTS: Array[int] = [15, 35]
const BURST_COUNT: int = 30
const BURST_LIFE: int = 15
## docs/28 section 7.2's kind 11, the ejected cartridge case, written with life `0x14` by the burst and tracer
## creators (`BlobPrograms.CASING_KIND`); it falls by `0x64` units per tick, every tick.
const CASE_KIND: int = 11
const CASE_LIFE: int = 20
const CASE_FALL: int = 100
## A case that has not come down after this many ticks (three seconds) is not placed.
const CASE_TICKS: int = 60
## **Told apart by the vertical speed.** Mode 0 draws `vz` in `[100, 120)` and adds `d_z`, the direction's
## vertical term times 160, which is small on level ground and at most 160 across a storey; modes 1 and 2
## draw `[100, 500)`. A run of twelve records all at or under this is a hit (a death's run does that with
## probability under 1e-4), and it is how two hits in one frame, one after the other in the pool, are told
## from one death. Measured: a mode-0 group's mean `vz` is 109, a mode-1 group's 274.
const HIT_VZ_MAX: int = 280
## A second death within this many metres of one already recognised in the frame is the same death
## (`death_puff` and a mode-2 spray both fire for one marine).
const SAME_DEATH_METRES: float = 3.0

## Floor marks: scorches and chips have one budget, the specks a landing droplet leaves another, the spent
## casings a third and (iteration 3) the pools and splats a fourth, so a busy fight's specks cannot push the
## pools off the floor. An evicted mark
## fades out over [constant FADE_OUT] seconds rather than vanishing. Iteration 2 keeps fewer and larger ones:
## the floor tells the fight's story without covering the deck.
const MAX_MARKS: int = 48
const MAX_SPECKS: int = 96
const MAX_CASINGS: int = 24
## Iteration 3: the blood that lies in the floor (pools and splats) has a budget of its own; the floor table is
## wider ([constant POOL_TABLE], `XXI_POOL_LIMIT` in xxi_fx_pools.gdshaderinc), so the pools evicted last keep
## their row while they fade out.
const MAX_POOLS: int = 24
## Sprint 305: the fragments an explosion throws (three explosions' worth), so they evict only each other.
const MAX_BLAST_LUMPS: int = 48
const POOL_TABLE: int = 32
const FADE_OUT: float = 3.0
## A spent casing lies this long (age clock) before it fades: a few seconds of a fight.
const CASING_SECONDS: float = 8.0
## The floor table of the pools (see xxi_fx_pools.gdshaderinc for its rows) and its count, global because the
## material-set floor and its reflection pass read them; the count is 0 unless this layer is on.
const GLOBAL_POOLS: StringName = &"xxi_fx_pools"
const GLOBAL_POOL_COUNT: StringName = &"xxi_fx_pool_count"
const POOL_ROWS: int = 4
## The models the layer takes out of the picture while it is on: the death debris of docs/42 section 4.8 (the
## splats `aBlob_CreateFlyingDebris` throws, and the species pieces of types 50, 51 and 56). Re-skinned as dark
## wet chitin they still read as flat, faceted cards at the game camera (qa/sprint25/NOTES.md), so the droplets,
## the trailing blood cards and the stain carry the death instead.
const SHARD_PREFIXES: PackedStringArray = ["A_SPLAT", "A_50", "A_51", "A_56"]
## Sprint 67 (`fxblood`): the cards the blood creators throw (kind 17 and 43, `A_BLUT4`, which kind 17 turns into
## `A_BLUT5` and `A_BLUT6` as it ages), the ones the layer draws itself. The trailing cards of the death debris
## (`A_BLUT1`-`3`, [constant BlobPrograms.BLOOD_TRAIL]) are not these and stay the game's.
const CARD_MODELS: PackedStringArray = ["A_BLUT4", "A_BLUT5", "A_BLUT6"]
## And the game's own cartridge cases in flight, drawn as lit brass (their page's colour as a metal).
const CASE_PREFIX: String = "A_CASE"
## The four markers round the selected unit, drawn as own chevrons while the layer is on.
const ARROW_PREFIX: String = "A_ARROW"
## A turn the game plays ages every mark by this many seconds of the age clock, so the floor dries with the
## game's turns (the mark shaders' wet and dry times are in these units: wet for about a turn, dry by seven).
const TURN_SECONDS: float = 60.0
## Twelve events at once, each of the larger kind, throw about 60 particles: this is that with margin.
const MAX_PARTICLES: int = 720
## 3 cm over the cell's floor: the nearest that does not flicker against the map's depth at the game camera's
## 25-40 m (checked on the frames in `qa/fx_proto`).
const MARK_LIFT: float = 0.03
## A stain fills about 55 % of its quad (the shader's ragged edge sits inside it), so the quad is this much
## bigger than the stain the effect asks for.
const MARK_QUAD: float = 1.8
## Metres per second squared: the game's metre is 1600 world units (`WorldSpace`), so physical gravity.
const GRAVITY: float = 9.8
## Sparks fall slower than blood: they are lighter and drag; tuned by eye on the board.
const SPARK_GRAVITY: float = 7.0
## An arbitrary fixed seed (the day it was written): any value does, it only has to stay put.
const SEED: int = 20261112
## What fraction of the loose droplets leave a speck; a stream's droplets always do (their specks are the
## trail on the floor that ends at the splat).
const SPECK_SHARE: float = 0.5
## How bright a marine hit's white puffs (the game's own records, [constant PUFF_KIND]) are drawn while this
## layer plays the hit, and how much of their light they keep: none -- the hit's own pulse replaces it.
const MUTE: float = 0.2
## The light pulses ([EffectLights.set_extra]): at most this many at once, each rising over
## [constant PULSE_ATTACK] seconds (from half) and falling with its own time constant.
const MAX_PULSES: int = 4
const PULSE_ATTACK: float = 0.025
## The gains below as the critic's round 2 saw them, times this: lowered after it so the units nearest a pulse
## keep their colour (qa/sprint25/NOTES.md, "After round 2").
const PULSE_SCALE: float = 0.7
## The share of a pulse the units take ([member EffectLights.Source.body]): the floor and the walls take it all,
## a unit beside it a little (critic round 2: the nearest units clipped and lost their red).
const PULSE_BODY: float = 0.08
## Iteration 3, tuned on the _C_141 board (qa/sprint25): the muzzle pulse of one round (gain on the fire tile,
## reach in metres, fall time constant in seconds), and the impacts'.
const MUZZLE_PULSE: Vector3 = Vector3(PULSE_SCALE * 6.0, 7.5, 0.1)
const HIT_PULSE: Vector3 = Vector3(PULSE_SCALE * 6.5, 7.5, 0.16)
const DEATH_PULSE: Vector3 = Vector3(PULSE_SCALE * 7.0, 8.0, 0.22)
const ARMOUR_PULSE: Vector3 = Vector3(PULSE_SCALE * 5.5, 7.0, 0.14)
const ARMOUR_DEATH_PULSE: Vector3 = Vector3(PULSE_SCALE * 6.5, 8.0, 0.2)
## The casings' grade ([method brass_grade]): the hue (its peak 1) and the share of the way to it.
const BRASS_HUE: Color = Color(1.0, 0.76, 0.36)
const BRASS_GRADE: float = 0.65
## A spark's core colour, the fire tile is pulled towards (critic round 1: hot orange-yellow, not white).
const SPARK_CORE: Color = Color(1.0, 0.86, 0.45)
## Additive glow is drawn at this many times its vertex colour (which is 8-bit and stops at 1), so a spark's core
## passes the hall's glow threshold and survives at the game camera's distance.
const GLOW_ENERGY: float = 2.6
## The pool's tick: 20 a second. A cartridge case falls [constant CASE_FALL] units per tick per tick: 100 x 20 x 20
## / 1600 units a metre = 25 m/s^2 (the game's own, not physical, gravity).
const TICKS_PER_SECOND: float = 20.0
const CASE_GRAVITY: float = 25.0
## The pool shapes' edge in half-extents (`XXI_POOL_EDGE`, xxi_fx_pools.gdshaderinc).
const POOL_EDGE: float = 0.82
## How long the armour's scorch stays on the hit side, seconds.
const SCORCH_SECONDS: float = 1.4
## Render priorities of the two mark passes: before every other transparent surface (the grid, the reach
## overlay, the selection markers, the wet floor's reflection, all at 0), the body before its light.
const MARK_PRIORITY: int = -2
## A marine hit's flash: two to three frames (the critic's round 1), drawn over the armour it sits on (no depth
## test), so a body between it and the camera cannot swallow the hit.
const FLASH_SECONDS: float = 0.08
const SHADER_MIX: String = "res://game/fx/shaders/xxi_mark_mix.gdshader"
const SHADER_ADD: String = "res://game/fx/shaders/xxi_mark_add.gdshader"
const SHADER_DROP: String = "res://game/fx/shaders/xxi_drop.gdshader"
const SHADER_GLOW: String = "res://game/fx/shaders/xxi_glow.gdshader"
const SHADER_FLASH: String = "res://game/fx/shaders/xxi_flash.gdshader"
const SHADER_BRASS: String = "res://game/fx/shaders/xxi_brass.gdshader"
const SHADER_ARROW: String = "res://game/fx/shaders/xxi_select_arrow.gdshader"
## `CUSTOM0` carries (seed, birth, evicted at, unused) as full floats.
const CUSTOM_FORMAT: int = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
const NOT_EVICTED: float = 1.0e9

const P_DROP: int = 0
const P_SPARK: int = 1
const P_SMOKE: int = 2
const P_MIST: int = 3
const P_FLASH: int = 4
const P_FRAG: int = 5
const P_GLINT: int = 6
## Iteration 3: a cartridge case in flight (lit brass), a dark armour fleck, the scorch on the armour.
const P_CASE: int = 7
const P_FLECK: int = 8
const P_SCORCH: int = 9
## Sprint 67: a round's muzzle flash ([method _muzzle]).
const P_MUZZLE: int = 10
## Sprint 67: the `--xxi-off=` names of the two new parts (listed in [constant XxiLighting.OFF_PARTS]).
const OFF_BLOOD_CARDS: String = "fxblood"
const OFF_MUZZLE: String = "fxmuzzle"
## `fxfog`: the sprite cloud out of the scene fog ([method BlobSprites.set_sampling]); off, the fog tints it again.
const OFF_FOG: String = "fxfog"
## The tracer creator's zoom bob at the muzzle (`BlobPrograms.TRACER_BOB_ROW`, `TRACER_BOB_AUX`).
const MUZZLE_BOB_ROW: int = 0
const MUZZLE_BOB_AUX: int = 10
## The seed of [member _rng2] (the new parts' own generator).
const SEED_67: int = 20261123
## A round's flash lasts one game tick, as the game's own round does.
const MUZZLE_SECONDS: float = 1.0 / 20.0
## The muzzle is a third of the tracer's step ahead of where the game throws the case (`0x004247C0`: the case
## starts `delta / 3` behind the source, the delta being about [constant BlobPrograms.TRACER_UNIT] along the shot).
const MUZZLE_AHEAD: float = 2240.0 / 3.0 / 1600.0
## The flash's forward streak and side petals, metres; the core's radius.
const MUZZLE_LENGTH: float = 0.55
const MUZZLE_WIDTH: float = 0.1
const PETAL_LENGTH: float = 0.24
const MUZZLE_CORE: float = 0.12
## A soft halo round the flash (its radius, metres, and its share of the flash's colour).
const MUZZLE_HALO: float = 0.32
const MUZZLE_HALO_SHARE: float = 0.3
## A card's droplet and satellites (metres) and the mist that keeps the spray's volume (its opacity at birth).
const CARD_DROP: float = 0.045
const CARD_SATELLITES: int = 3
const CARD_MIST: float = 0.13
const CARD_MIST_ALPHA: float = 0.3
## While the cards are the layer's: the droplets' glint cap and the blood's gain in the air (xxi_drop.gdshader):
## a hit's own light pulse turned the droplets' glints white and the blood pink.
const CARD_GLINT_CAP: float = 0.12
const CARD_AIR_GAIN: float = 0.8
## The share of cards whose droplet, falling on after the record dies, leaves a speck on the floor.
const CARD_SPECK_SHARE: float = 0.3
## The liquid batch's shapes (UV2.y, xxi_drop.gdshader): droplet, smoke, mist, solid, scorch.
const SHAPE_DROP: float = 0.0
const SHAPE_SMOKE: float = 1.0
const SHAPE_MIST: float = 2.0
const SHAPE_SOLID: float = 3.0
const SHAPE_SCORCH: float = 4.0

## Sprint 68: the four new parts' `--xxi-off=` names (listed in [constant XxiLighting.OFF_PARTS]), their
## generator's seed and their particle kinds: a tracer in flight, a fragment of a creature, a dark mist, a spurt.
const OFF_IMPACT: String = "fximpact"
const OFF_DEATH: String = "fxdeath"
const OFF_CLOSE: String = "fxclose"
const OFF_TRACER: String = "fxtracer"
const SEED_68: int = 20261124
const P_TRACER: int = 11
const P_GIB: int = 12
const P_DMIST: int = 13
const P_SPURT: int = 14
## The tracer creator's record (`BlobPrograms.TRACER_KIND`, `A_LINE5.3DI`) and the model left out for it; the
## impact puff its arm `0x00423720` leaves where the record ends (`BlobKinds._kind_15`: a standing zoom bob of
## row 1).
const TRACER_KIND: int = 15
const TRACER_MODEL: String = "A_LINE5"
const IMPACT_ROW: int = 1
## The tracer: its trail back from the head (metres), its width and its glow's, and how long it fades after its
## record is gone (purely visual).
const TRACER_TRAIL: float = 1.2
const TRACER_WIDTH: float = 0.018
const TRACER_GLOW: float = 0.07
const TRACER_FADE: float = 0.07
const TRACER_CORE: Color = Color(1.0, 0.93, 0.7)
## A round's impact: its core (white-hot, smaller and whiter than the muzzle's orange), how long it lasts, and
## how near a tracer's end must lie to give the impact the round's heading.
const IMPACT_CORE: Color = Color(1.0, 0.96, 0.88)
const IMPACT_SIZE: float = 0.2
const IMPACT_SECONDS: float = 0.08
const IMPACT_MATCH: float = 0.9
## fxfix: seconds a tracer's end may lie in the past and still own a row-1 bob's puff (a shot not yet due always may:
## the layer's clock only moves with frames, so a test or a delayed round is read the same).
const IMPACT_DUE_SLACK: float = 0.1
## A creature hit or dying within this many metres in the last [constant WOUND_SECONDS] makes a round's impact
## there the creature's (blood rather than sparks).
const WOUND_METRES: float = 2.5
const WOUND_SECONDS: float = 1.5
## Close range (`fxclose`): at or under [constant CLOSE_NEAR] metres from the camera the game's muzzle puffs and
## their halos are drawn at [constant CLOSE_MIN] of their level, rising to all of it at [constant CLOSE_FAR];
## the layer's own flash keeps at least [constant CLOSE_FLASH_MIN] of its peak.
const CLOSE_NEAR: float = 4.5
const CLOSE_FAR: float = 16.0
const CLOSE_MIN: float = 0.3
const CLOSE_FLASH_MIN: float = 0.8
## A creature's death (`fxdeath`): the mist's opacity, the fragments' share that leave a stain.
const DMIST_ALPHA: float = 0.85
const GIB_STAIN_SHARE: float = 0.7

## Sprint 80: the five new parts' `--xxi-off=` names (listed in [constant XxiLighting.OFF_PARTS]), their
## generator's seed and their particle kinds: a light on the floor, a jet of a creature's blood, a tracer's
## afterglow.
const OFF_REACH: String = "fxreach"
const OFF_GLOW: String = "fxglow"
const OFF_BURST: String = "fxburst"
const OFF_TRAIL: String = "fxtrail"
const OFF_NEAR: String = "fxnear"
const SEED_80: int = 20261125
const P_GROUND: int = 15
const P_JET: int = 16
const P_AFTER: int = 17
## The glow's soft disc (UV2.y, xxi_glow.gdshaderinc): no core, the light falling off smoothly to the rim.
const SHAPE_LIGHT: float = 5.0
## `fxreach`: the drawn size is exactly the thrown one up to [constant REACH_NEAR] metres from the camera (the
## closest zoom: 4 m to the shooter, its fight within about 8 m), rising linearly to [constant REACH_MAX] times at
## [constant REACH_FAR] (the game camera: 14.6 m to the shooter in _C_140) and no further.
const REACH_NEAR: float = 8.0
const REACH_FAR: float = 16.0
const REACH_MAX: float = 2.2
## `fxglow`: a floor light's radius (metres), life (seconds) and share of its colour -- at a round's muzzle, a
## round's impact, a creature hit and a creature's death. Look values, tuned by eye on the sprint 80 board (the
## glow material lifts the colour by [constant GLOW_ENERGY]: a share over about 0.3 whitened the floor).
const GLOW_MUZZLE: Vector3 = Vector3(1.3, 0.08, 0.2)
const GLOW_IMPACT: Vector3 = Vector3(1.1, 0.14, 0.22)
const GLOW_HIT: Vector3 = Vector3(1.6, 0.24, 0.26)
const GLOW_DEATH: Vector3 = Vector3(2.2, 0.42, 0.3)
## `fxglow`: the creature events' light pulses at this many times their gain, the bodies near them taking this
## share (a unit beside an iteration-3 pulse takes [constant PULSE_BODY]).
const GLOW_PULSE_GAIN: float = 1.3
const GLOW_PULSE_BODY: float = 0.2
## `fxburst`: a hit's jets (their count, speed in m/s, life in seconds, size in metres, and how much lighter than the
## blood's page mean they are drawn: the mean on a dark deck did not read) and a death's flash (size).
const JET_COUNT: int = 4
const JET_SPEED: Vector2 = Vector2(8.0, 11.0)
const JET_LIFE: float = 0.32
const JET_SIZE: float = 0.07
const JET_LIGHT: float = 1.5
const BURST_FLASH: float = 0.5
## `fxburst`: a round that left within this many seconds of a creature event gives its shooter's side.
const SHOOTER_SECONDS: float = 3.0
## `fxtrail`: how long a tracer's afterglow lasts once its head is home, and its share of the tracer's glow.
const TRAIL_SECONDS: float = 0.2
const TRAIL_SHARE: float = 0.4
## `fxnear`: the fuller flash's hot volume (radius in metres at the flash's full size, share of the fire's colour).
const NEAR_VOLUME: float = 0.5
const NEAR_VOLUME_SHARE: float = 0.7
## Sprint 81: the three new parts' names for `--xxi-off=` ([constant XxiLighting.OFF_PARTS]), their generator's
## seed, their particle kinds (a point-blank round's bolt, the floor light between the two bodies) and the resting
## fragment's mark kind (the marks' shaders, `xxi_mark.gdshaderinc`).
const OFF_BLANK: String = "fxblank"
const OFF_PEAK: String = "fxpeak"
const OFF_REST: String = "fxrest"
const SEED_81: int = 20261126
const P_BOLT: int = 18
const P_BRIDGE: int = 19
## Sprint 330 (`fxset3`): the shock wave's ring -- one particle, drawn as a flat annulus on the floor (20 is P_BEAM).
const P_RING: int = 21
## The blast's ground-light orange, deeper in the green so it stays orange on a lit floor; [constant RING_GAIN] times
## [constant GLOW_ENERGY] adds under one channel of red at the crest, under the fireball's white-yellow core.
const RING_COLOUR: Color = Color(1.0, 0.34, 0.04)
const RING_GAIN: float = 0.3
## Metres inside and outside the crest, each fading to nothing: a thin band with the longer side trailing.
const RING_IN: float = 0.18
const RING_OUT: float = 0.08
## Widening per metre of radius: at 5 m (half a second) 1.4 times, as the far arc is all the room shows of it then.
const RING_WIDEN: float = 0.08
## Segments of the closed strip: at the widest radius (about 8 m) a chord is half a metre, under a pixel off the circle.
const RING_SEGMENTS: int = 96
## Fraction of the ring's life after which it fades: a life of 1 s, so it is whole to 0.45 s and half gone near 0.7 s.
const RING_HOLD: float = 0.45
const M_LUMP: int = 8
## `fxblank`: a creature event within this many metres (flat) of the last round's muzzle, and within this many
## seconds of the round, is point blank.
const BLANK_METRES: float = 2.8
const BLANK_SECONDS: float = 1.0
## `fxblank`: the bolt's life (seconds) and its width over a tracer's; where the round strikes and where the spray
## leaves (metres from the creature's cell middle, towards and away from the shooter).
const BLANK_BOLT_SECONDS: float = 0.08
const BLANK_BOLT_WIDTH: float = 1.6
## `fxblank`: the bolt's level at or under [constant CLOSE_NEAR] metres from the camera (all of it from
## [constant CLOSE_FAR]).
const BLANK_NEAR: float = 0.35
const BLANK_NEAR_SIDE: float = 0.45
const BLANK_FAR_SIDE: float = 0.85
## `fxblank`: the floor light between the bodies (its half width in metres, its life in seconds) and its share of
## the colour; the shared pulse (gain, radius, decay) and the share the bodies near it take.
const BLANK_BRIDGE: Vector2 = Vector2(0.7, 0.2)
const BLANK_BRIDGE_SHARE: float = 0.3
const BLANK_PULSE: Vector3 = Vector3(PULSE_SCALE * 6.5, 4.5, 0.07)
const BLANK_PULSE_BODY: float = 0.3
## `fxblank`: the far side's spray -- its plumes' size, its fast drops, how far beyond the body its splat lies.
const BLANK_PLUME: float = 0.32
const BLANK_DROPS: int = 10
const BLANK_SPLAT_REACH: float = 1.7
## `fxpeak`: the death's flash and heart are drawn no larger than their thrown size, and their level eased to this
## share at the game camera's distance ([constant REACH_MAX]'s growth); a burst's afterglows share one level, and
## near the camera they go down to this share.
const PEAK_LEVEL: float = 0.6
const PEAK_NEAR: float = 0.15
## `fxpeak`: a death's light pulse at this many times its gain (sprint 80's `fxglow` took it to
## [constant GLOW_PULSE_GAIN]), and its floor light's radius and share at these shares of [constant GLOW_DEATH]'s.
const PEAK_PULSE_GAIN: float = 1.0
const PEAK_GROUND: Vector2 = Vector2(0.75, 0.45)
## `fxrest`: how many of a death's chunks stay lying as fragments, how many more lie in the pile at the body, and
## their size over the chunk's.
const REST_LUMPS: int = 4
const REST_PILE: int = 3
const REST_SIZE: float = 2.4

## Mark kinds, as the mark shaders read them (`xxi_mark.gdshaderinc`).
const M_SPLAT: int = 1
const M_POOL: int = 2
const M_SCORCH: int = 3
const M_SCORCH_POOL: int = 4
const M_SPECK: int = 5
const M_CASING: int = 6
const M_CHIP: int = 7

const BLOOD_MODEL: String = "A_BLUT4.3DI"
const CASE_MODEL: String = "A_CASE.3DI"
## The anim tiles (row, column) the colours come from, by the sheet's table in docs/28 section 7.3: the fire
## puff (sparks, flash), the dark smoke, and the first tile of the brown burst the large creatures' spray uses.
const FIRE_TILE: Vector2i = Vector2i(0, 3)
const SMOKE_TILE: Vector2i = Vector2i(4, 0)
const LARGE_TILE: Vector2i = Vector2i(LARGE_ROW, 0)
## A floor within this many metres above an event still counts as under it (a record born at floor level).
const FLOOR_TOLERANCE: float = 0.1


## One recognised event: what happened, where (engine units) and how big; the records it was read from.
class Event:
	var type: int = 0
	var pos: Vector3 = Vector3.ZERO
	var vel: Vector3 = Vector3.ZERO
	var n: int = 0
	var scale: float = 1.0
	var large: bool = false
	## A casing's own wait, in pool ticks, before it starts to fly.
	var delay: int = 0
	## The game's white puffs (kind 60, row 5) among them, which the layer draws dimmed while it plays the event.
	var mute_ids: Array[int] = []
	## Sprint 301: an explosion's records, `(x, y, z, delay)` in engine units and pool ticks, and their ids.
	var records: Array[Vector4] = []
	var record_ids: Array[int] = []


class Particle:
	var kind: int = 0
	var pos: Vector3 = Vector3.ZERO
	var vel: Vector3 = Vector3.ZERO
	## Negative until the particle starts ([member delay] seconds after it was thrown): it waits unseen.
	var age: float = 0.0
	var delay: float = 0.0
	var life: float = 1.0
	var size: float = 0.05
	var colour: Color = Color.WHITE
	var gravity: float = 0.0
	var floor_y: float = 0.0
	var bounced: bool = false
	## Decided when the particle is thrown, not when it lands: whether it leaves a mark and what it looks like.
	var speck: Mark = null
	## Iteration 3: a cartridge case flies an exact parabola from here (its position is worked out from its age,
	## not stepped), so it comes down where its mark lies, at any frame rate.
	var origin: Vector3 = Vector3.ZERO
	## A fixed tumble phase for flecks and cases (drawn at spawn).
	var spin: float = 0.0
	## Sprint 67: a muzzle flash's direction (the round's, unit length, Godot axes).
	var dir: Vector3 = Vector3.ZERO
	## Sprint 68: a tracer's flight in seconds (its record's life) -- its velocity is [member vel], its start
	## [member origin]; the rest of [member life] is its fade.
	var flight: float = 0.0
	## Sprint 81 (`fxrest`): the fragment it leaves lying where it lands (besides its speck), or null.
	var rest: Mark = null
	## Sprint 81 (`fxpeak`): a flash drawn no larger than this many metres, its level eased with the camera's
	## distance (0: as before).
	var cap: float = 0.0


## Sprint 301 (`fxexplo`): the explosion's `--xxi-off=` name, its generator's seed, the fire records' signature
## (nine rings of three, class 2, kind 50, life 8, column 0 or 2, standing) and the fewest taken for one.
const OFF_EXPLOSION: String = "fxexplo"
## Sprint 330, parked: the explicit flag that turns the set 3 explosions on (they are off by default).
const SET3_ON_ARG: String = "--xxi-fxset3"
const SEED_301: int = 20261212
const BLAST_LIFE: int = 8
const BLAST_RECORDS: int = 27
const BLAST_LEAST: int = 18
## The creator's own numbers: records to a ring, the first ring of column 2, the rise between rings and the
## widths of its scatter across and up.
const BLAST_RING: int = 3
const BLAST_TURN_RING: int = 5
const BLAST_RISE: int = 0x3C0
const BLAST_SPREAD: int = 0xC80
const BLAST_DEPTH: int = 0x640
const M_BLAST: int = 9
const BLAST_SPARKS: int = 20
const BLAST_CHUNKS: int = 16
## How deep the explosion's lights gutter (share of their level).
const BLAST_FLICKER: float = 0.3
## The 1997 debris (large flat triangles) born with an explosion the layer draws, this near it in engine units
## across, is left out; small dark chunks fly instead. Other debris is the game's to show.
const BLAST_DEBRIS: String = "A_DEBRIS"
const BLAST_DEBRIS_REACH: int = 3200
const BLAST_FLYING: int = 16


## Sprint 68: a round in flight as the impact will want it -- where its tracer ends, its heading, and when.
class Shot:
	var end: Vector3 = Vector3.ZERO
	var dir: Vector3 = Vector3.ZERO
	var due: float = 0.0


## Sprint 67: one of the game's live blood cards as the layer draws it -- the record (read every frame, never
## written), its life when first seen, the fixed look drawn then, and where it was last seen.
class Card:
	var blob: Blob = null
	var life0: int = 1
	var size: float = CARD_DROP
	## Each satellite's direction (unit, in the camera's plane) and size share, drawn once.
	var spread: PackedVector2Array = PackedVector2Array()
	var shares: PackedFloat32Array = PackedFloat32Array()
	var last_pos: Vector3 = Vector3.ZERO
	var last_vel: Vector3 = Vector3.ZERO
	var drawn: bool = false


class Mark:
	var pos: Vector3 = Vector3.ZERO
	var angle: float = 0.0
	var length: float = 1.0
	var width: float = 1.0
	var tint: Color = Color.BLACK
	var kind: int = 1
	var seed_value: float = 0.0
	var birth: float = 0.0
	var evicted_at: float = NOT_EVICTED
	var is_speck: bool = false
	## Sprint 305: a fragment an explosion threw.
	var of_blast: bool = false
	## Sprint 81 (`fxrest`): 1 for blood in the floor drawn formed (`xxi_fx_pools.gdshaderinc`), 0 as before.
	var form: float = 0.0


class Pulse:
	var pos: Vector3 = Vector3.ZERO
	var radius: float = 3.0
	var colour: Color = Color.BLACK
	var birth: float = 0.0
	var decay: float = 0.1
	## Sprint 80: the share the bodies near it take ([member EffectLights.Source.body]).
	var body: float = PULSE_BODY
	## Sprint 301: how deep it gutters, as a fire's light does (0: steady).
	var flicker: float = 0.0


class Batch:
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var uv2s: PackedVector2Array = PackedVector2Array()
	var colours: PackedColorArray = PackedColorArray()


## The colours of a mission, read from the cache's originals. `a == 0` marks one that could not be read.
class Colours:
	var blood: Color = Color(0.0, 0.0, 0.0, 0.0)
	var large: Color = Color(0.0, 0.0, 0.0, 0.0)
	var fire: Color = Color(0.0, 0.0, 0.0, 0.0)
	var smoke: Color = Color(0.0, 0.0, 0.0, 0.0)
	var brass: Color = Color(0.0, 0.0, 0.0, 0.0)
	var anim_tiles: PackedColorArray = PackedColorArray()


var active: bool = false
## Sprint 25: whether the layer draws its own cartridge cases (the brass in flight, the case lying on the deck
## and its glint). Off: in two critic rounds they did not read at the game camera (qa/sprint25/critique.json),
## so they are switched off under the flag, as the brief asks of an effect that does not get there; the
## game's own cases keep their lit-brass skin and each round still lights the muzzle. The suites switch it on
## to keep the flight, the landing and the cap checked for a later iteration.
var draw_cases: bool = false
## Sprint 67: the two new parts, on unless `--xxi-off=fxblood` / `fxmuzzle` names them (read in [method setup]).
var blood_cards: bool = true
var muzzle_flash: bool = true
## Sprint 68: the four new parts, on unless `--xxi-off=` names them (read in [method setup]).
var impacts: bool = true
var death_burst: bool = true
var close_limit: bool = true
var tracers: bool = true
## Sprint 68: the new parts' own generator, so [member _rng] and [member _rng2] draw exactly what they drew.
var _rng3: RandomNumberGenerator = RandomNumberGenerator.new()
## Sprint 68: the game's sprites the layer leaves out of the picture (instance id -> true; their light stays):
## the rounds' impact puffs. Read-only for [BlobSprites].
var _hidden: Dictionary = {}
## Sprint 68: the halo of a pool light drawn at this share (instance id -> gain): 0 for a hidden impact puff,
## the close-range gain for a burst's muzzle puffs. Read-only for [EffectLights].
var _halo_gain: Dictionary = {}
## Sprint 68: the muted records that are a burst's muzzle puffs (instance id -> true), for `fxclose`.
var _muzzle_ids: Dictionary = {}
## Sprint 68: the gain the dimmed records are drawn at this frame on top of [constant MUTE] (`fxclose`).
var _quiet_gain: float = 1.0
## Sprint 68: rounds in flight (their tracers' ends) and the places a creature was just hit or died.
var _shots: Array[Shot] = []
var _wounds: Array[Shot] = []
## Sprint 80: the five new parts, on unless `--xxi-off=` names them (read in [method setup]), and their own
## generator, so the three earlier ones draw exactly what they drew.
var reach_scale: bool = true
var floor_glow: bool = true
var hit_burst: bool = true
var tracer_trail: bool = true
var near_flash: bool = true
var _rng4: RandomNumberGenerator = RandomNumberGenerator.new()
## Sprint 80: the last round's muzzle (its case's start) and the clock it fired at ([method _from_shooter]).
var _muzzle_at: Vector3 = Vector3.ZERO
var _muzzle_clock: float = -INF
## Sprint 81: the three new parts, on unless `--xxi-off=` names them (read in [method setup]), and their own
## generator, so the four earlier ones draw exactly what they drew; the last round's heading (unit, Godot axes), so
## [method _blank_muzzle] finds its muzzle.
var point_blank: bool = true
var peak_cap: bool = true
var rest_form: bool = true
var _rng5: RandomNumberGenerator = RandomNumberGenerator.new()
var _muzzle_dir: Vector3 = Vector3.ZERO
## fxfix: this frame's fresh tracers (kind 15) while its events are played, and the clock at which a burst delay
## was last given its muzzle (the fallback when a burst has no tracer).
var _frame_tracers: Array[Blob] = []
var _burst_cased: Dictionary[int, float] = {}

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Sprint 67: the new parts' own generator, so [member _rng]'s draws stay exactly those of iteration 3.
var _rng2: RandomNumberGenerator = RandomNumberGenerator.new()
## Sprint 67: the live blood cards drawn by the layer (record instance id -> [Card]), in the order first seen.
var _cards: Dictionary = {}
var _clock: float = 0.0
var _known: Dictionary = {}
## Set by [method set_active]: the next [method observe] only learns what is already in the pool.
var _resync: bool = false
var _bound: bool = false
var _inert: bool = false
var _floor_of: Callable = Callable()
var _turn_of: Callable = Callable()
var _lights: EffectLights = null
var _colours: Colours = Colours.new()
var _marks: Array[Mark] = []
var _marks_dirty: bool = false
var _particles: Array[Particle] = []
var _pulses: Array[Pulse] = []
## The game's own records whose look this layer has taken over (instance id -> true): a marine hit's puffs.
var _muted: Dictionary = {}
## Sprint 67: of those, the records whose *light* the layer took over too (a marine hit's puffs, which its pulse
## replaces); a round's muzzle puff (`fxmuzzle`) is only drawn dimmed and keeps its light, which the hall's
## weapon-fire light follows ([method EffectLights.pool_top]). Without `fxmuzzle` it holds what [member _muted]
## holds, as in iteration 3.
var _replaced: Dictionary = {}
var _mark_mesh: ArrayMesh = ArrayMesh.new()
var _fx_mesh: ArrayMesh = ArrayMesh.new()
var _mix_material: ShaderMaterial = null
var _add_material: ShaderMaterial = null
var _drop_material: ShaderMaterial = null
var _glow_material: ShaderMaterial = null
var _flash_material: ShaderMaterial = null
var _brass_material: ShaderMaterial = null
var _arrow_material: ShaderMaterial = null
## Iteration 3: whether the floor takes the pools ([method bind]'s `takes_pools`), their table and whether it
## must be rewritten; the effect models whose debris this layer re-skins while it is on.
var _floor_pools: bool = false
var _pool_image: Image = null
var _pool_texture: ImageTexture = null
var _pools_dirty: bool = false
var _pool_count: int = -1
var _models: BlobModels = null
var _warned: Dictionary = {}
## The floor under the event being played: droplets land on it.
var _floor_now: float = 0.0
## The game's turn counter as last seen, and how many turns have passed since this node was bound.
var _last_turn: int = -1
var _turns: int = 0
## Events played, by type, for the tests and the evidence.
var played: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
## Sprint 301: explosions played.
var blasts_played: int = 0
## Sprint 305: the debris records left out (instance id -> true); the live dictionary [BlobModels] reads.
var _debris_hidden: Dictionary = {}
## Sprint 301: the explosion part, on unless `--xxi-off=fxexplo`; its volumes and its own generator.
var explosions: bool = true
## Sprint 330: the other explosions. PARKED (supervisor 12-13, Z3302: new 5 against today 7): OFF unless the explicit
## flag `--xxi-fxset3` is given (and `--xxi-off=fxset3` / `--xxi-off=fxexplo` still turn them off: they are drawn
## with sprint 301's volumes); how many of each type were played.
var set3: bool = false
var set3_played: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
var _blast: XxiBlast = null
var _draw_nodes: Array[MeshInstance3D] = []
var _rng6: RandomNumberGenerator = RandomNumberGenerator.new()
## Set 4 follows live fire records only under --xxi-fx without --xxi-off=fxset4.
var set4: XxiFire = null
## Sprint 335: the lasers and the plasma weapons (sets 5 and 6), on unless `--xxi-off=fxset56` ([XxiBeams]).
var set56: XxiBeams = XxiBeams.new()
## Set 7 follows live records only under --xxi-fx, unless --xxi-off=fxset7.
var set7: XxiSpores = null
## Ambient and signal (set 8), --xxi-off=fxset8.
var set8: XxiAmbient = XxiAmbient.new()


## Whether `args` (the command line's user arguments) asked for the layer.
static func requested(args: PackedStringArray = OS.get_cmdline_user_args()) -> bool:
	return args.has(FLAG)


## `args`: the command line's user arguments, read for `--xxi-off=` (sprint 67's two parts).
func setup(args: PackedStringArray = OS.get_cmdline_user_args()) -> void:
	if not _draw_nodes.is_empty():
		set_active(false)
		for draw_node: MeshInstance3D in _draw_nodes:
			draw_node.free()
		_draw_nodes.clear()
		if _blast != null:
			_blast.free()
			_blast = null
		_fx_mesh.clear_surfaces()
		_marks_dirty = true
	_rng.seed = SEED
	_rng2.seed = SEED_67
	_rng3.seed = SEED_68
	_rng4.seed = SEED_80
	_rng5.seed = SEED_81
	_rng6.seed = SEED_301
	var parsed: Dictionary = XxiLighting.parse_off(args)
	var off: PackedStringArray = parsed["off"]
	blood_cards = not off.has(OFF_BLOOD_CARDS)
	muzzle_flash = not off.has(OFF_MUZZLE)
	impacts = not off.has(OFF_IMPACT)
	death_burst = not off.has(OFF_DEATH)
	close_limit = not off.has(OFF_CLOSE)
	tracers = not off.has(OFF_TRACER)
	reach_scale = not off.has(OFF_REACH)
	floor_glow = not off.has(OFF_GLOW)
	hit_burst = not off.has(OFF_BURST)
	tracer_trail = not off.has(OFF_TRAIL)
	near_flash = not off.has(OFF_NEAR)
	point_blank = not off.has(OFF_BLANK)
	peak_cap = not off.has(OFF_PEAK)
	rest_form = not off.has(OFF_REST)
	explosions = not off.has(OFF_EXPLOSION)
	set3 = args.has(SET3_ON_ARG) and not off.has(XxiBursts.OFF)
	set56.setup(off, args)
	set4 = XxiFire.new() if requested(args) and not XxiFire.disabled(parsed) else null
	set7 = XxiSpores.new() if requested(args) and args.has(XxiSpores.ON_ARG) and not XxiSpores.disabled(args, off) else null
	var unknown: PackedStringArray = parsed["unknown"]
	set8.setup(requested(args), off, unknown)
	if explosions:
		_blast = XxiBlast.new()
		_blast.name = "Blast"
		if _blast.setup():
			add_child(_blast)
		else:
			_refuse("explosion", "%s did not load" % XxiBlast.SHADER)
			_blast.free()
			_blast = null
	var mix: Shader = load(SHADER_MIX) as Shader
	var add: Shader = load(SHADER_ADD) as Shader
	var drop: Shader = load(SHADER_DROP) as Shader
	var glow: Shader = load(SHADER_GLOW) as Shader
	var flash: Shader = load(SHADER_FLASH) as Shader
	var brass: Shader = load(SHADER_BRASS) as Shader
	if mix == null or add == null or drop == null or glow == null or flash == null or brass == null:
		_refuse("shaders", "%s, %s, %s, %s, %s or %s did not load" % [SHADER_MIX, SHADER_ADD, SHADER_DROP,
			SHADER_GLOW, SHADER_FLASH, SHADER_BRASS])
		_inert = true
	else:
		_mix_material = _shader_material(mix, MARK_PRIORITY)
		_add_material = _shader_material(add, MARK_PRIORITY + 1)
		_drop_material = _shader_material(drop, 0)
		_glow_material = _shader_material(glow, 0)
		_glow_material.set_shader_parameter(&"energy", GLOW_ENERGY)
		# The flash: the same glow drawn over the armour it sits on (no depth test), so a body between it and the
		# camera cannot swallow the hit.
		_flash_material = _shader_material(flash, 1)
		_flash_material.set_shader_parameter(&"energy", GLOW_ENERGY)
		_brass_material = _shader_material(brass, 0)
		var arrow: Shader = load(SHADER_ARROW) as Shader
		if arrow != null:
			_arrow_material = _shader_material(arrow, 0)
	_pool_image = Image.create_empty(POOL_TABLE, POOL_ROWS, false, Image.FORMAT_RGBAF)
	_pool_texture = ImageTexture.create_from_image(_pool_image)
	var marks_mi: MeshInstance3D = _instance(_mark_mesh, _mix_material)
	marks_mi.name = "Marks"
	var gloss_mi: MeshInstance3D = _instance(_mark_mesh, _add_material)
	gloss_mi.name = "MarkLight"
	var fx_mi: MeshInstance3D = _instance(_fx_mesh, null)
	fx_mi.name = "Particles"
	_draw_nodes = [marks_mi, gloss_mi, fx_mi]
	visible = false
	set_process(false)


## Sprint 34: the layer's own materials, for the look's shader warm-up ([method XxiLighting.warm_extra]); empty
## when they did not load. The first shot drew them for the first time, and in the lit scene that took the
## renderer 55-200 ms (qa/sprint34/NOTES.md).
func warm_materials() -> Array[Material]:
	var out: Array[Material] = []
	for material: ShaderMaterial in [_mix_material, _add_material, _drop_material, _glow_material,
			_flash_material, _brass_material, _arrow_material]:
		if material != null:
			out.append(material)
	return out


## The mission's side, handed over: `floor_of(x, y)` answers the floor height in metres of map cell `(x, y)`
## or NAN outside the map, `colours` are the cache's own (see [method read_colours]), `turn_of()` the game's
## turn counter (optional: without it marks age with time on screen only), `lights` the mission's effect
## lights the pulses go to (optional: without them there is no pulse); iteration 3: `takes_pools` says the
## mission's floor is drawn with a material set whose shader takes the pools ([constant GLOBAL_POOLS]; without
## it pools and splats are drawn as marks), `models` the mission's effect models whose death debris the layer
## re-skins while it is on (optional).
func bind(floor_of: Callable, colours: Colours, turn_of: Callable = Callable(),
		lights: EffectLights = null, takes_pools: bool = false, models: BlobModels = null) -> void:
	_floor_of = floor_of
	_colours = colours
	_turn_of = turn_of
	_lights = lights
	_floor_pools = takes_pools
	_models = models
	if _models != null:
		_models.hidden_records = _debris_hidden
	if _brass_material != null and colours.brass.a > 0.0:
		var graded: Color = brass_grade(colours.brass)
		_brass_material.set_shader_parameter(&"tint", Vector3(graded.r, graded.g, graded.b))
	_bound = true
	_marks_dirty = true
	_apply_skin()


func is_bound() -> bool:
	return _bound


## [method bind] for the running game, once, through the host's public read-only accessors (`main.gd`). The
## backdrop's sprite cloud (behind the menus) is not the mission's: it is bound inert, silently.
func bind_host() -> void:
	var host: Node = get_parent()
	while host != null and not host.has_method(&"is_mission_cloud"):
		host = host.get_parent()
	if host == null:
		_refuse("host", "no mission above the sprite cloud to take the map and the colours from")
		_inert = true
		_bound = true
		return
	var mine: bool = host.call(&"is_mission_cloud", get_parent())
	if not mine:
		_inert = true
		_bound = true
		return
	var atlas: Image = host.call(&"effect_atlas")
	var blood_page: Image = host.call(&"prototype_page", BLOOD_MODEL)
	var case_page: Image = host.call(&"prototype_page", CASE_MODEL)
	var case_faces: Array = host.call(&"prototype_faces", CASE_MODEL)
	var lights: EffectLights = host.call(&"mission_effect_lights")
	var takes_pools: bool = host.call(&"floor_takes_pools")
	var models: BlobModels = host.call(&"mission_effect_models")
	bind(Callable(host, &"floor_metres"), colours_from(atlas, blood_page, case_page, uv_rect(case_faces)),
		Callable(host, &"shown_turn"), lights, takes_pools, models)


## Sprint 25: the part of its page a prototype's `faces` are drawn from -- the union of their UV rectangles, in
## 0..1 of the page -- or an empty rectangle when there are none.
static func uv_rect(faces: Array) -> Rect2:
	var out: Rect2 = Rect2()
	var first: bool = true
	for entry: Variant in faces:
		for pair_entry: Variant in DictRead.as_array(DictRead.as_dict(entry).get("uvs", [])):
			var pair: Array = DictRead.as_array(pair_entry)
			if pair.size() < 2:
				continue
			var at: Vector2 = WorldSpace.uv(DictRead.as_int(pair[0]), DictRead.as_int(pair[1]))
			if first:
				out = Rect2(at, Vector2.ZERO)
				first = false
			else:
				out = out.expand(at)
	return out


## ENHANCED turns it on; any other preset turns it off, drops what is in the air and hides the floor.
## Turning it on again learns the pool as it stands, so nothing alive replays as a birth.
func set_active(on: bool) -> void:
	on = on and not _inert
	if on and not active:
		_resync = true
	if not on:
		_particles.clear()
		_pulses.clear()
		if _blast != null:
			_blast.clear()
		if set4 != null:
			if set4.count() > 0:
				_fx_mesh.clear_surfaces()
			set4.clear()
		_muted.clear()
		_replaced.clear()
		_cards.clear()
		if set7 != null:
			if not set7.live.is_empty():
				_fx_mesh.clear_surfaces()
			set7.live.clear()
		_hidden.clear()
		_debris_hidden.clear()
		set8.shown.clear()
		_halo_gain.clear()
		_muzzle_ids.clear()
		_quiet_gain = 1.0
		_shots.clear()
		_muzzle_clock = -INF
		_wounds.clear()
		_hand_lights()
	active = on
	visible = on
	set_process(on)
	_apply_skin()
	_pools_dirty = true
	_publish_pools()


## While the layer is on: the cartridge cases drawn as lit brass (when their colour was read) and the death
## debris left out; everything as the game draws it when it is off.
func _apply_skin() -> void:
	if _drop_material != null:
		# Sprint 67: the droplets' look while the layer draws the blood cards; the shader's defaults otherwise.
		var cards: bool = _cards_drawn()
		_drop_material.set_shader_parameter(&"glint_cap", CARD_GLINT_CAP if cards else 1000000.0)
		_drop_material.set_shader_parameter(&"air_gain", CARD_AIR_GAIN if cards else 1.0)
	if _models == null:
		return
	_models.set_skin(skins())
	var hidden: PackedStringArray = PackedStringArray()
	if active:
		hidden = SHARD_PREFIXES.duplicate()
		# Sprint 67: the blood cards are drawn by the layer itself ([method _draw_cards]).
		if _cards_drawn():
			hidden.append_array(CARD_MODELS)
		# Sprint 68: the tracer streak is drawn by the layer itself ([method _draw_tracer]).
		if _tracers_drawn():
			hidden.append(TRACER_MODEL)
	_models.set_hidden(hidden)


## What [method _apply_skin] hands the effect models: model-name prefix -> material; empty while off.
func skins() -> Dictionary[String, Material]:
	var out: Dictionary[String, Material] = {}
	if not active or _brass_material == null:
		return out
	if _colours.brass.a > 0.0:
		out[CASE_PREFIX] = _brass_material
	if _arrow_material != null:
		out[ARROW_PREFIX] = _arrow_material
	return out


## The globals go back to "no pools" when the node leaves (a rebuilt mission's layer publishes its own).
func _exit_tree() -> void:
	if _pool_count > 0:
		_pool_count = 0
		RenderingServer.global_shader_parameter_set(GLOBAL_POOL_COUNT, 0)


## The game's own records drawn dimmed while this layer plays them (instance id -> true); empty when off.
## The live dictionary, handed out without a copy because it is read every frame: read-only for the callers
## ([BlobSprites], and [EffectLights] through [method EffectLights.set_extra]).
func muted() -> Dictionary:
	return _muted


## Sprint 68: the game's sprites left out of the picture while the layer draws them (instance id -> true); empty
## when off. The live dictionary, read-only for [BlobSprites] (as [method muted]).
func hidden_sprites() -> Dictionary:
	return _hidden


## Sprint 68 (`fxclose`): the gain a burst's dimmed muzzle puffs ([method close_faded]) are drawn at this frame
## on top of [constant MUTE]; 1 except while they are near the camera.
func quiet_gain() -> float:
	return _quiet_gain


## Sprint 68 (`fxclose`): the dimmed records drawn at [method quiet_gain] this frame (instance id -> true): a
## burst's muzzle puffs while they are near the camera, else none -- the other dimmed records (a marine hit's
## puffs) keep [constant MUTE]. The live dictionary or an empty one, read-only for [BlobSprites].
func close_faded() -> Dictionary:
	return _muzzle_ids if _quiet_gain < 1.0 else _NONE


const _NONE: Dictionary = {}


func _instance(mesh: ArrayMesh, material: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-1e6, -1e6, -1e6), Vector3(2e6, 2e6, 2e6))
	add_child(mi)
	return mi


func _shader_material(shader: Shader, priority: int) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	material.render_priority = priority
	return material


## The mission's colours from the cache's own pages: `geometry` is the world set's geometry document and
## `textures` its bank ([MeshBuilder.load_textures]). Whatever cannot be read stays `a == 0`, with a warning
## that names it.
static func read_colours(geometry: Dictionary, textures: Dictionary) -> Colours:
	var case_faces: Array = DictRead.as_array(DictRead.as_dict(DictRead.as_dict(geometry.get("prototypes", {})).get(
		CASE_MODEL, {})).get("faces", []))
	return colours_from(MeshBuilder.atlas_image(textures), _page_of(geometry, textures, BLOOD_MODEL),
		_page_of(geometry, textures, CASE_MODEL), uv_rect(case_faces))


static func _page_of(geometry: Dictionary, textures: Dictionary, model: String) -> Image:
	var prototype: Dictionary = DictRead.as_dict(DictRead.as_dict(geometry.get("prototypes", {})).get(model, {}))
	var faces: Array = DictRead.as_array(prototype.get("faces", []))
	if faces.is_empty():
		return null
	return MeshBuilder.source_image(textures, DictRead.as_int(DictRead.as_dict(faces[0]).get("texture", -1)))


## The colours from the decoded cache pages: the `anim` atlas, the page `A_BLUT4` and the page `A_CASE` are
## drawn with (any may be null: what it gives stays unread, with a warning). Sprint 25: the casings' colour is
## read from the part of its page `A_CASE`'s faces are drawn from (`case_rect`, [method uv_rect]; empty: the
## whole page) -- the case takes a small corner of a shared page, whose mean is not brass.
static func colours_from(atlas: Image, blood_page: Image, case_page: Image, case_rect: Rect2 = Rect2()) -> Colours:
	var out: Colours = Colours.new()
	if atlas == null:
		push_warning("xxi-fx: the cache's anim page cannot be read: armour and large-creature effects are skipped")
	else:
		var grid: int = BlobSprites.GRID
		var tile: int = atlas.get_width() / grid
		var tiles: PackedColorArray = EffectLights.tile_colours(atlas, tile, grid)
		out.anim_tiles = tiles
		out.fire = tiles[FIRE_TILE.x * grid + FIRE_TILE.y]
		out.smoke = tiles[SMOKE_TILE.x * grid + SMOKE_TILE.y]
		out.large = tiles[LARGE_TILE.x * grid + LARGE_TILE.y]
	out.blood = _page_colour(blood_page, BLOOD_MODEL, "creature blood")
	out.brass = _page_colour(case_page, CASE_MODEL, "spent casings", case_rect)
	return out


static func _page_colour(page: Image, model: String, what: String, rect: Rect2 = Rect2()) -> Color:
	if page == null:
		push_warning("xxi-fx: the page %s is drawn with cannot be read: %s are skipped" % [model, what])
		return Color(0.0, 0.0, 0.0, 0.0)
	var source: Image = page
	if rect.has_area():
		var size: Vector2 = Vector2(page.get_size())
		var region: Rect2i = Rect2i(Vector2i((rect.position * size).floor()), Vector2i((rect.size * size).ceil()))
		region = region.intersection(Rect2i(Vector2i.ZERO, page.get_size()))
		if region.has_area():
			source = page.get_region(region)
	var lit: PackedColorArray = EffectLights.tile_colours(source, maxi(source.get_width(), source.get_height()), 1)
	if lit[0].a <= 0.0:
		push_warning("xxi-fx: the page %s is drawn with has no lit texel: %s are skipped" % [model, what])
		return Color(0.0, 0.0, 0.0, 0.0)
	return Color(lit[0].r, lit[0].g, lit[0].b, 1.0)


# --- what the pool says ------------------------------------------------------------------------------

## The births among `blobs` that this frame has not seen before, played; this frame's light pulses handed to
## the effect lights. Read-only on every record.
func observe(blobs: Array[Blob]) -> void:
	if not active or not _bound:
		return
	_follow_turns()
	var current: Dictionary = {}
	var fresh: Array[Blob] = []
	for blob: Blob in blobs:
		var id: int = blob.get_instance_id()
		current[id] = true
		if not _known.has(id):
			fresh.append(blob)
	_known = current
	if not _muted.is_empty():
		for id: int in _muted.keys():
			if not current.has(id):
				_muted.erase(id)
				_replaced.erase(id)
				_muzzle_ids.erase(id)
	# Sprint 68: a record that is gone is no longer left out nor its halo scaled.
	if not _hidden.is_empty():
		for id: int in _hidden.keys():
			if not current.has(id):
				_hidden.erase(id)
	for id: int in _debris_hidden.keys():
		if not current.has(id):
			_debris_hidden.erase(id)
	if not _halo_gain.is_empty():
		for id: int in _halo_gain.keys():
			if not current.has(id):
				_halo_gain.erase(id)
	var resynced: bool = _resync
	if _resync:
		# Just switched on: what is in the pool was born while it was off.
		_resync = false
	elif not fresh.is_empty():
		_frame_tracers.clear()
		for blob: Blob in fresh:
			if blob.class_id == 0 and blob.kind == TRACER_KIND and blob.life > 0:
				_frame_tracers.append(blob)
		for event: Event in classify(fresh):
			var before: int = blasts_played
			play(event)
			if blasts_played > before:
				_leave_out_debris(event, fresh)
		_frame_tracers.clear()
		if muzzle_flash:
			_dim_muzzle_puffs(fresh)
		_births_68(fresh)
		_births_set3(fresh)
	# Sprint 337: on the switch-on frame everything in the pool counts as `fresh`, but was born while the layer was off.
	set56.observe(self, [] as Array[Blob] if resynced else fresh, blobs)
	if set7 != null:
		set7.observe(blobs, _hidden, _halo_gain, _colours.anim_tiles)
	set8.observe(self, blobs)
	if set4 != null:
		if not set4.observe(blobs, _model_name, _floor_of, _hidden, _debris_hidden, _halo_gain,
				_colours.fire.a > 0.0 and _colours.smoke.a > 0.0):
			_refuse("set4", "the fire or smoke colour could not be read")
	_follow_cards(blobs, current)
	_close_gain(blobs)
	_hand_lights()


## Sprint 68: whether the layer draws the game's tracers (and leaves `A_LINE5` out of the models).
func _tracers_drawn() -> bool:
	return active and tracers


## Sprint 68: a frame's births for the new parts -- the rounds' tracers (`fxtracer`, and their heading for
## `fximpact`) and the impact puffs they leave (`fximpact`). Read-only on every record.
func _births_68(fresh: Array[Blob]) -> void:
	if not impacts and not tracers:
		return
	# Spent rounds and old wounds are forgotten.
	var kept: Array[Shot] = []
	for shot: Shot in _shots:
		if _clock - shot.due < WOUND_SECONDS:
			kept.append(shot)
	_shots = kept
	var healed: Array[Shot] = []
	for wound: Shot in _wounds:
		if _clock - wound.due < WOUND_SECONDS:
			healed.append(wound)
	_wounds = healed
	for blob: Blob in fresh:
		if blob.class_id == 0 and blob.kind == TRACER_KIND and blob.life > 0:
			_tracer(blob)
	if not impacts:
		return
	for blob: Blob in fresh:
		if blob.class_id == 2 and blob.kind == LARGE_KIND and blob.rot_x == IMPACT_ROW and blob.vx == 0 \
				and blob.vy == 0 and blob.vz == 0 and blob.delay == 0:
			_impact(blob)


## Sprint 68: one of the game's tracers (`A_LINE5`, kind 15): where it ends and its heading (for the impact it
## leaves), and -- with `fxtracer` -- the layer's tracer along it, over exactly the record's life from the
## record's own delay ([member Particle.flight]), then a short fade. While the part is on every `A_LINE5` is left
## out of the models: a tracer the layer does not draw (one standing still, one alive when the layer was switched
## on, one past the particle budget) goes unseen for its one tick -- accepted, nothing waits on it.
func _tracer(blob: Blob) -> void:
	var start: Vector3 = WorldSpace.to_godot(blob.x, blob.y, blob.z)
	var step: Vector3 = WorldSpace.to_godot_v(Vector3(float(blob.vx), float(blob.vy), float(blob.vz)))
	if step.length() < 1e-4:
		return
	var wait: float = float(blob.delay) / TICKS_PER_SECOND
	var flight: float = float(blob.life) / TICKS_PER_SECOND
	if impacts:
		var shot: Shot = Shot.new()
		shot.end = start + step * float(blob.life)
		shot.dir = step.normalized()
		shot.due = _clock + wait + flight
		_shots.append(shot)
	if not _tracers_drawn():
		return
	var p: Particle = _particle(P_TRACER, start, step * TICKS_PER_SECOND, flight + TRACER_FADE, 1.0, TRACER_CORE,
		0.0, wait)
	if p != null:
		p.origin = start
		p.flight = flight
		p.dir = step.normalized()
	if not tracer_trail:
		return
	# Sprint 80 (`fxtrail`): once the head is home, an afterglow along the whole path, from the muzzle (a step
	# behind where the record is born) to where it ends.
	var after: Particle = _particle(P_AFTER, start + step * float(blob.life), Vector3.ZERO, TRAIL_SECONDS, 1.0,
		TRACER_CORE, 0.0, wait + flight)
	if after != null:
		after.origin = start - step
		after.dir = step.normalized()


## Sprint 68: the heading of the round that ended nearest `at` (within `reach` metres), away from its shooter, or
## zero.
func _heading_at(at: Vector3, reach: float, due_slack: float = INF) -> Vector3:
	var out: Vector3 = Vector3.ZERO
	var best: float = reach
	for shot: Shot in _shots:
		if _clock - shot.due > due_slack:
			continue
		var d: float = shot.end.distance_to(at)
		if d < best:
			best = d
			out = shot.dir
	return out


## Sprint 68: whether a creature was hit or died within [constant WOUND_METRES] of `at` in the last
## [constant WOUND_SECONDS].
func _wounded(at: Vector3) -> bool:
	for wound: Shot in _wounds:
		if wound.end.distance_to(at) < WOUND_METRES and _clock - wound.due < WOUND_SECONDS:
			return true
	return false


## Sprint 68 (`fximpact`): a round's impact puff, left out of the picture with its halo (its light stays: it is
## not in [member _replaced]), and drawn as a white-hot core, short and small, and -- on the round's heading --
## a few sparks and a wisp of smoke, or, where a creature was just hit, a few drops of its blood and a spurt.
## Only a puff where a tracer the layer saw ends is the round's: another creator's row-1 bob (the plasma
## projectile's, `BlobKinds._kind_73`) is left as the game draws it. Nothing -- the puff included -- without the
## fire's and the smoke's colours (never a stand-in); every value from [member _rng3].
func _impact(blob: Blob) -> void:
	if _colours.fire.a <= 0.0 or _colours.smoke.a <= 0.0:
		return
	var at: Vector3 = WorldSpace.to_godot(blob.x, blob.y, blob.z)
	var dir: Vector3 = _heading_at(at, IMPACT_MATCH, IMPACT_DUE_SLACK)
	if dir == Vector3.ZERO:
		return
	var id: int = blob.get_instance_id()
	var wound: bool = _wounded(at)
	var below: Vector3 = _ground(Vector3(float(blob.x), float(blob.y), float(blob.z)))
	# The floor the particles below land on ([member _floor_now] is set by whoever throws next, as in play()).
	_floor_now = below.y if below != Vector3.INF else at.y - 1.0
	var size: float = IMPACT_SIZE * _rng3.randf_range(0.9, 1.1) * (0.85 if wound else 1.0)
	var core: Particle = _particle(P_FLASH, at - dir * 0.06, Vector3.ZERO, IMPACT_SECONDS, size, IMPACT_CORE, 0.0,
		0.0)
	# fxfix: at the particle cap the core is not made: the game's own puff then stays.
	if core != null:
		_hidden[id] = true
		_halo_gain[id] = 0.0
	# A soft bloom round the core in the fire's own colour, a third of its level: the size the eye reads.
	var bloom: Color = Color(_colours.fire.r * 0.3, _colours.fire.g * 0.3, _colours.fire.b * 0.3, 1.0)
	var _bloom: Particle = _particle(P_FLASH, at - dir * 0.06, Vector3.ZERO, IMPACT_SECONDS * 1.4, size * 2.2,
		bloom, 0.0, 0.0)
	if floor_glow and below != Vector3.INF:
		# Sprint 80 (`fxglow`): the impact lights the floor under it (after sprint 68's core: at the particle cap the
		# core comes first).
		_ground_light(at, below.y, GLOW_IMPACT, IMPACT_CORE.lerp(_colours.fire, 0.5), 0.0)
	var flat: Vector3 = Vector3(dir.x, 0.0, dir.z)
	flat = flat.normalized() if flat.length() > 0.01 else Vector3.RIGHT
	if wound and _colours.blood.a > 0.0:
		for i: int in range(4):
			var heading: Vector3 = flat.rotated(Vector3.UP, _rng3.randf_range(-0.4, 0.4))
			var lift: float = deg_to_rad(_rng3.randf_range(5.0, 35.0))
			var speed: float = _rng3.randf_range(2.5, 5.0)
			var vel: Vector3 = heading * cos(lift) * speed + Vector3.UP * sin(lift) * speed
			var drop_size: float = _rng3.randf_range(0.035, 0.05)
			var stains: bool = _rng3.randf() < SPECK_SHARE
			var seed_value: float = _rng3.randf()
			var drop: Particle = _particle(P_DROP, at, vel, 1.2, drop_size, _colours.blood, GRAVITY, 0.0)
			if drop != null and stains:
				drop.speck = _new_mark(Vector3.ZERO, atan2(heading.z, heading.x), drop_size * 4.0, drop_size * 2.6,
					_colours.blood, M_SPECK, seed_value, true)
		var spurt: Particle = _particle(P_SPURT, at, flat * 1.8 + Vector3.UP * 0.3, 0.22, 0.1, _colours.blood, 0.0,
			0.0)
		if spurt != null:
			spurt.dir = flat
		return
	var hot: Color = IMPACT_CORE.lerp(_colours.fire, 0.35)
	for i: int in range(2 + _rng3.randi_range(0, 2)):
		var heading2: Vector3 = flat.rotated(Vector3.UP, _rng3.randf_range(-0.7, 0.7))
		var lift2: float = deg_to_rad(_rng3.randf_range(10.0, 50.0))
		var speed2: float = _rng3.randf_range(4.0, 8.0)
		var vel2: Vector3 = heading2 * cos(lift2) * speed2 + Vector3.UP * sin(lift2) * speed2
		var _spark: Particle = _particle(P_SPARK, at, vel2, _rng3.randf_range(0.08, 0.16), 0.02, hot, SPARK_GRAVITY,
			0.0)
	var drift: Vector3 = Vector3(_rng3.randf_range(-0.1, 0.1), _rng3.randf_range(0.2, 0.35),
		_rng3.randf_range(-0.1, 0.1)) - flat * 0.15
	var _puff: Particle = _particle(P_SMOKE, at - flat * 0.1, drift, _rng3.randf_range(0.5, 0.8),
		_rng3.randf_range(0.07, 0.1), _lit(_colours.smoke, 2.0), 0.0, 0.0)


## Sprint 68 (`fxclose`): how bright the dimmed records are drawn this frame and the halo of a burst's muzzle
## puffs: [constant CLOSE_MIN] at or under [constant CLOSE_NEAR] metres from the camera, all of it from
## [constant CLOSE_FAR] (the game camera), by the nearest muzzle puff. Exactly 1 -- and no halo scaled -- when
## the part is off, no muzzle puff is drawn or the camera is far.
## `eye`: the camera's position (INF: read from the viewport's camera; none, nothing is held down).
func _close_gain(blobs: Array[Blob], eye: Vector3 = Vector3.INF) -> void:
	_quiet_gain = 1.0
	if _muzzle_ids.is_empty():
		return
	var gain: float = 1.0
	if eye == Vector3.INF:
		var viewport: Viewport = get_viewport() if is_inside_tree() else null
		var camera: Camera3D = viewport.get_camera_3d() if viewport != null else null
		if camera != null:
			eye = camera.global_position
	if close_limit and eye != Vector3.INF:
		var nearest: float = INF
		for blob: Blob in blobs:
			if _muzzle_ids.has(blob.get_instance_id()):
				nearest = minf(nearest, eye.distance_to(WorldSpace.to_godot(blob.x, blob.y, blob.z)))
		# Sprint 80 (`fxnear`): near the camera the layer's fuller flash replaces them: down to nothing.
		# (Only while the layer draws its own flash, `fxmuzzle`: else the puffs are the muzzle and stay dimmed.)
		gain = close_level(nearest, 0.0 if near_flash and muzzle_flash else CLOSE_MIN)
	_quiet_gain = gain
	for id: int in _muzzle_ids.keys():
		if gain < 1.0:
			_halo_gain[id] = gain
		else:
			_halo_gain.erase(id)


## Sprint 68: `floor` at or under [constant CLOSE_NEAR] metres, 1 from [constant CLOSE_FAR], linear between.
static func close_level(distance: float, floor_level: float) -> float:
	if distance >= CLOSE_FAR:
		return 1.0
	var k: float = clampf((distance - CLOSE_NEAR) / (CLOSE_FAR - CLOSE_NEAR), 0.0, 1.0)
	return floor_level + (1.0 - floor_level) * k


## Sprint 67 (`fxblood`): the game's live blood cards, followed. A card first seen gets its fixed look (from
## [member _rng2], in the pool's slot order); a card whose record is gone lets its droplet fall on.
func _follow_cards(blobs: Array[Blob], current: Dictionary) -> void:
	if not _cards_drawn():
		return
	for blob: Blob in blobs:
		if blob.class_id != 0 or not CARD_KINDS.has(blob.kind) or not blob.alive:
			continue
		var id: int = blob.get_instance_id()
		var card: Card = null
		if _cards.has(id):
			card = _cards[id]
		else:
			card = Card.new()
			card.blob = blob
			card.life0 = maxi(blob.life, 1)
			card.size = CARD_DROP * _rng2.randf_range(0.8, 1.25)
			for i: int in range(CARD_SATELLITES):
				var a: float = _rng2.randf() * TAU
				card.spread.append(Vector2(cos(a), sin(a)))
				card.shares.append(_rng2.randf_range(0.35, 0.6))
			_cards[id] = card
		if blob.delay == 0:
			card.last_pos = WorldSpace.to_godot(blob.x, blob.y, blob.z)
			card.last_vel = WorldSpace.to_godot_v(Vector3(float(blob.vx), float(blob.vy), float(blob.vz))) \
				* TICKS_PER_SECOND
			card.drawn = true
	for id: int in _cards.keys():
		var card2: Card = _cards[id]
		if current.has(id) and card2.blob.alive:
			continue
		_cards.erase(id)
		if not card2.drawn:
			continue
		# The record is gone (its life ran out in the air): its droplet falls on to the floor under it.
		var speck_seed: float = _rng2.randf()
		var leaves: bool = _rng2.randf() < CARD_SPECK_SHARE
		var floor_at: Vector3 = _ground(Vector3(WorldSpace.from_godot(card2.last_pos)))
		if floor_at == Vector3.INF or card2.last_pos.y <= floor_at.y:
			continue
		var drop: Particle = _particle(P_DROP, card2.last_pos, card2.last_vel, 1.2, card2.size * 0.8,
			_colours.blood, GRAVITY, 0.0)
		if drop != null:
			drop.floor_y = floor_at.y
			if leaves:
				var heading: float = atan2(card2.last_vel.z, card2.last_vel.x)
				drop.speck = _new_mark(Vector3.ZERO, heading, card2.size * 3.5, card2.size * 2.4, _colours.blood,
					M_SPECK, speck_seed, true)


## Sprint 67 (`fxmuzzle`): a burst's own muzzle puffs (the tracer creator's zoom bobs: kind 50, row 0, aux 10,
## born with the rounds' cartridge cases) are drawn dimmed ([constant MUTE]) while the layer draws each round's
## flash; their light stays (not in [member _replaced]). Puffs born without a case are some other creator's.
func _dim_muzzle_puffs(fresh: Array[Blob]) -> void:
	# Only where a flash is drawn in its place: the case is played (its colour read) and the flash has its colours.
	if _colours.fire.a <= 0.0 or _colours.smoke.a <= 0.0 or _colours.brass.a <= 0.0:
		return
	var cased: bool = false
	for blob: Blob in fresh:
		if blob.class_id == 0 and blob.kind == CASE_KIND and blob.life == CASE_LIFE:
			cased = true
			break
	if not cased:
		return
	for blob: Blob in fresh:
		if blob.class_id == 2 and blob.kind == LARGE_KIND and blob.rot_x == MUZZLE_BOB_ROW 				and blob.aux == MUZZLE_BOB_AUX:
			_muted[blob.get_instance_id()] = true
			if close_limit:
				_muzzle_ids[blob.get_instance_id()] = true


## Whether the game's blood cards are drawn by the layer (and left out of the models): `fxblood` on, the layer
## on, and the blood's colour read (never a stand-in).
func _cards_drawn() -> bool:
	return active and blood_cards and _colours.blood.a > 0.0


## The game's turns, followed: every change of the counter is one turn played.
func _follow_turns() -> void:
	if not _turn_of.is_valid():
		return
	var turn: int = DictRead.as_int(_turn_of.call())
	if turn < 0:
		return
	if _last_turn >= 0 and turn != _last_turn:
		_turns += 1
		# A turn is a step in age: every mark's look changes at once.
		_marks_dirty = true
	_last_turn = turn


## The events a frame's births mean. Pure: the same births, the same answer. Births come in the pool's slot
## order, which is the order the creators made them in, so each *target's* records are one run and a
## target's event is placed at the run's first record.
static func classify(born: Array[Blob]) -> Array[Event]:
	var cards: Array[Blob] = []
	var bursts: Array[Blob] = []
	var puffs: Array[Blob] = []
	var larges: Array[Blob] = []
	var singles: Array[Blob] = []
	var cases: Array[Blob] = []
	var fires: Array[Blob] = []
	for blob: Blob in born:
		if blob.class_id == 2 and blob.kind == LARGE_KIND and blob.life == BLAST_LIFE \
				and (blob.rot_x == 0 or blob.rot_x == 2) and blob.vx == 0 and blob.vy == 0 and blob.vz == 0:
			fires.append(blob)
		elif blob.class_id == 0 and CARD_KINDS.has(blob.kind):
			if blob.life >= BURST_LIFE:
				bursts.append(blob)
			else:
				cards.append(blob)
		elif blob.class_id == 0 and blob.kind == CASE_KIND and blob.life == CASE_LIFE:
			cases.append(blob)
		elif blob.class_id == 2 and blob.kind == PUFF_KIND and blob.rot_x == PUFF_ROW:
			puffs.append(blob)
		elif blob.class_id == 2 and blob.kind == LARGE_KIND and blob.rot_x == LARGE_ROW 				and (blob.vx != 0 or blob.vy != 0 or blob.vz != 0):
			# The spray throws every record (`vz` from 100, less `d_z` across a storey); a zoom bob of the same
			# kind and row -- the puff a tracer leaves where it ends, `BlobPrograms.zoombob` -- stands still and is
			# no wound.
			larges.append(blob)
		elif blob.class_id == 2 and blob.kind == DEATH_PUFF_KIND and blob.rot_x == DEATH_PUFF_ROW \
				and blob.life == DEATH_PUFF_LIFE:
			singles.append(blob)
	var events: Array[Event] = []
	_targets(cards, HIT_COUNT, HIT_BLOOD, DEATH_BLOOD, false, events)
	_targets(larges, LARGE_HIT_COUNT, HIT_BLOOD, DEATH_BLOOD, true, events)
	_targets(puffs, HIT_COUNT, HIT_ARMOUR, DEATH_ARMOUR, false, events)
	for i: int in range(0, bursts.size(), BURST_COUNT):
		events.append(_event(DEATH_BLOOD, bursts.slice(i, i + BURST_COUNT), false))
	for blob: Blob in singles:
		events.append(_event(DEATH_ARMOUR, [blob], false))
	# One death is one death, whatever number of creators fired for it.
	var out: Array[Event] = []
	for event: Event in events:
		var repeat: Event = null
		if event.type >= DEATH_BLOOD:
			for kept: Event in out:
				# Within one family only: a creature's death beside a marine's is two deaths.
				if kept.type == event.type and WorldSpace.to_godot_v(kept.pos).distance_to(
						WorldSpace.to_godot_v(event.pos)) < SAME_DEATH_METRES:
					repeat = kept
		if repeat == null:
			out.append(event)
		else:
			# Its records are still the death's: a marine's spray of puffs is muted with the death it joined.
			repeat.mute_ids.append_array(event.mute_ids)
	var from: int = 0
	while from < fires.size():
		var count: int = _blast_run(fires, from)
		if count < BLAST_LEAST:
			from += 1
			continue
		var group: Array = fires.slice(from, from + count)
		from += count
		var blast: Event = _event(EXPLOSION, group, false)
		for blob: Blob in group:
			blast.records.append(Vector4(float(blob.x), float(blob.y), float(blob.z), float(blob.delay)))
			blast.record_ids.append(blob.get_instance_id())
		out.append(blast)
	for blob: Blob in cases:
		var case_event: Event = _event(CASING, [blob], false)
		case_event.vel = Vector3(float(blob.vx), float(blob.vy), float(blob.vz))
		case_event.delay = blob.delay
		out.append(case_event)
	return out


## How many records from `from` on are one explosion as `BlobPrograms.fire_explosion` throws it: three to a ring,
## the ring as the delay, the row turning at the fifth ring, each ring [constant BLAST_RISE] above the last, all
## within one scatter box. A volley's tracer bobs share the other fields but all come with delay 0.
static func _blast_run(fires: Array[Blob], from: int) -> int:
	var low: Vector3i = Vector3i(fires[from].x, fires[from].y, fires[from].z)
	var high: Vector3i = low
	var count: int = 0
	while count < BLAST_RECORDS and from + count < fires.size():
		var blob: Blob = fires[from + count]
		var ring: int = floori(float(count) / float(BLAST_RING))
		if blob.delay != ring or blob.rot_x != (0 if ring < BLAST_TURN_RING else 2):
			break
		var at: Vector3i = Vector3i(blob.x, blob.y, blob.z - ring * BLAST_RISE)
		low = low.min(at)
		high = high.max(at)
		var box: Vector3i = high - low
		if box.x >= BLAST_SPREAD or box.y >= BLAST_SPREAD or box.z >= BLAST_DEPTH:
			break
		count += 1
	return count


## One signature's births in creation order, split by target: a run of `hit_count` slow records is one
## target's hit; what is left is deaths, in runs of the spray sizes ([constant SPRAY_DEATH_COUNTS]).
static func _targets(list: Array[Blob], hit_count: int, hit: int, death: int, large: bool,
		out: Array[Event]) -> void:
	var rest: Array[Blob] = []
	var i: int = 0
	# fxfix: a large creature's hit is four records of `100..199 + d_z` (over the small window once the shot is
	# steeper than about 30 degrees down), its deaths 15 or 35: a run of exactly the hit count is the hit.
	var whole: bool = large and list.size() == hit_count
	while i < list.size():
		if i + hit_count <= list.size() and (whole or _slow(list, i, hit_count)):
			out.append(_event(hit, list.slice(i, i + hit_count), large))
			i += hit_count
		else:
			rest.append(list[i])
			i += 1
	if rest.is_empty():
		return
	# Deaths: the total is the sum of calls of 15 and 35 -- 15s first -- and a total that is neither is one event.
	var sizes: Array[int] = []
	var left: int = rest.size()
	var big: int = 0
	while left - big * SPRAY_DEATH_COUNTS[1] >= 0 and (left - big * SPRAY_DEATH_COUNTS[1]) % SPRAY_DEATH_COUNTS[0] != 0:
		big += 1
	if left - big * SPRAY_DEATH_COUNTS[1] < 0 or large:
		sizes.append(left)
	else:
		for _a: int in range((left - big * SPRAY_DEATH_COUNTS[1]) / SPRAY_DEATH_COUNTS[0]):
			sizes.append(SPRAY_DEATH_COUNTS[0])
		for _b: int in range(big):
			sizes.append(SPRAY_DEATH_COUNTS[1])
	var at: int = 0
	for size: int in sizes:
		if size > 0:
			out.append(_event(death, rest.slice(at, at + size), large))
		at += size


static func _slow(list: Array[Blob], from: int, count: int) -> bool:
	for i: int in range(from, from + count):
		if list[i].vz > HIT_VZ_MAX:
			return false
	return true


static func _event(type: int, group: Array, large: bool) -> Event:
	var event: Event = Event.new()
	var vel: Vector3 = Vector3.ZERO
	for item: Variant in group:
		var blob: Blob = item
		vel += Vector3(float(blob.vx), float(blob.vy), float(blob.vz))
		if blob.class_id == 2 and blob.kind == PUFF_KIND and blob.rot_x == PUFF_ROW:
			event.mute_ids.append(blob.get_instance_id())
	event.n = group.size()
	event.type = type
	# The first birth, not the mean: the creators walk their scatter record by record, so the mean drifts
	# by a metre while the first record is one step from where the effect was aimed.
	var first: Blob = group[0]
	event.pos = Vector3(float(first.x), float(first.y), float(first.z))
	event.vel = vel / float(event.n)
	event.large = large
	# 35 is mode 2's scatter of +-3 m: a bigger event; a large creature is bigger than a marine by the engine's
	# own size flag, and 1.6 is what reads right beside the 2 m spider on the board.
	event.scale = 1.6 if large else (1.3 if event.n >= SPRAY_DEATH_COUNTS[1] else 1.0)
	return event


# --- what we add --------------------------------------------------------------------------------------

## Play one event: its particles and light now, its marks on the floor. Public so a harness can fire one on
## demand. Every random value is drawn here, in a fixed order.
func play(event: Event) -> void:
	if event.type == EXPLOSION:
		_explosion(event)
		return
	var pos_e: Vector3 = event.pos
	var centre: Vector3 = _ground(pos_e)
	if centre == Vector3.INF:
		return
	if event.type == CASING:
		if _colours.brass.a <= 0.0:
			_refuse("casing", "the colour it takes from the game's own data could not be read")
			return
		_floor_now = centre.y
		_casing(pos_e, event.vel, event.delay, centre.y)
		played[CASING] += 1
		return
	var needs_blood: bool = event.type == HIT_BLOOD or event.type == DEATH_BLOOD
	var colour: Color = (_colours.large if event.large else _colours.blood) if needs_blood \
		else _colours.fire
	if colour.a <= 0.0:
		_refuse("large" if event.large and needs_blood else ("blood" if needs_blood else "armour"),
			"the colour it takes from the game's own data could not be read")
		return
	if not needs_blood and _colours.smoke.a <= 0.0:
		_refuse("armour", "the smoke colour could not be read")
		return
	_floor_now = centre.y
	var at: Vector3 = WorldSpace.to_godot(int(pos_e.x), int(pos_e.y), int(pos_e.z))
	# The creators start a hit's spray a step towards the shooter off the cell's middle: that offset is the
	# direction the game's own blood already flies, so ours leaves the same way. Under 0.12 m (an eighth of
	# the 1 m step they take) there is no direction: a death's spray is omnidirectional.
	var off: Vector3 = Vector3(at.x - centre.x, 0.0, at.z - centre.z)
	var dir: Vector3 = off.normalized() if off.length() > 0.12 else Vector3.ZERO
	if needs_blood:
		_blood(event.type == DEATH_BLOOD, at, centre, dir, event.scale, colour)
		# Sprint 68: after iteration 3's draws, from their own generator.
		if impacts:
			# A round's impact near it is the creature's ([method _impact]); forgotten in [method _births_68].
			var wound: Shot = Shot.new()
			wound.end = at
			wound.due = _clock
			_wounds.append(wound)
		# Sprint 80 (`fxburst`): the shooter's side from the last round's muzzle, where one was seen -- the creators'
		# offset rounds into the next cell when it is a half step off the middle and then points at the creature
		# (qa/sprint80/NOTES.md); without a muzzle, the offset as before.
		var toward: Vector3 = dir
		if hit_burst:
			var from: Vector3 = _from_shooter(at)
			if from != Vector3.ZERO:
				toward = -from
		if event.type == HIT_BLOOD and impacts:
			_hit_spray(at, centre, toward, event.scale, colour)
		elif event.type == DEATH_BLOOD and death_burst:
			_death_burst(at, centre, toward, event.scale, colour)
		# Sprint 80: after sprint 68's draws; what is drawn at random from [member _rng4].
		var death: bool = event.type == DEATH_BLOOD
		if floor_glow and _colours.fire.a > 0.0:
			# Sprint 81 (`fxpeak`): a death's floor light smaller and dimmer (it washed the body out).
			var spec: Vector3 = GLOW_DEATH if death else GLOW_HIT
			if death and peak_cap:
				spec = Vector3(spec.x * PEAK_GROUND.x, spec.y, spec.z * PEAK_GROUND.y)
			_ground_light(at, centre.y, spec, _colours.fire.lerp(_lit(colour, 2.5), 0.35), 0.0)
		if hit_burst:
			if death:
				_death_flash(at, centre, toward, event.scale, colour)
			else:
				_hit_jets(at, centre, toward, event.scale, colour)
		# Sprint 81 (`fxblank`): a round fired from beside the creature; after sprint 80's draws, from [member _rng5].
		if point_blank and _colours.fire.a > 0.0:
			var tip: Vector3 = _blank_muzzle(centre)
			if tip != Vector3.INF:
				_point_blank(tip, at, centre, event.scale, colour, death)
	else:
		_armour(event.type == DEATH_ARMOUR, at, centre, dir, event.scale)
		# The game's white puffs of this hit are drawn dimmed (only the row-5 puffs: a death puff keeps its own).
		for id: int in event.mute_ids:
			_muted[id] = true
			_replaced[id] = true
	played[event.type] += 1


## Sprint 301 (`fxexplo`): an explosion. The game's flat fire puffs are left out of the picture (their light and
## the records stay) and drawn as volumes where and when they are thrown ([XxiBlast]), with a hot flash, sparks
## and embers, a strong light on the hall and the bodies, and on the floor a lasting scorch with cooling embers
## and the fragments it threw.
func _explosion(event: Event) -> void:
	if not explosions or _blast == null or event.records.is_empty():
		return
	if _colours.fire.a <= 0.0:
		_refuse("explosion", "the colour it takes from the game's own data could not be read")
		return
	var mean: Vector3 = Vector3.ZERO
	var low: float = INF
	for record: Vector4 in event.records:
		mean += Vector3(record.x, record.y, record.z)
		low = minf(low, record.z)
	mean /= float(event.records.size())
	mean.z = low
	var cell: Vector3 = _ground(mean)
	if cell == Vector3.INF:
		return
	var flat: Vector3 = WorldSpace.to_godot_v(mean)
	var centre: Vector3 = Vector3(flat.x, cell.y, flat.z)
	var records: Array[Vector4] = []
	for record: Vector4 in event.records:
		var at: Vector3 = WorldSpace.to_godot_v(Vector3(record.x, record.y, record.z))
		records.append(Vector4(at.x, at.y, at.z, record.w / TICKS_PER_SECOND))
	for id: int in event.record_ids:
		_hidden[id] = true
		_halo_gain[id] = 0.0
	_blast.burst(centre, records, _rng6)
	_floor_now = centre.y
	var heart: Vector3 = centre + Vector3.UP * 0.6
	_flash(heart, Color(1.0, 0.8, 0.45), 1.1)
	for i: int in BLAST_SPARKS:
		var way: Vector3 = Vector3(_rng6.randf_range(-1.0, 1.0), _rng6.randf_range(0.2, 1.3),
			_rng6.randf_range(-1.0, 1.0)).normalized()
		var _s: Particle = _particle(P_SPARK, heart, way * _rng6.randf_range(1.5, 5.0), _rng6.randf_range(0.35, 1.1),
			_rng6.randf_range(0.01, 0.018), _colours.fire.lerp(SPARK_CORE, _rng6.randf()), SPARK_GRAVITY,
			_rng6.randf_range(0.0, 0.12))
	# The light: the blast, the fire still standing, and the glow of what is left.
	_pulse(heart, Color(1.0, 0.5, 0.14), 6.0, 13.0, 0.3, 0.0, 1.0)
	_gutter()
	_pulse(centre + Vector3.UP * 1.0, Color(1.0, 0.36, 0.07), 3.4, 10.0, 0.7, 0.14, 1.0)
	_gutter()
	_pulse(centre + Vector3.UP * 0.35, Color(1.0, 0.26, 0.04), 1.3, 5.0, 2.6, 0.55, 0.6)
	_gutter()
	_ground_light(centre, centre.y, Vector3(4.2, 0.9, 0.55), Color(1.0, 0.45, 0.12), 0.0)
	_ground_light(centre, centre.y, Vector3(1.8, 2.8, 0.16), Color(1.0, 0.3, 0.04), 0.5)
	_add_mark(_new_mark(centre, _rng6.randf() * TAU, 3.9, 3.9, Color(0.075, 0.062, 0.052), M_BLAST, _rng6.randf(),
		false, false))
	for i: int in BLAST_CHUNKS:
		var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, _rng6.randf() * TAU)
		var size: float = _rng6.randf_range(0.09, 0.3)
		var lump: Mark = _new_mark(centre + way * _rng6.randf_range(0.35, 1.45), _rng6.randf() * TAU, size,
			size * _rng6.randf_range(0.5, 0.9), Color(0.2, 0.17, 0.15), M_LUMP, _rng6.randf(), false, false)
		lump.of_blast = true
		_add_mark(lump, _rng6.randf_range(0.2, 0.55))
	for i: int in BLAST_FLYING:
		var way: Vector3 = Vector3(_rng6.randf_range(-1.0, 1.0), _rng6.randf_range(0.6, 2.2),
			_rng6.randf_range(-1.0, 1.0)).normalized()
		var _g: Particle = _particle(P_GIB, heart, way * _rng6.randf_range(2.5, 5.5), _rng6.randf_range(0.6, 1.1),
			_rng6.randf_range(0.02, 0.05), Color(0.06, 0.05, 0.045), GRAVITY, 0.0)
	blasts_played += 1


## Sprint 330: the other explosions born this frame ([XxiBursts]).
func _births_set3(fresh: Array[Blob]) -> void:
	if not set3 or _blast == null:
		return
	var covered: Array[Vector3] = []
	for event: Event in classify(fresh):
		if event.type == EXPLOSION and explosions:
			covered.append(event.pos)
	for burst: XxiBursts.Burst in XxiBursts.classify(fresh, _model_name, covered):
		_set3(burst)


func _model_name(blob: Blob) -> String:
	return _models.name_of(blob) if _models != null else ""


## Sprint 330: one of them. A mine's flat plume records are left out of the picture; the game's thrown pieces
## (models) stay and get a hot streak along their own flight for their own life, with the fireball (raised, so a
## crate in front does not hide it), a light and a scorch about them.
func _set3(burst: XxiBursts.Burst) -> void:
	if _colours.fire.a <= 0.0:
		_refuse("set3", "the colour it takes from the game's own data could not be read")
		return
	var cell: Vector3 = _ground(burst.pos)
	if cell == Vector3.INF:
		return
	var type: int = burst.type
	var flat: Vector3 = WorldSpace.to_godot_v(burst.pos)
	var centre: Vector3 = Vector3(flat.x, cell.y, flat.z)
	var heart: Vector3 = centre + Vector3.UP * 0.5
	var seconds: float = float(burst.ticks()) / TICKS_PER_SECOND
	_floor_now = centre.y
	if type == XxiBursts.SHOCK:
		var per_tick: float = 0.0
		for shock: Blob in burst.records:
			_debris_hidden[shock.get_instance_id()] = true
			per_tick = maxf(per_tick, WorldSpace.to_godot_v(Vector3(float(shock.vx), float(shock.vy), 0.0)).length())
		# Kind 13 coasts v := v - v/20 per tick: the radius after n ticks is v0 * 20 * (1 - (19/20)^n).
		var _ring: Particle = _particle(P_RING, centre, Vector3.ZERO, maxf(seconds, 0.2), per_tick,
			RING_COLOUR, 0.0, 0.0)
		if burst.lit:
			var shock_light: Vector2 = XxiBursts.LIGHT[type]
			_pulse(heart, Color(1.0, 0.6, 0.24), shock_light.x, shock_light.y, 0.25, 0.0, 1.0)
			_gutter()
		set3_played[type] += 1
		return
	for blob: Blob in burst.records:
		var id: int = blob.get_instance_id()
		if type == XxiBursts.MINE:
			_hidden[id] = true
			_halo_gain[id] = 0.0
			continue
		# Replace oversized debris facets with their velocity-matched streaks.
		_debris_hidden[id] = true
		var at: Vector3 = WorldSpace.to_godot_v(Vector3(float(blob.x), float(blob.y), float(blob.z)))
		var vel: Vector3 = (WorldSpace.to_godot_v(Vector3(float(blob.x + blob.vx), float(blob.y + blob.vy),
			float(blob.z + blob.vz))) - at) * TICKS_PER_SECOND
		at.y = maxf(at.y, centre.y + 0.25)
		var life: float = float(blob.life) / TICKS_PER_SECOND
		var wait: float = float(blob.delay) / TICKS_PER_SECOND
		var reach: float = minf(life, 1.1)
		var _s: Particle = _particle(P_SPARK, at, vel.limit_length(6.0), reach * _rng6.randf_range(0.6, 1.0),
			_rng6.randf_range(0.016, 0.03), _colours.fire.lerp(SPARK_CORE, _rng6.randf()),
			0.4 if type == XxiBursts.SHOCK else SPARK_GRAVITY, wait)
	var size: float = XxiBursts.SIZE[type]
	var light: Vector2 = XxiBursts.LIGHT[type]
	# A spot's light comes from its strongest burst: the first flash is orange-white, then a short red tail.
	if burst.lit:
		_pulse(heart, Color(1.0, 0.6, 0.24), light.x, light.y, 0.25, 0.0, 1.0)
		_gutter()
		_pulse(centre + Vector3.UP * 0.35, Color(1.0, 0.28, 0.05), light.x * 0.14, light.y * 0.5, 0.9, 0.2, 0.6)
		_gutter()
		_ground_light(centre, centre.y, Vector3(light.y * 0.3, light.x * 0.2, 0.3), Color(1.0, 0.42, 0.1), 0.0)
	if size > 0.0 and burst.fire:
		var high: Vector3 = centre + Vector3.UP * (0.5 + size)
		_flash(high, Color(0.55, 0.27, 0.055), size * 0.85)
		_blast.pop(centre, size, XxiBursts.SMOKE[type], seconds, _rng6)
		for i: int in int(size * 16.0):
			var way: Vector3 = Vector3(_rng6.randf_range(-1.0, 1.0), _rng6.randf_range(0.2, 1.3),
				_rng6.randf_range(-1.0, 1.0)).normalized()
			var _e: Particle = _particle(P_SPARK, high, way * _rng6.randf_range(1.2, 4.0) * (0.5 + size * 0.5),
				minf(_rng6.randf_range(0.3, 0.9), seconds), _rng6.randf_range(0.012, 0.022),
				_colours.fire.lerp(SPARK_CORE, _rng6.randf()), SPARK_GRAVITY, _rng6.randf_range(0.0, 0.1))
	if XxiBursts.SCORCH[type] > 0.0:
		var width: float = XxiBursts.SCORCH[type]
		_add_mark(_new_mark(centre, _rng6.randf() * TAU, width, width, Color(0.075, 0.062, 0.052), M_BLAST,
			_rng6.randf(), false, false))
	set3_played[type] += 1


## Sprint 305: the debris born with `event`'s explosion and beside it is left out of the models.
func _leave_out_debris(event: Event, fresh: Array[Blob]) -> void:
	if _models == null:
		return
	for blob: Blob in fresh:
		if blob.class_id == 0 and absf(float(blob.x) - event.pos.x) <= BLAST_DEBRIS_REACH \
				and absf(float(blob.y) - event.pos.y) <= BLAST_DEBRIS_REACH \
				and _models.name_of(blob).begins_with(BLAST_DEBRIS):
			_debris_hidden[blob.get_instance_id()] = true


## Sprint 301: the last light thrown gutters as a fire's does.
func _gutter() -> void:
	if not _pulses.is_empty():
		_pulses[_pulses.size() - 1].flicker = BLAST_FLICKER


## Blood: a few streams -- droplets thrown one after another along one heading, so they read as an arc in
## the air and as a trail of specks on the floor ending in a splat where the stream comes down -- and a few
## loose droplets; a death's pool spreads under the body. Iteration 3: the pool and the splats lie in the
## floor when it takes them ([method _add_mark]), and the impact's pulse is wider and longer.
func _blood(death: bool, at: Vector3, centre: Vector3, dir: Vector3, scale: float, blood: Color) -> void:
	var streams: int = 3 if death else 2
	var per_stream: int = 5 if death else 4
	var loose: int = roundi((10.0 if death else 3.0) * scale)
	_mist(at, blood, 0.22 * scale * (1.3 if death else 1.0), 0.22)
	# The pulse takes the anim page's fire tile (the impact's own sprite); without it there is no pulse (never a
	# stand-in colour).
	if _colours.fire.a > 0.0:
		var level: Vector3 = DEATH_PULSE if death else HIT_PULSE
		if floor_glow:
			# Sprint 80 (`fxglow`): stronger, and on the bodies near it (the target, a shooter beside it). Sprint 81
			# (`fxpeak`): a death's no stronger than before sprint 80 (its wash whitened the hall round the body).
			var gain: float = PEAK_PULSE_GAIN if peak_cap and death else GLOW_PULSE_GAIN
			_pulse(at, _colours.fire, level.x * gain, level.y, level.z, 0.0, GLOW_PULSE_BODY)
		else:
			_pulse(at, _colours.fire, level.x, level.y, level.z)
	else:
		_refuse("pulse", "the fire colour it takes from the anim page could not be read")
	var land_far: float = 0.0
	var main_heading: Vector3 = dir
	for s: int in range(streams):
		var a: float = _rng.randf() * TAU
		var heading: Vector3 = Vector3(cos(a), 0.0, sin(a))
		if dir != Vector3.ZERO and not (death and s > 0):
			heading = dir.rotated(Vector3.UP, _rng.randf_range(-0.35, 0.35))
		if s == 0:
			main_heading = heading
		var lift: float = deg_to_rad(_rng.randf_range(32.0, 55.0))
		var speed: float = _rng.randf_range(2.8, 4.0) * (1.0 + 0.15 * float(scale > 1.2))
		var base: float = _rng.randf_range(0.042, 0.056) * scale
		for k: int in range(per_stream):
			var v: float = speed * (1.0 - 0.07 * float(k))
			var vel: Vector3 = heading * cos(lift) * v + Vector3.UP * sin(lift) * v
			var size: float = base * (1.0 - 0.1 * float(k))
			var drop: Particle = _particle(P_DROP, at, vel, 1.6, size, blood, GRAVITY, 0.03 * float(k))
			var speck_len: float = size * _rng.randf_range(4.0, 6.0)
			var speck_wid: float = size * _rng.randf_range(2.2, 3.0)
			var speck_seed: float = _rng.randf()
			if drop != null:
				drop.speck = _new_mark(Vector3.ZERO, atan2(heading.z, heading.x), speck_len, speck_wid, blood,
					M_SPECK, speck_seed, true)
		# Where this stream comes down, roughly: the splat is laid there.
		var flight: float = (v_up(speed, lift) + sqrt(maxf(v_up(speed, lift) ** 2 + 2.0 * GRAVITY * (at.y - centre.y),
			0.0))) / GRAVITY
		if s == 0:
			land_far = speed * cos(lift) * flight
	for i: int in range(loose):
		var a2: float = _rng.randf() * TAU
		var heading2: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		if dir != Vector3.ZERO and _rng.randf() < 0.6:
			heading2 = dir.rotated(Vector3.UP, _rng.randf_range(-0.9, 0.9))
		var lift2: float = deg_to_rad(_rng.randf_range(15.0, 65.0))
		var speed2: float = _rng.randf_range(1.4, 3.4) * (1.35 if death else 1.0)
		var vel2: Vector3 = heading2 * cos(lift2) * speed2 + Vector3.UP * sin(lift2) * speed2
		var size2: float = _rng.randf_range(0.03, 0.048) * scale
		var drop2: Particle = _particle(P_DROP, at, vel2, 1.4, size2, blood, GRAVITY, 0.0)
		var leaves: bool = _rng.randf() < SPECK_SHARE
		var seed2: float = _rng.randf()
		if drop2 != null and leaves:
			drop2.speck = _new_mark(Vector3.ZERO, atan2(heading2.z, heading2.x), size2 * 4.0, size2 * 2.6, blood,
				M_SPECK, seed2, true)
	var main_seed: float = _rng.randf()
	if death:
		# The pool under the body, spreading from the moment the body is down.
		_add_mark(_new_mark(centre, _rng.randf() * TAU, 1.5 * scale, 1.1 * scale, blood, M_POOL, main_seed,
			false), 0.25)
		for i: int in range(3):
			var sa: float = _rng.randf() * TAU
			var d: float = _rng.randf_range(0.9, 1.6) * scale
			_add_mark(_new_mark(centre + Vector3(cos(sa), 0.0, sin(sa)) * d, sa, 0.42, 0.3, blood, M_SPLAT,
				_rng.randf(), false), 0.45)
	else:
		# The splat where the main stream lands, long along it; it appears as the stream comes down.
		var reach: float = clampf(land_far, 0.5, 2.2)
		var spot: Vector3 = Vector3(at.x, centre.y, at.z) + main_heading * reach * 0.85
		_add_mark(_new_mark(spot, atan2(main_heading.z, main_heading.x), 0.75 * scale, 0.45 * scale, blood,
			M_SPLAT, main_seed, false), 0.45)


static func v_up(speed: float, lift: float) -> float:
	return speed * sin(lift)


## A marine hit, iteration 3: sized for the game camera (a marine is about 75 pixels) and still restrained
## (target 2a). A hot flash over the plate; a fan of bright streaks thrown back off the hit side that fall and
## skip once on the deck; glowing fragments that drop and cool; dark flecks of plate and paint; a scorch on the
## armour's hit side for a moment; a wisp of smoke; the light pulse; and the chip the round leaves on the deck
## beside the target. A death is the same, larger, with a scorch under the body.
func _armour(death: bool, at: Vector3, centre: Vector3, dir: Vector3, scale: float) -> void:
	var fire: Color = _colours.fire
	# Hot, not white: the fire tile pulled towards a yellow-white core (critic round 1: white needles read cold).
	var hot: Color = fire.lerp(SPARK_CORE, 0.45)
	_flash(at, fire.lerp(SPARK_CORE, 0.25), (0.42 if death else 0.32) * scale)
	var level: Vector3 = ARMOUR_DEATH_PULSE if death else ARMOUR_PULSE
	_pulse(at, hot, level.x, level.y, level.z)
	var a0: float = _rng.randf() * TAU
	# The hit side: towards the shooter (the spray's offset), else a side drawn now.
	var side: Vector3 = dir if dir != Vector3.ZERO else Vector3(cos(a0), 0.0, sin(a0))
	var face: Vector3 = at + side * 0.18
	var sparks: int = roundi((14.0 if death else 10.0) * scale)
	for i: int in range(sparks):
		# The round glances off the plate: the sparks fan out to the flanks and up, off the line of fire (so they
		# never fly back at the shooter), alternately to either side.
		var flank: float = (1.0 if i % 2 == 0 else -1.0) * _rng.randf_range(0.7, 1.9)
		var heading: Vector3 = side.rotated(Vector3.UP, flank)
		var lift: float = deg_to_rad(_rng.randf_range(15.0, 60.0))
		var speed: float = _rng.randf_range(5.0, 9.0)
		var vel: Vector3 = heading * cos(lift) * speed + Vector3.UP * sin(lift) * speed
		var life: float = _rng.randf_range(0.4, 0.7)
		var _spark: Particle = _particle(P_SPARK, face, vel, life, 0.045, hot, SPARK_GRAVITY, 0.0)
	var soot: Color = Color(_colours.smoke.r * 0.25, _colours.smoke.g * 0.25, _colours.smoke.b * 0.25, 1.0)
	for i: int in range(6 if death else 4):
		var heading3: Vector3 = side.rotated(Vector3.UP, _rng.randf_range(-1.6, 1.6))
		var lift3: float = deg_to_rad(_rng.randf_range(30.0, 65.0))
		var speed3: float = _rng.randf_range(1.8, 3.2)
		var vel3: Vector3 = heading3 * cos(lift3) * speed3 + Vector3.UP * sin(lift3) * speed3
		var frag: Particle = _particle(P_FRAG, face, vel3, _rng.randf_range(0.8, 1.1), 0.075, fire, GRAVITY, 0.0)
		var ember_seed: float = _rng.randf()
		if frag != null:
			frag.speck = _new_mark(Vector3.ZERO, atan2(heading3.z, heading3.x), 0.14, 0.11, soot, M_SCORCH,
				ember_seed, true)
	# Dark flecks of plate and paint: the smoke tile's grey taken down, lit by the hall as they tumble.
	var fleck: Color = Color(_colours.smoke.r * 0.6, _colours.smoke.g * 0.55, _colours.smoke.b * 0.55, 1.0)
	for i: int in range(8 if death else 5):
		var heading4: Vector3 = side.rotated(Vector3.UP, _rng.randf_range(-1.0, 1.0))
		var lift4: float = deg_to_rad(_rng.randf_range(20.0, 70.0))
		var speed4: float = _rng.randf_range(2.0, 4.5)
		var vel4: Vector3 = heading4 * cos(lift4) * speed4 + Vector3.UP * sin(lift4) * speed4
		var bit: Particle = _particle(P_FLECK, face, vel4, _rng.randf_range(0.9, 1.3), _rng.randf_range(0.022, 0.034),
			fleck, GRAVITY, 0.0)
		var spin: float = _rng.randf() * TAU
		if bit != null:
			bit.spin = spin
	var smoke: Color = _lit(_colours.smoke, 2.0)
	for i: int in range(2 if death else 1):
		var drift: Vector3 = Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(0.3, 0.6),
			_rng.randf_range(-0.3, 0.3)) + side * 0.3
		var life2: float = _rng.randf_range(0.6, 0.9)
		var size: float = _rng.randf_range(0.16, 0.24) * scale
		var _puff: Particle = _particle(P_SMOKE, face, drift, life2, size, smoke, 0.0, 0.0)
	# The scorch on the armour: where the round struck, held for a moment (drawn towards the camera, over the
	# plate, see _draw_particles).
	var _scorch: Particle = _particle(P_SCORCH, face + Vector3.UP * 0.05, Vector3.ZERO, SCORCH_SECONDS,
		(0.2 if death else 0.16) * scale, soot, 0.0, 0.0)
	var sa: float = _rng.randf() * TAU
	var seed_value: float = _rng.randf()
	var turn: float = _rng.randf_range(-0.6, 0.6)
	if death:
		_add_mark(_new_mark(centre, sa, 1.4 * scale, 1.4 * scale, soot, M_SCORCH_POOL, seed_value, false))
	else:
		# The round's chip: beside the target, on the shooter's side (where the deflected round struck).
		var spot: Vector3 = centre + side.rotated(Vector3.UP, turn) * 0.7
		_add_mark(_new_mark(spot, sa, 0.5 * scale, 0.36 * scale, soot, M_CHIP, seed_value, false))


## fxfix: `aBlob_CreateMachineGun` throws two cases a burst, signs +1 and -1, with one delay: only the +1 case is
## the shot (its velocity turned a quarter is the round's heading), the other would draw a flash, sparks and smoke
## back into the shooter. The burst's own tracer says which: the nearest same-delay tracer of the frame; the case
## counts when its heading and that tracer's step point the same way. A burst with no tracer (point-blank) counts
## its first case of a delay per frame, the +1 one, thrown first.
func _is_shot_case(pos_e: Vector3, vel_t: Vector3, delay: int) -> bool:
	var best: Blob = null
	var best_d: float = INF
	for tracer: Blob in _frame_tracers:
		if tracer.delay != delay:
			continue
		var d: float = Vector2(float(tracer.x) - pos_e.x, float(tracer.y) - pos_e.y).length()
		if d < best_d:
			best_d = d
			best = tracer
	if best != null:
		return -vel_t.y * float(best.vx) + vel_t.x * float(best.vy) >= 0.0
	if _burst_cased.has(delay) and is_equal_approx(_burst_cased[delay], _clock):
		return false
	_burst_cased[delay] = _clock
	return true


## A spent case: it flies as the game's own record does (the pool's kind 11: its velocity per tick, `0x64`
## units of fall every tick, 20 ticks a second) to the floor, where it lies for [constant CASING_SECONDS] and
## glints once as it lands. Worked out now, in whole ticks, from the record's own numbers: nothing is simulated
## per frame, so nothing differs between runs. Iteration 3: the case is drawn in the air along that flight (an
## exact parabola through its start and its landing), and the round that threw it lights the muzzle.
func _casing(pos_e: Vector3, vel_t: Vector3, delay: int, floor_m: float) -> void:
	var x: float = pos_e.x
	var y: float = pos_e.y
	var z: float = pos_e.z
	var vz: float = vel_t.z
	var floor_units: float = floor_m * WorldSpace.WORLD_UNITS_PER_METRE
	var ticks: int = 0
	while ticks < CASE_TICKS and not (z <= floor_units and vz < 0.0):
		x += vel_t.x
		y += vel_t.y
		z += vz
		vz -= float(CASE_FALL)
		ticks += 1
	var angle: float = _rng.randf() * TAU
	var seed_value: float = _rng.randf()
	var spin: float = _rng.randf() * TAU
	var start: Vector3 = WorldSpace.to_godot(int(pos_e.x), int(pos_e.y), int(pos_e.z))
	var wait: float = float(delay) / TICKS_PER_SECOND
	# fxfix: only the shot's own case (not a burst's opposite one) is a muzzle.
	var shot_case: bool = _is_shot_case(pos_e, vel_t, delay)
	if shot_case:
		# Sprint 80: where the last round left from, and when ([method _from_shooter]).
		_muzzle_at = start
		_muzzle_clock = _clock + wait
		# Sprint 81: and its heading (as [method _muzzle] reads it), for the muzzle of a point-blank round.
		var heading: Vector3 = WorldSpace.to_godot_v(Vector3(-vel_t.y, vel_t.x, 0.0))
		_muzzle_dir = heading.normalized() if heading.length() > 1e-6 else Vector3.ZERO
	# The round leaves the muzzle when its case is thrown: a warm pulse there (the fire tile, towards a warm white).
	if shot_case and _colours.fire.a > 0.0:
		_pulse(start, _colours.fire.lerp(Color(1.0, 0.86, 0.62), 0.35), MUZZLE_PULSE.x, MUZZLE_PULSE.y,
			MUZZLE_PULSE.z, wait)
	if shot_case and muzzle_flash:
		_muzzle(start, vel_t, wait)
	if shot_case and floor_glow and _colours.fire.a > 0.0:
		# Sprint 80 (`fxglow`): and the floor under it, for as long as the flash (after sprint 67's flash: at the
		# particle cap the flash comes first).
		_ground_light(start, floor_m, GLOW_MUZZLE, _colours.fire.lerp(Color(1.0, 0.86, 0.62), 0.35), wait)
	if not draw_cases:
		return
	if ticks >= CASE_TICKS:
		_refuse("casing", "a case did not come down within %d ticks" % CASE_TICKS)
		return
	# It lies on the floor of the cell it came down in (the flight is worked out over the floor it was thrown
	# from: a case flies under a metre, so a step between the two only moves where it lies, not when).
	var field: float = float(WorldSpace.WORLD_UNITS_PER_FIELD)
	var lie_m: float = DictRead.as_float(_floor_of.call(roundi(x / field), roundi(y / field)))
	if is_nan(lie_m):
		lie_m = floor_m
	var land: Vector3 = WorldSpace.to_godot(int(x), int(y), int(lie_m * WorldSpace.WORLD_UNITS_PER_METRE))
	var when: float = float(delay + ticks) / TICKS_PER_SECOND
	var brass: Color = brass_grade(_colours.brass)
	var mark: Mark = _new_mark(land, angle, 0.3, 0.11, brass, M_CASING, seed_value, false, false)
	_add_mark(mark, when)
	mark.evicted_at = mark.birth + CASING_SECONDS
	var flight: float = float(ticks) / TICKS_PER_SECOND
	var case: Particle = _particle(P_CASE, start, Vector3.ZERO, flight, 0.036, brass, CASE_GRAVITY, wait)
	if case != null:
		case.origin = start
		case.spin = spin
		# The parabola through the start and the landing in `flight` seconds under the case's own fall.
		var t: float = maxf(flight, 0.05)
		case.vel = Vector3((land.x - start.x) / t, (land.y + MARK_LIFT - start.y + 0.5 * CASE_GRAVITY * t * t) / t,
			(land.z - start.z) / t)
	var _glint: Particle = _particle(P_GLINT, land + Vector3(0.0, 0.04, 0.0), Vector3.ZERO, 0.12, 0.2,
		_lit(brass, 1.8), 0.0, when)


## Sprint 67 (`fxmuzzle`): one round's muzzle flash, `wait` seconds from now (the round's case's own delay). The
## game throws the case square to the shot (`BlobPrograms.tracer_bullet`: its velocity is the direction turned a
## quarter), from a third of the tracer's step behind the muzzle: so the round's heading is the case's velocity
## turned back and the muzzle is [constant MUZZLE_AHEAD] along it. A flash one tick long (a forward streak, two
## side petals and a core), two or three sparks thrown forward and a wisp of smoke that drifts and lingers.
## Nothing without the fire's or the smoke's colour (never a stand-in); every value from [member _rng2].
func _muzzle(case_at: Vector3, vel_t: Vector3, wait: float) -> void:
	if _colours.fire.a <= 0.0 or _colours.smoke.a <= 0.0:
		return
	var heading: Vector3 = WorldSpace.to_godot_v(Vector3(-vel_t.y, vel_t.x, 0.0))
	if heading.length() < 1e-6:
		return
	heading = heading.normalized()
	var at: Vector3 = case_at + heading * MUZZLE_AHEAD
	var hot: Color = _colours.fire.lerp(SPARK_CORE, 0.5)
	var flash: Particle = _particle(P_MUZZLE, at, Vector3.ZERO, MUZZLE_SECONDS, _rng2.randf_range(0.85, 1.15), hot,
		0.0, wait)
	var roll: float = _rng2.randf_range(-0.5, 0.5)
	if flash != null:
		flash.dir = heading
		flash.spin = roll
	# Look values, tuned by eye on the sprint 67 boards (qa/sprint67/NOTES.md): sparks within 20 degrees of the
	# shot, 8-13 m/s, a tenth to a fifth of a second; the smoke drifts on and up and lingers 1.1-1.6 s.
	for _i: int in range(2 + _rng2.randi_range(0, 1)):
		var turn: float = _rng2.randf_range(-0.35, 0.35)
		var lift: float = deg_to_rad(_rng2.randf_range(-6.0, 18.0))
		var speed: float = _rng2.randf_range(8.0, 13.0)
		var vel: Vector3 = heading.rotated(Vector3.UP, turn) * cos(lift) * speed + Vector3.UP * sin(lift) * speed
		var life: float = _rng2.randf_range(0.1, 0.2)
		var _spark: Particle = _particle(P_SPARK, at, vel, life, 0.018, hot, SPARK_GRAVITY, wait)
	var drift: Vector3 = heading * _rng2.randf_range(0.25, 0.45) + Vector3(_rng2.randf_range(-0.08, 0.08),
		_rng2.randf_range(0.18, 0.32), _rng2.randf_range(-0.08, 0.08))
	var smoke_life: float = _rng2.randf_range(1.1, 1.6)
	var smoke_size: float = _rng2.randf_range(0.055, 0.08)
	var _puff: Particle = _particle(P_SMOKE, at + heading * 0.12, drift, smoke_life, smoke_size,
		_lit(_colours.smoke, 2.2), 0.0, wait)


## Sprint 68: the heading away from the shooter at a creature event -- the spray's offset turned round (the
## creators start it a step towards the shooter), else the round that ended there, else zero.
func _away(at: Vector3, toward: Vector3) -> Vector3:
	if toward != Vector3.ZERO:
		return -toward
	var heading: Vector3 = _heading_at(at, WOUND_METRES)
	var flat: Vector3 = Vector3(heading.x, 0.0, heading.z)
	return flat.normalized() if flat.length() > 0.01 else Vector3.ZERO


## Sprint 68 (`fximpact`): a creature hit -- a short bright core on the body and a dense dark spray thrown away
## from the shooter (droplets in a narrow fan that stain where they land, and a spurt of mist along it), a few
## drops thrown back. The core sits where the round struck (`at`, the creators' spray start on the shooter's side);
## the spray leaves the body's far side (half a metre past the cell's middle, at the same height), so the body
## does not hide it. The colour is the creature's own blood (`blood`); every value from [member _rng3].
func _hit_spray(at: Vector3, centre: Vector3, toward: Vector3, scale: float, blood: Color) -> void:
	var away: Vector3 = _away(at, toward)
	if away == Vector3.ZERO:
		var a: float = _rng3.randf() * TAU
		away = Vector3(cos(a), 0.0, sin(a))
	var exit: Vector3 = Vector3(centre.x, at.y, centre.z) + away * 0.5 * scale
	var _core: Particle = _particle(P_FLASH, at + Vector3.UP * 0.1 - away * 0.08, Vector3.ZERO, IMPACT_SECONDS * 2.0,
		IMPACT_SIZE * 1.3 * scale, IMPACT_CORE, 0.0, 0.0)
	# A wider, dimmer bloom round it in the fire's colour taken towards the creature's blood: the hit reads at the
	# game camera without the 1997 ball (look values, by eye on the sprint 68 board).
	if _colours.fire.a > 0.0:
		var warm: Color = _colours.fire.lerp(_lit(blood, 2.5), 0.5)
		var _bloom: Particle = _particle(P_FLASH, at + Vector3.UP * 0.1, Vector3.ZERO, IMPACT_SECONDS * 2.5,
			IMPACT_SIZE * 3.5 * scale, Color(warm.r * 0.5, warm.g * 0.5, warm.b * 0.5, 1.0), 0.0, 0.0)
	for k: int in range(roundi(14.0 * scale)):
		var back: bool = k >= roundi(12.0 * scale)
		var heading: Vector3 = (-away if back else away).rotated(Vector3.UP, _rng3.randf_range(-0.45, 0.45))
		var lift: float = deg_to_rad(_rng3.randf_range(0.0, 30.0) if not back else _rng3.randf_range(20.0, 45.0))
		var speed: float = _rng3.randf_range(3.5, 7.0) if not back else _rng3.randf_range(1.2, 2.2)
		var vel: Vector3 = heading * cos(lift) * speed + Vector3.UP * sin(lift) * speed
		var size: float = _rng3.randf_range(0.06, 0.095) * scale
		var stains: bool = _rng3.randf() < 0.6
		var seed_value: float = _rng3.randf()
		var drop: Particle = _particle(P_DROP, at if back else exit, vel, 1.4, size, blood, GRAVITY,
			0.012 * float(k % 4))
		if drop != null and stains:
			drop.speck = _new_mark(Vector3.ZERO, atan2(heading.z, heading.x), size * 5.0, size * 2.6, blood, M_SPECK,
				seed_value, true)
	for i: int in range(2):
		var spurt: Particle = _particle(P_SPURT, exit + away * 0.05 * float(i), away * _rng3.randf_range(1.6, 2.6)
			+ Vector3.UP * _rng3.randf_range(0.1, 0.5), _rng3.randf_range(0.25, 0.35), 0.3 * scale, blood, 0.0,
			0.04 * float(i))
		if spurt != null:
			spurt.dir = away


## Sprint 68 (`fxdeath`): a creature's death as its own matter -- a dark mist of its blood that hangs and thins,
## fragments thrown up that tumble, fall and stain where they land, heavy drops, and one more stain beside the
## body, on the side away from the shooter, that stays as the pool does. No glow: the death is dark, the round's
## impact is the bright part. Every value from [member _rng3].
func _death_burst(at: Vector3, centre: Vector3, toward: Vector3, scale: float, blood: Color) -> void:
	var away: Vector3 = _away(at, toward)
	var dark: Color = Color(blood.r * 0.55, blood.g * 0.5, blood.b * 0.5, 1.0)
	for i: int in range(3):
		var off: Vector3 = Vector3(_rng3.randf_range(-0.25, 0.25), _rng3.randf_range(0.0, 0.35),
			_rng3.randf_range(-0.25, 0.25))
		var drift: Vector3 = Vector3(_rng3.randf_range(-0.12, 0.12), _rng3.randf_range(0.08, 0.25),
			_rng3.randf_range(-0.12, 0.12)) + away * 0.2
		var _mist2: Particle = _particle(P_DMIST, at + off, drift, _rng3.randf_range(1.0, 1.6),
			_rng3.randf_range(0.42, 0.58) * scale, dark, 0.0, 0.04 * float(i))
	# The creature's matter: its blood's colour taken down towards the smoke's grey, a dark chitin.
	var chitin: Color = blood.lerp(_colours.smoke, 0.3) if _colours.smoke.a > 0.0 else blood
	chitin = Color(chitin.r * 0.55, chitin.g * 0.55, chitin.b * 0.55, 1.0)
	for i: int in range(roundi(10.0 * scale)):
		var a: float = _rng3.randf() * TAU
		var heading: Vector3 = Vector3(cos(a), 0.0, sin(a))
		if away != Vector3.ZERO and _rng3.randf() < 0.6:
			heading = away.rotated(Vector3.UP, _rng3.randf_range(-1.2, 1.2))
		var lift: float = deg_to_rad(_rng3.randf_range(35.0, 75.0))
		var speed: float = _rng3.randf_range(2.5, 5.5)
		var vel: Vector3 = heading * cos(lift) * speed + Vector3.UP * sin(lift) * speed
		var size: float = _rng3.randf_range(0.035, 0.07) * scale
		var stains: bool = _rng3.randf() < GIB_STAIN_SHARE
		var seed_value: float = _rng3.randf()
		var spin: float = _rng3.randf() * TAU
		var gib: Particle = _particle(P_GIB, at + Vector3.UP * 0.1, vel, 2.0, size, chitin, GRAVITY, 0.0)
		if gib != null:
			gib.spin = spin
			gib.floor_y = centre.y
			if stains:
				gib.speck = _new_mark(Vector3.ZERO, atan2(heading.z, heading.x), size * 4.5, size * 3.2, blood,
					M_SPECK, seed_value, true)
	for i: int in range(6):
		var a2: float = _rng3.randf() * TAU
		var heading2: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		var lift2: float = deg_to_rad(_rng3.randf_range(20.0, 60.0))
		var speed2: float = _rng3.randf_range(3.0, 6.0)
		var vel2: Vector3 = heading2 * cos(lift2) * speed2 + Vector3.UP * sin(lift2) * speed2
		var size2: float = _rng3.randf_range(0.06, 0.085) * scale
		var seed2: float = _rng3.randf()
		var drop: Particle = _particle(P_DROP, at, vel2, 1.6, size2, blood, GRAVITY, 0.0)
		if drop != null:
			drop.floor_y = centre.y
			drop.speck = _new_mark(Vector3.ZERO, atan2(heading2.z, heading2.x), size2 * 4.0, size2 * 2.8, blood,
				M_SPECK, seed2, true)
	var turn: float = _rng3.randf() * TAU
	var side: Vector3 = away if away != Vector3.ZERO else Vector3(cos(turn), 0.0, sin(turn))
	var stain_seed: float = _rng3.randf()
	_add_mark(_new_mark(centre + side * 0.55, atan2(side.z, side.x), 1.2 * scale, 0.75 * scale, blood, M_SPLAT,
		stain_seed, false), 0.5)


## Sprint 80 (`fxglow`): a light on the floor under `at` (at height `floor_y`), `wait` seconds from now: `spec` is
## its radius in metres, its life in seconds and its share of `colour`. Drawn as an additive disc lying on the floor
## ([method _draw_particles]); nothing drawn at random.
func _ground_light(at: Vector3, floor_y: float, spec: Vector3, colour: Color, wait: float) -> void:
	var share: float = spec.z
	var _p: Particle = _particle(P_GROUND, Vector3(at.x, floor_y, at.z), Vector3.ZERO, spec.y, spec.x,
		Color(colour.r * share, colour.g * share, colour.b * share, 1.0), 0.0, wait)


## Sprint 80 (`fxburst`): a creature hit's jets -- [constant JET_COUNT] streaks of the creature's blood thrown fast
## and flat away from the shooter from the body's far side, carrying further than a cell in their third of a second,
## and a fan of fine fast drops along them that land beyond and stain. `toward` is the shooter's side (the
## creators' offset); every value from [member _rng4].
func _hit_jets(at: Vector3, centre: Vector3, toward: Vector3, scale: float, blood: Color) -> void:
	var away: Vector3 = _away(at, toward)
	if away == Vector3.ZERO:
		var a: float = _rng4.randf() * TAU
		away = Vector3(cos(a), 0.0, sin(a))
	var exit: Vector3 = Vector3(centre.x, at.y, centre.z) + away * 0.45 * scale
	for i: int in range(JET_COUNT):
		var heading: Vector3 = away.rotated(Vector3.UP, _rng4.randf_range(-0.22, 0.22))
		var lift: float = deg_to_rad(_rng4.randf_range(4.0, 18.0))
		var speed: float = _rng4.randf_range(JET_SPEED.x, JET_SPEED.y)
		var vel: Vector3 = heading * cos(lift) * speed + Vector3.UP * sin(lift) * speed
		var life: float = JET_LIFE * _rng4.randf_range(0.85, 1.15)
		var jet: Particle = _particle(P_JET, exit, vel, life, JET_SIZE * scale, _lit(blood, JET_LIGHT), GRAVITY * 0.6,
			0.015 * float(i))
		if jet != null:
			jet.dir = heading
	for k: int in range(8):
		var heading2: Vector3 = away.rotated(Vector3.UP, _rng4.randf_range(-0.35, 0.35))
		var lift2: float = deg_to_rad(_rng4.randf_range(2.0, 20.0))
		var speed2: float = _rng4.randf_range(6.0, 10.0)
		var vel2: Vector3 = heading2 * cos(lift2) * speed2 + Vector3.UP * sin(lift2) * speed2
		var size: float = _rng4.randf_range(0.035, 0.05) * scale
		var stains: bool = _rng4.randf() < 0.6
		var seed_value: float = _rng4.randf()
		var drop: Particle = _particle(P_DROP, exit, vel2, 1.2, size, blood, GRAVITY, 0.01 * float(k % 4))
		if drop != null:
			drop.floor_y = centre.y
			if stains:
				drop.speck = _new_mark(Vector3.ZERO, atan2(heading2.z, heading2.x), size * 6.0, size * 2.6, blood,
					M_SPECK, seed_value, true)


## Sprint 80 (`fxburst`): a creature's death that reads -- a short flash on the body in the fire's colour taken
## towards the creature's blood, with a white-hot heart; heavier chunks of its matter thrown high that fall and
## stain; and a wide stain round the body. Every value from [member _rng4].
func _death_flash(at: Vector3, centre: Vector3, toward: Vector3, scale: float, blood: Color) -> void:
	var away: Vector3 = _away(at, toward)
	if _colours.fire.a > 0.0:
		var warm: Color = _colours.fire.lerp(_lit(blood, 2.5), 0.65)
		var flash1: Particle = _particle(P_FLASH, at + Vector3.UP * 0.25, Vector3.ZERO, 0.15, BURST_FLASH * scale,
			Color(warm.r * 0.45, warm.g * 0.45, warm.b * 0.45, 1.0), 0.0, 0.0)
		var heart: Particle = _particle(P_FLASH, at + Vector3.UP * 0.25, Vector3.ZERO, 0.09,
			BURST_FLASH * 0.3 * scale, IMPACT_CORE, 0.0, 0.0)
		# Sprint 81 (`fxpeak`): no larger than thrown, eased far off ([method _draw_particles]); the heart warm.
		if peak_cap:
			for p: Particle in [flash1, heart]:
				if p != null:
					p.cap = p.size
			if heart != null:
				heart.colour = IMPACT_CORE.lerp(warm, 0.35)
	var chitin: Color = blood.lerp(_colours.smoke, 0.3) if _colours.smoke.a > 0.0 else blood
	chitin = Color(chitin.r * 0.6, chitin.g * 0.6, chitin.b * 0.6, 1.0)
	for i: int in range(6):
		var a: float = _rng4.randf() * TAU
		var heading: Vector3 = Vector3(cos(a), 0.0, sin(a))
		if away != Vector3.ZERO and _rng4.randf() < 0.6:
			heading = away.rotated(Vector3.UP, _rng4.randf_range(-1.0, 1.0))
		var lift: float = deg_to_rad(_rng4.randf_range(45.0, 80.0))
		var speed: float = _rng4.randf_range(3.5, 6.5)
		var vel: Vector3 = heading * cos(lift) * speed + Vector3.UP * sin(lift) * speed
		var size: float = _rng4.randf_range(0.07, 0.11) * scale
		var seed_value: float = _rng4.randf()
		var spin: float = _rng4.randf() * TAU
		# Sprint 81 (`fxrest`): the first few stay lying where they land, as fragments -- drawn from [member _rng5]
		# whether the air has room for the chunk or not, so what follows draws the same values either way.
		var lump: Mark = _lump(size, chitin) if rest_form and i < REST_LUMPS else null
		var chunk: Particle = _particle(P_GIB, at + Vector3.UP * 0.2, vel, 2.2, size, chitin, GRAVITY, 0.0)
		if chunk != null:
			chunk.spin = spin
			chunk.floor_y = centre.y
			chunk.speck = _new_mark(Vector3.ZERO, atan2(heading.z, heading.x), size * 5.0, size * 3.6, blood, M_SPECK,
				seed_value, true)
			chunk.rest = lump
	var turn: float = _rng4.randf() * TAU
	var stain_seed: float = _rng4.randf()
	var side: Vector3 = away if away != Vector3.ZERO else Vector3(cos(turn), 0.0, sin(turn))
	_add_mark(_new_mark(centre + side * 0.25, turn, 2.3 * scale, 1.7 * scale, blood, M_SPLAT, stain_seed, false), 0.6)
	# Sprint 81 (`fxrest`): and a few in the pile where the body was, as the chunks come down.
	if rest_form:
		for k: int in range(REST_PILE):
			var a: float = _rng5.randf() * TAU
			var d: float = _rng5.randf_range(0.1, 0.45) * scale
			var size2: float = _rng5.randf_range(0.08, 0.12) * scale
			var lump: Mark = _lump(size2, chitin)
			lump.pos = centre + Vector3(cos(a), 0.0, sin(a)) * d
			_add_mark(lump, 0.55 + 0.1 * float(k))


## Sprint 80 (`fxburst`): the flat heading from the last round's muzzle to `at` -- away from the shooter -- when a
## round left within [constant SHOOTER_SECONDS] and more than 0.3 m from `at`; else zero.
func _from_shooter(at: Vector3) -> Vector3:
	if _muzzle_clock == -INF or absf(_clock - _muzzle_clock) > SHOOTER_SECONDS:
		return Vector3.ZERO
	var flat: Vector3 = Vector3(at.x - _muzzle_at.x, 0.0, at.z - _muzzle_at.z)
	return flat.normalized() if flat.length() > 0.3 else Vector3.ZERO


## Sprint 81 (`fxrest`): a fragment of the creature lying on the deck, `size` metres across as thrown, in the colour
## of its matter (`chitin`): a lump mark ([constant M_LUMP]) in the specks' budget, so it ages and goes as they do;
## its quad's turn (its outline's) and its seed from [member _rng5].
func _lump(size: float, chitin: Color) -> Mark:
	var angle: float = _rng5.randf() * TAU
	var seed_value: float = _rng5.randf()
	return _new_mark(Vector3.ZERO, angle, size * REST_SIZE, size * REST_SIZE * 0.8, chitin, M_LUMP, seed_value, true)


## Sprint 81 (`fxblank`): the muzzle of the last round, when a creature event at the cell middle `centre` comes within
## [constant BLANK_SECONDS] of the round and within [constant BLANK_METRES] (flat) of its muzzle; else INF.
func _blank_muzzle(centre: Vector3) -> Vector3:
	if _muzzle_clock == -INF or _muzzle_dir == Vector3.ZERO or absf(_clock - _muzzle_clock) > BLANK_SECONDS:
		return Vector3.INF
	var tip: Vector3 = _muzzle_at + _muzzle_dir * MUZZLE_AHEAD
	if Vector2(tip.x - centre.x, tip.z - centre.z).length() > BLANK_METRES:
		return Vector3.INF
	return tip


## Sprint 81 (`fxblank`): a round fired from beside the creature, where the game draws no tracer and no impact -- the
## muzzle and the strike as one short event: a white-hot bolt from the muzzle `tip` to the creature's near side, a
## light lying on the floor between the two bodies, and at a hit one short strong pulse that lights both bodies and a
## spray that leaves the creature's far side (plumes of mist and fast drops that land beyond it and stain, and a
## splat there). `at` is the creators' spray start, `centre` the creature's cell middle on its floor. Every value
## drawn at random from [member _rng5].
func _point_blank(tip: Vector3, at: Vector3, centre: Vector3, scale: float, blood: Color, death: bool) -> void:
	var flat: Vector3 = Vector3(centre.x - tip.x, 0.0, centre.z - tip.z)
	var away: Vector3 = flat.normalized() if flat.length() > 0.05 else _muzzle_dir
	away = Vector3(away.x, 0.0, away.z).normalized()
	var fire: Color = _colours.fire
	var hot: Color = IMPACT_CORE.lerp(fire, 0.3)
	# Where the round strikes: the creature's near side, at the creators' spray height.
	var strike: Vector3 = Vector3(centre.x, at.y, centre.z) - away * BLANK_NEAR_SIDE * scale
	var line: Vector3 = strike - tip
	var bolt: Particle = _particle(P_BOLT, strike, Vector3.ZERO, BLANK_BOLT_SECONDS, 1.0, hot, 0.0, 0.0)
	if bolt != null:
		bolt.origin = tip
		bolt.dir = line.normalized() if line.length() > 0.01 else away
	# The floor between the muzzle and the creature, lit as one.
	var from_floor: Vector3 = Vector3(tip.x, centre.y, tip.z)
	var warm: Color = fire.lerp(IMPACT_CORE, 0.35)
	var bridge: Particle = _particle(P_BRIDGE, (from_floor + centre) * 0.5, Vector3.ZERO, BLANK_BRIDGE.y,
		from_floor.distance_to(centre) * 0.5 + BLANK_BRIDGE.x, Color(warm.r * BLANK_BRIDGE_SHARE,
		warm.g * BLANK_BRIDGE_SHARE, warm.b * BLANK_BRIDGE_SHARE, 1.0), 0.0, 0.0)
	if bridge != null:
		bridge.dir = away
	if death:
		# A death has its own flash, light and matter (sprint 80): only the round's path and the floor between.
		return
	# The hit's own pulse (iteration 3's, at `at`, born now) gives way to one shared by the muzzle and the strike:
	# shorter and tighter, on both bodies -- one event, not the hall washed by two.
	for i: int in range(_pulses.size() - 1, -1, -1):
		if _pulses[i].birth == _clock and _pulses[i].pos == at:
			_pulses.remove_at(i)
			break
	_pulse((tip + strike) * 0.5, fire.lerp(IMPACT_CORE, 0.4), BLANK_PULSE.x, BLANK_PULSE.y, BLANK_PULSE.z, 0.0,
		BLANK_PULSE_BODY)
	# The spray out of the far side: plumes of mist and fast drops that carry on past the body.
	var exit: Vector3 = Vector3(centre.x, at.y, centre.z) + away * BLANK_FAR_SIDE * scale
	for i: int in range(3):
		var heading: Vector3 = away.rotated(Vector3.UP, _rng5.randf_range(-0.35, 0.35))
		var speed: float = _rng5.randf_range(2.6, 3.8)
		var rise: float = _rng5.randf_range(0.2, 0.6)
		var life: float = _rng5.randf_range(0.32, 0.42)
		var plume: Particle = _particle(P_SPURT, exit + heading * 0.1 * float(i), heading * speed + Vector3.UP * rise,
			life, BLANK_PLUME * scale, blood, 0.0, 0.02 * float(i))
		if plume != null:
			plume.dir = heading
	for k: int in range(BLANK_DROPS):
		var heading2: Vector3 = away.rotated(Vector3.UP, _rng5.randf_range(-0.5, 0.5))
		var lift: float = deg_to_rad(_rng5.randf_range(8.0, 32.0))
		var speed2: float = _rng5.randf_range(4.5, 8.5)
		var vel: Vector3 = heading2 * cos(lift) * speed2 + Vector3.UP * sin(lift) * speed2
		var size: float = _rng5.randf_range(0.04, 0.065) * scale
		var seed_value: float = _rng5.randf()
		var drop: Particle = _particle(P_DROP, exit, vel, 1.4, size, blood, GRAVITY, 0.012 * float(k % 4))
		if drop != null:
			drop.floor_y = centre.y
			drop.speck = _new_mark(Vector3.ZERO, atan2(heading2.z, heading2.x), size * 5.5, size * 2.6, blood, M_SPECK,
				seed_value, true)
	var splat_seed: float = _rng5.randf()
	var spot: Vector3 = centre + away * BLANK_SPLAT_REACH * scale
	_add_mark(_new_mark(spot, atan2(away.z, away.x), 1.0 * scale, 0.55 * scale, blood, M_SPLAT, splat_seed, false),
		0.3)


## Sprint 80 (`fxreach`): how many times larger a particle is drawn `distance` metres from the camera: 1 up to
## [constant REACH_NEAR], [constant REACH_MAX] from [constant REACH_FAR], linear between.
static func reach_level(distance: float) -> float:
	var k: float = clampf((distance - REACH_NEAR) / (REACH_FAR - REACH_NEAR), 0.0, 1.0)
	return 1.0 + (REACH_MAX - 1.0) * k


func _mist(at: Vector3, colour: Color, size: float, life: float) -> void:
	var _p: Particle = _particle(P_MIST, at, Vector3.ZERO, life, size, colour, 0.0, 0.0)


func _flash(at: Vector3, colour: Color, size: float) -> void:
	var _p: Particle = _particle(P_FLASH, at, Vector3.ZERO, FLASH_SECONDS, size, colour, 0.0, 0.0)


## A light pulse at `at`: `colour` times `gain` at its peak, reaching `radius` metres, falling with time
## constant `decay` seconds, starting `wait` seconds from now. The oldest gives way when [constant MAX_PULSES]
## are lit.
func _pulse(at: Vector3, colour: Color, gain: float, radius: float, decay: float, wait: float = 0.0,
		body: float = PULSE_BODY) -> void:
	if _lights == null:
		return
	if _pulses.size() >= MAX_PULSES:
		# The earliest born gives way (a muzzle round's pulse may be handed over before it is due).
		var earliest: int = 0
		for i: int in range(1, _pulses.size()):
			if _pulses[i].birth < _pulses[earliest].birth:
				earliest = i
		_pulses.remove_at(earliest)
	var pulse: Pulse = Pulse.new()
	pulse.pos = at
	pulse.radius = radius
	pulse.colour = Color(colour.r * gain, colour.g * gain, colour.b * gain, 1.0)
	pulse.birth = _clock + wait
	pulse.decay = decay
	pulse.body = body
	_pulses.append(pulse)


## This frame's pulses as effect lights, and the records whose light they replace, handed to the mission's
## [EffectLights]; spent pulses dropped, pulses still to come kept.
func _hand_lights() -> void:
	if _lights == null:
		return
	var sources: Array[EffectLights.Source] = []
	var kept: Array[Pulse] = []
	for pulse: Pulse in _pulses:
		var t: float = _clock - pulse.birth
		if t < 0.0:
			kept.append(pulse)
			continue
		var k: float = pulse_level(t, pulse.decay)
		if k < 0.02:
			continue
		kept.append(pulse)
		if pulse.flicker > 0.0:
			k *= 1.0 - pulse.flicker * (0.5 + 0.25 * sin(t * 47.0) + 0.25 * sin(t * 29.0 + 1.3))
		var source: EffectLights.Source = EffectLights.Source.new()
		source.position = pulse.pos
		source.radius = pulse.radius
		source.colour = Color(pulse.colour.r * k, pulse.colour.g * k, pulse.colour.b * k, 1.0)
		source.half = pulse.radius / EffectLights.RADIUS_SCALE
		source.weight = k
		source.body = pulse.body
		sources.append(source)
	_pulses = kept
	# Newest first.
	sources.reverse()
	_lights.set_extra(sources, _replaced, _halo_gain)


## A pulse's level `t` seconds after its birth: half at once (the frame of the hit is lit), full after
## [constant PULSE_ATTACK], then down with `decay`.
static func pulse_level(t: float, decay: float) -> float:
	if t < 0.0:
		return 0.0
	if t < PULSE_ATTACK:
		return 0.5 + 0.5 * t / PULSE_ATTACK
	return exp(-(t - PULSE_ATTACK) / maxf(decay, 0.001))


## A particle, or null when the air is full. It waits `delay` seconds unseen before it starts.
func _particle(kind: int, pos: Vector3, vel: Vector3, life: float, size: float, colour: Color,
		gravity: float, delay: float) -> Particle:
	if _particles.size() >= MAX_PARTICLES:
		return null
	var p: Particle = Particle.new()
	p.kind = kind
	p.pos = pos
	p.origin = pos
	p.vel = vel
	p.life = life
	p.size = size
	p.colour = colour
	p.gravity = gravity
	p.delay = delay
	p.age = -delay
	p.floor_y = _floor_now
	_particles.append(p)
	return p


## The casings' brass: the case page's own colour (its value kept) pulled [constant BRASS_GRADE] of the way to
## a warm brass hue -- a grade, as the blood's is graded; the page's region mean leans green-yellow (lime) under
## the hall's cold light (critic round 1: "keep it warm brass").
static func brass_grade(colour: Color) -> Color:
	var value: float = maxf(colour.r, maxf(colour.g, colour.b))
	var warm: Color = Color(BRASS_HUE.r * value, BRASS_HUE.g * value, BRASS_HUE.b * value, colour.a)
	return colour.lerp(warm, BRASS_GRADE)


## Brighter than the page's mean: the mean of a lit texture is the *average* of a colour that is darker and
## lighter than it, and a spark or a glint is the light end.
static func _lit(colour: Color, gain: float = 1.5) -> Color:
	return Color(minf(colour.r * gain, 1.0), minf(colour.g * gain, 1.0), minf(colour.b * gain, 1.0), 1.0)


func _new_mark(at: Vector3, angle: float, length: float, width: float, tint: Color, kind: int,
		seed_value: float, speck: bool, padded: bool = true) -> Mark:
	var mark: Mark = Mark.new()
	mark.pos = at
	mark.angle = angle
	mark.length = length * (MARK_QUAD if padded else 1.0)
	mark.width = width * (MARK_QUAD if padded else 1.0)
	mark.tint = tint
	mark.kind = kind
	mark.seed_value = seed_value
	mark.is_speck = speck
	return mark


## Put a mark on the floor, born `delay` seconds from now (it is not drawn before). Its own budget is full:
## the oldest of its budget starts to fade out.
func _add_mark(mark: Mark, delay: float = 0.0) -> void:
	var living: int = 0
	var oldest: Mark = null
	var budget: int = _budget_of(mark)
	for other: Mark in _marks:
		if _budget_of(other) == budget and _counts_as_living(other):
			living += 1
			if oldest == null:
				oldest = other
	var limit: int = [MAX_MARKS, MAX_SPECKS, MAX_CASINGS, MAX_POOLS, MAX_BLAST_LUMPS][budget]
	if living >= limit and oldest != null:
		oldest.evicted_at = _age_clock()
	mark.birth = _age_clock() + delay
	# Sprint 81 (`fxrest`): the blood that lies in the floor drawn formed.
	if rest_form and budget == 3:
		mark.form = 1.0
	_marks.append(mark)
	_marks_dirty = true
	if budget == 3:
		_pools_dirty = true


## 0 scorches and chips; 1 specks; 2 casings; 3 the blood that lies in the floor (pools and splats); 4 an
## explosion's fragments.
static func _budget_of(mark: Mark) -> int:
	if mark.of_blast:
		return 4
	if mark.kind == M_CASING:
		return 2
	if mark.is_speck:
		return 1
	return 3 if mark.kind == M_POOL or mark.kind == M_SPLAT else 0


## A mark that has neither been evicted nor (a casing) run out its time.
func _counts_as_living(mark: Mark) -> bool:
	return mark.evicted_at == NOT_EVICTED or (mark.kind == M_CASING and mark.evicted_at > _age_clock())


## Whether `mark` lies in the floor's own pass (the table) rather than in the marks' mesh.
func _in_floor(mark: Mark) -> bool:
	return _floor_pools and _budget_of(mark) == 3


## Seconds on screen plus [constant TURN_SECONDS] for every turn the game has played since it was bound: the
## clock marks are born, aged and evicted on.
func _age_clock() -> float:
	return _clock + float(_turns) * TURN_SECONDS


## The middle of the cell an event happened in at the map's own floor height there, or `Vector3.INF` -- with
## one named warning -- when no map is bound or no cell near the event has a floor under it.
##
## The nearest cell, unless its floor is more than [constant FLOOR_TOLERANCE] above the event itself, which
## a creator's scatter can do next to a step: then the nearest cell whose floor is below it.
func _ground(pos_e: Vector3) -> Vector3:
	var field: float = float(WorldSpace.WORLD_UNITS_PER_FIELD)
	var cx: int = roundi(pos_e.x / field)
	var cy: int = roundi(pos_e.y / field)
	var height: float = pos_e.z / WorldSpace.WORLD_UNITS_PER_METRE
	if not _floor_of.is_valid():
		_refuse("ground", "no map was bound")
		return Vector3.INF
	var best: Vector3 = Vector3.INF
	var best_d: float = INF
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var floor_m: float = DictRead.as_float(_floor_of.call(cx + dx, cy + dy))
			if is_nan(floor_m) or floor_m > height + FLOOR_TOLERANCE:
				continue
			var d: float = Vector2(pos_e.x / field - float(cx + dx), pos_e.y / field - float(cy + dy)).length()
			if d < best_d:
				best_d = d
				best = Vector3(float(cx + dx) * WorldSpace.FIELD_METRES, floor_m,
					-float(cy + dy) * WorldSpace.FIELD_METRES)
	if best == Vector3.INF:
		_refuse("ground", "no cell near an event has a floor under it")
	return best


func _refuse(what: String, why: String) -> void:
	if not _warned.has(what):
		_warned[what] = true
		push_warning("xxi-fx: %s effects skipped: %s" % [what, why])


# --- the frame ----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_clock += delta
	var now: float = _age_clock()
	_mix_material.set_shader_parameter(&"now", now)
	_add_material.set_shader_parameter(&"now", now)
	_prune()
	if _marks_dirty:
		_rebuild_marks()
	_publish_pools()
	_step(delta)
	if _blast != null:
		_blast.step(delta)
	_fx_mesh.clear_surfaces()
	var viewport: Viewport = get_viewport()
	var camera: Camera3D = viewport.get_camera_3d() if viewport != null else null
	if camera != null:
		_draw_particles(camera.global_transform.basis, camera.global_position)
		if _blast != null:
			_blast.draw_for(camera.global_transform.basis, camera.global_position)


## Marks that have finished fading out are dropped.
func _prune() -> void:
	var now: float = _age_clock()
	var kept: Array[Mark] = []
	for mark: Mark in _marks:
		if mark.evicted_at == NOT_EVICTED or now - mark.evicted_at < FADE_OUT:
			kept.append(mark)
	if kept.size() != _marks.size():
		_marks = kept
		_marks_dirty = true
		_pools_dirty = true


func _step(delta: float) -> void:
	var live: Array[Particle] = []
	for p: Particle in _particles:
		p.age += delta
		# Sprint 67: a muzzle flash is drawn at least once, whatever the frame time (one tick may be one frame).
		if p.age >= p.life and not (p.kind == P_MUZZLE and not p.bounced and p.age < p.life * 4.0):
			continue
		if p.age < 0.0:
			live.append(p)
			continue
		if p.kind == P_CASE:
			# An exact parabola from its origin: it reaches its mark at the end of its life, at any frame rate.
			p.pos = p.origin + p.vel * p.age + Vector3.DOWN * (0.5 * p.gravity * p.age * p.age)
			live.append(p)
			continue
		if p.kind == P_TRACER:
			# Sprint 68: its head runs from its start along its record's motion for the record's life, then holds.
			p.pos = p.origin + p.vel * minf(p.age, p.flight)
			live.append(p)
			continue
		p.vel.y -= p.gravity * delta
		p.pos += p.vel * delta
		if (p.kind == P_DROP or p.kind == P_FRAG or p.kind == P_GIB) and p.pos.y <= p.floor_y and p.vel.y < 0.0:
			# It landed. Whether it leaves a mark, and which, was decided when it was thrown.
			if p.speck != null:
				p.speck.pos = Vector3(p.pos.x, p.floor_y, p.pos.z)
				_add_mark(p.speck)
			# Sprint 81 (`fxrest`): and a fragment lying there.
			if p.rest != null:
				p.rest.pos = Vector3(p.pos.x, p.floor_y, p.pos.z)
				_add_mark(p.rest)
			continue
		if (p.kind == P_SPARK or p.kind == P_FLECK) and p.pos.y <= p.floor_y and p.vel.y < 0.0:
			if p.bounced:
				continue
			# A spark or a fleck skips once off the deck, losing most of its speed.
			p.bounced = true
			p.pos.y = p.floor_y
			p.vel = Vector3(p.vel.x * 0.45, -p.vel.y * 0.3, p.vel.z * 0.45)
		live.append(p)
	_particles = live


func _rebuild_marks() -> void:
	_marks_dirty = false
	_mark_mesh.clear_surfaces()
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var custom: PackedFloat32Array = PackedFloat32Array()
	var colours: PackedColorArray = PackedColorArray()
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var order: Array[int] = [0, 1, 2, 0, 2, 3]
	for mark: Mark in _marks:
		if _in_floor(mark):
			continue
		var along: Vector3 = Vector3(cos(mark.angle), 0.0, sin(mark.angle)) * (mark.length * 0.5)
		var across: Vector3 = Vector3(-sin(mark.angle), 0.0, cos(mark.angle)) * (mark.width * 0.5)
		var at: Vector3 = mark.pos + Vector3(0.0, MARK_LIFT, 0.0)
		var code: Color = Color(mark.tint.r, mark.tint.g, mark.tint.b, float(mark.kind) / 10.0)
		for i: int in order:
			var c: Vector2 = corners[i]
			verts.append(at + along * c.x + across * c.y)
			uvs.append((c + Vector2.ONE) * 0.5)
			custom.append_array(PackedFloat32Array([mark.seed_value, mark.birth, mark.evicted_at, 0.0]))
			colours.append(code)
	if verts.is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	arrays[Mesh.ARRAY_COLOR] = colours
	_mark_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, CUSTOM_FORMAT)


## The pools and splats that lie in the floor, into the floor's table (xxi_fx_pools.gdshaderinc), with the age
## clock; the count to the floor's shaders. Nothing is published unless the layer is on and the floor takes
## them: the count stays 0 and the floor draws exactly what it drew before.
func _publish_pools() -> void:
	if _pool_image == null:
		return
	var count: int = 0
	if active and _floor_pools:
		var row: int = 0
		# Sprint 81 (`fxrest`): whether the table holds a formed mark (the floor then runs its formed copy).
		var formed: bool = false
		# Newest first: past the table's width, the oldest (fading) go.
		for index: int in range(_marks.size() - 1, -1, -1):
			var mark: Mark = _marks[index]
			if not _in_floor(mark):
				continue
			if row >= POOL_TABLE:
				break
			formed = formed or mark.form > 0.5
			if _pools_dirty:
				# The stain's own size (the marks' quads are padded by MARK_QUAD) over the shader's edge.
				var half_len: float = mark.length / MARK_QUAD * 0.5 / POOL_EDGE
				var half_wid: float = mark.width / MARK_QUAD * 0.5 / POOL_EDGE
				_pool_image.set_pixel(row, 0, Color(mark.pos.x, mark.pos.z, half_len, half_wid))
				_pool_image.set_pixel(row, 1, Color(cos(mark.angle), sin(mark.angle), mark.seed_value,
					2.0 if mark.kind == M_POOL else 1.0))
				_pool_image.set_pixel(row, 2, Color(mark.tint.r, mark.tint.g, mark.tint.b, mark.birth))
				# Sprint 81 (`fxrest`): z, whether it is drawn formed.
				_pool_image.set_pixel(row, 3, Color(mark.evicted_at, 0.0, mark.form, 0.0))
			row += 1
		count = row
		_pools_dirty = false
		if count > 0:
			# The age clock rides in the first column of the last row (every frame: the marks grow and dry); sprint 81:
			# its w, whether a formed mark is in the table.
			var head: Color = _pool_image.get_pixel(0, 3)
			_pool_image.set_pixel(0, 3, Color(head.r, _age_clock(), head.b, 1.0 if formed else 0.0))
			_pool_texture.update(_pool_image)
			if _pool_count <= 0:
				RenderingServer.global_shader_parameter_set(GLOBAL_POOLS, _pool_texture)
	if count != _pool_count:
		if count > 0 or _pool_count > 0:
			RenderingServer.global_shader_parameter_set(GLOBAL_POOL_COUNT, count)
		_pool_count = count


## [param view] is the camera's global basis, read by the caller while the camera is in the tree; sprint 68:
## [param eye] its position (`fxclose` holds the muzzle flash down near it; INF: no camera, nothing held).
func _draw_particles(view: Basis, eye: Vector3 = Vector3.INF) -> void:
	var draw_fire: bool = active and _bound and set4 != null and set4.count() > 0
	var draw_spores: bool = active and _bound and set7 != null and not set7.live.is_empty()
	var ambient: bool = active and set8.enabled and not set8.shown.is_empty()
	if _particles.is_empty() and _cards.is_empty() and not draw_fire and not draw_spores and not ambient:
		return
	var forward: Vector3 = -view.z
	var right: Vector3 = view.x
	var up: Vector3 = view.y
	var liquid: Batch = Batch.new()
	var added: Batch = Batch.new()
	var over: Batch = Batch.new()
	if ambient:
		set8.draw(liquid, added, view)
	if not _cards.is_empty():
		_draw_cards(liquid, right, up, forward)
	if draw_fire:
		set4.draw(view, liquid, added, _quad, _colours.fire, _colours.smoke)
	if draw_spores:
		set7.draw(view, liquid, _quad)
	# Sprint 81 (`fxpeak`): the afterglows, and the tracers' glows, seen at once share one level per kind (a burst's lie
	# along one path, and stacked they blew out into a white bar over the target at the game camera). Counted over
	# the whole scene, not per shooter: with two shooters at once each is dimmer (accepted: one shot plays at a time).
	var after_share: float = 1.0
	var tracer_share: float = 1.0
	if peak_cap:
		var afters: int = 0
		var tracers_seen: int = 0
		for p: Particle in _particles:
			if p.age >= 0.0:
				if p.kind == P_AFTER:
					afters += 1
				elif p.kind == P_TRACER:
					tracers_seen += 1
		after_share = 1.0 / float(maxi(afters, 1))
		tracer_share = 1.0 / float(maxi(tracers_seen, 1))
	for p: Particle in _particles:
		if p.age < 0.0:
			continue
		var t: float = p.age / p.life
		var colour: Color = p.colour
		var target: Batch = liquid
		var at: Vector3 = p.pos
		var dx: Vector3 = right * p.size
		var dy: Vector3 = up * p.size
		var shape: Vector2 = Vector2(1.0, SHAPE_DROP)
		# Sprint 80 (`fxreach`): how much larger it is drawn at its distance from the camera (1 near, or off).
		var grow: float = 1.0
		if reach_scale and eye != Vector3.INF:
			grow = reach_level(eye.distance_to(p.pos))
		match p.kind:
			P_DROP:
				colour.a = 0.97
				var drop_size: float = p.size * sqrt(grow)
				var speed: float = maxf(p.vel.length(), 0.5)
				var axis: Vector3 = p.vel / speed if p.vel.length() > 0.001 else up
				var side: Vector3 = axis.cross(forward)
				if side.length() < 0.001:
					side = right
				# A capsule: its length the motion over about a 40th of a second (what the eye smears a falling
				# drop into), never shorter than round.
				var half_len: float = drop_size + speed * 0.012
				dx = axis * half_len
				dy = side.normalized() * drop_size
				shape = Vector2(half_len / drop_size, SHAPE_DROP)
			P_JET:
				# Sprint 80 (`fxburst`): a jet of blood, a long dense streak on its motion that breaks up at its end.
				colour.a = 0.85 * (1.0 - smoothstep(0.5, 1.0, t))
				var jet_size: float = p.size * grow
				var jet_speed: float = maxf(p.vel.length(), 0.5)
				var jet_axis: Vector3 = p.vel / jet_speed if p.vel.length() > 0.001 else p.dir
				var jet_side: Vector3 = jet_axis.cross(forward)
				jet_side = jet_side.normalized() if jet_side.length() > 0.001 else up
				var jet_half: float = jet_size + jet_speed * 0.045 * grow * minf(t * 4.0 + 0.25, 1.0)
				# Its head where the jet is, its body trailing back along where it came from.
				at = p.pos - jet_axis * (jet_half - jet_size)
				dx = jet_axis * jet_half
				dy = jet_side * jet_size * (1.0 - 0.5 * t)
				shape = Vector2(jet_half / maxf(jet_size * (1.0 - 0.5 * t), 0.001), SHAPE_DROP)
			P_GROUND:
				# Sprint 80 (`fxglow`): a light lying on the floor, at once at its brightest, then gone.
				target = added
				var light: float = pow(1.0 - minf(t, 1.0), 1.5)
				var reach_m: float = p.size * (0.85 + 0.3 * t)
				at = p.pos + Vector3(0.0, MARK_LIFT * 2.0, 0.0)
				dx = Vector3.RIGHT * reach_m
				dy = Vector3.BACK * reach_m
				colour = Color(colour.r * light, colour.g * light, colour.b * light, 1.0)
				shape = Vector2(1.0, SHAPE_LIGHT)
			P_AFTER:
				_draw_afterglow(added, p, t, right, forward, grow, after_share, eye)
				continue
			P_BOLT:
				_draw_bolt(added, p, t, right, forward, grow, eye)
				continue
			XxiBeams.P_BEAM:
				set56.draw(added, p, t, right, forward, grow)
				continue
			P_BRIDGE:
				# Sprint 81 (`fxblank`): the floor lit between the two bodies, along the round's line.
				target = added
				var lit: float = pow(1.0 - minf(t, 1.0), 1.5)
				var along_floor: Vector3 = Vector3(p.dir.x, 0.0, p.dir.z).normalized()
				at = p.pos + Vector3(0.0, MARK_LIFT * 2.0, 0.0)
				dx = along_floor * p.size
				dy = Vector3(-along_floor.z, 0.0, along_floor.x) * BLANK_BRIDGE.x
				colour = Color(colour.r * lit, colour.g * lit, colour.b * lit, 1.0)
				shape = Vector2(1.0, SHAPE_LIGHT)
			P_RING:
				var ticks: float = p.age * TICKS_PER_SECOND
				var radius: float = p.size * 20.0 * (1.0 - pow(19.0 / 20.0, ticks))
				var fade: float = (1.0 - smoothstep(RING_HOLD, 1.0, t)) * RING_GAIN
				var tint: Color = Color(colour.r * fade, colour.g * fade, colour.b * fade, 1.0)
				var crest: Vector3 = p.pos + Vector3.UP * (MARK_LIFT * 4.0)
				var wide: float = sqrt(grow) * (1.0 + RING_WIDEN * radius)
				var inner: float = maxf(radius - RING_IN * wide, 0.0)
				_band(added, crest, inner, radius, Color.BLACK, tint)
				_band(added, crest, radius, radius + RING_OUT * wide, tint, Color.BLACK)
				continue
			P_SPARK:
				target = added
				var spark_size: float = p.size * grow
				var spd: float = p.vel.length()
				var ax: Vector3 = p.vel / maxf(spd, 0.001)
				var across: Vector3 = ax.cross(forward)
				across = across.normalized() if across.length() > 0.001 else right
				# A streak: the motion over about a 15th of a second (25-40 px at the game camera), at least six
				# times its width; the glow shader draws its head hotter than its tail.
				var half: float = maxf(spd * 0.032 * grow, spark_size * 6.0)
				dx = ax * half
				dy = across * spark_size
				shape = Vector2(half / spark_size, 0.0)
				# Yellow-hot to the fire's own orange to nothing.
				var k: float = pow(1.0 - t, 1.0)
				var c: Color = colour.lerp(_colours.fire, minf(t * 1.6, 1.0))
				colour = Color(c.r * k, c.g * k, c.b * k, 1.0)
			P_FRAG:
				target = added
				dx = right * p.size * grow
				dy = up * p.size * grow
				# A glowing fragment: the fire's orange, cooling to a dull red.
				var k3: float = pow(1.0 - t, 0.8)
				colour = Color(minf(colour.r * 1.5, 1.0) * k3, colour.g * k3 * (1.0 - 0.6 * t), colour.b * k3 * 0.4,
					1.0)
			P_SMOKE:
				var swell: float = p.size * (1.0 + 1.6 * t)
				dx = right * swell
				dy = up * swell
				colour.a = 0.3 * (1.0 - t) * minf(t * 8.0, 1.0)
				shape = Vector2(1.0, SHAPE_SMOKE)
			P_MIST:
				shape = Vector2(1.0, SHAPE_MIST)
				var g2: float = p.size * (1.0 + 1.1 * t)
				dx = right * g2
				dy = up * g2
				colour.a = 0.45 * (1.0 - t)
			P_FLASH:
				target = over
				var k2: float = 1.0 - t
				# Sprint 80 (`fxreach`): a flash by the square root (its bloom whitened the body at the full growth).
				var flash_size: float = p.size * sqrt(grow)
				if p.cap > 0.0:
					# Sprint 81 (`fxpeak`): no larger than its cap, its level eased with the distance's growth.
					flash_size = minf(flash_size, p.cap)
					k2 *= lerpf(1.0, PEAK_LEVEL, clampf((grow - 1.0) / (REACH_MAX - 1.0), 0.0, 1.0))
				dx = right * flash_size * (0.7 + 0.5 * t)
				dy = up * flash_size * (0.7 + 0.5 * t)
				colour = Color(colour.r * k2, colour.g * k2, colour.b * k2, 1.0)
			P_GLINT:
				target = added
				var k4: float = sin(t * PI)
				# A short four-point star: two thin streaks across each other.
				colour = Color(colour.r * k4, colour.g * k4, colour.b * k4, 1.0)
				_quad(added, at, right * p.size, up * p.size * 0.18, colour, Vector2(5.5, 0.0))
				dx = up * p.size
				dy = right * p.size * 0.18
				shape = Vector2(5.5, 0.0)
			P_CASE, P_FLECK, P_GIB:
				# A small solid body tumbling as it flies: a capsule in the camera's plane, its axis turning.
				var turn: float = p.spin + p.age * (24.0 if p.kind == P_CASE else (17.0 if p.kind == P_FLECK else 11.0))
				var axis2: Vector3 = right * cos(turn) + up * sin(turn)
				var body_size: float = p.size * (1.0 if p.kind == P_CASE else sqrt(grow))
				var long: float = body_size * (2.4 if p.kind == P_CASE else (1.6 if p.kind == P_FLECK else 1.35))
				dx = axis2 * long
				dy = axis2.cross(forward).normalized() * body_size
				shape = Vector2(long / body_size, SHAPE_SOLID)
				colour.a = 1.0 if p.kind == P_CASE else 1.0 - smoothstep(0.75, 1.0, t)
			P_DMIST:
				# Sprint 68: the dark mist of a creature's death, swelling and thinning.
				shape = Vector2(1.0, SHAPE_MIST)
				var g3: float = p.size * (1.0 + 1.4 * t)
				dx = right * g3
				dy = up * g3
				colour.a = DMIST_ALPHA * pow(1.0 - t, 1.5) * minf(t * 12.0, 1.0)
			P_SPURT:
				# Sprint 68: a spurt of the creature's blood along the spray: a mist drawn long on its motion.
				shape = Vector2(1.0, SHAPE_MIST)
				var along: Vector3 = p.vel.normalized() if p.vel.length() > 0.01 else p.dir
				var side2: Vector3 = along.cross(forward)
				side2 = side2.normalized() if side2.length() > 0.001 else up
				dx = along * p.size * grow * (1.6 + 2.5 * t)
				dy = side2 * p.size * grow * (0.7 + 0.6 * t)
				colour.a = 0.6 * (1.0 - t)
			P_TRACER:
				_draw_tracer(added, p, right, forward, grow, tracer_share)
				continue
			P_SCORCH:
				# Over the plate: a little towards the camera from where the round struck.
				at = p.pos - forward * 0.35
				colour.a = 0.85 * (1.0 - smoothstep(0.55, 1.0, t))
				shape = Vector2(1.0 + t, SHAPE_SCORCH)
			P_MUZZLE:
				var held: float = 1.0
				var fuller: float = 0.0
				if close_limit and eye != Vector3.INF:
					var eye_m: float = eye.distance_to(p.pos)
					held = close_level(eye_m, CLOSE_FLASH_MIN)
					# Sprint 80 (`fxnear`): as much fuller as the game's puffs are taken away.
					if near_flash:
						fuller = 1.0 - close_level(eye_m, 0.0)
				_draw_muzzle(added, p, t, right, forward, held, fuller, sqrt(grow))
				continue
		_quad(target, at, dx, dy, colour, shape)
	for batch: Batch in [liquid, added, over]:
		if batch.verts.is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = batch.verts
		arrays[Mesh.ARRAY_TEX_UV] = batch.uvs
		arrays[Mesh.ARRAY_TEX_UV2] = batch.uv2s
		arrays[Mesh.ARRAY_COLOR] = batch.colours
		_fx_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var material: Material = _glow_material
		if batch == liquid:
			material = _drop_material
		elif batch == over:
			material = _flash_material
		_fx_mesh.surface_set_material(_fx_mesh.get_surface_count() - 1, material)


## Sprint 67: a round's muzzle flash `t` (0..1) through its tick: a streak forward from the muzzle, hottest at
## the muzzle, two shorter petals off it in the screen's plane, and a round core; `p.size` is the round's own
## strength, `p.spin` its petals' turn.
## Sprint 68: `held` (1 unless `fxclose` holds it down near the camera) scales the flash's peak and, by its
## square root, its size.
## Sprint 80: `fuller` (0 unless `fxnear` draws it near the camera, up to 1) adds a hot volume ahead of the muzzle,
## a cone of two more streaks and a larger core, in place of the game's puffs it takes away; `grow` (`fxreach`, 1
## near) scales its size.
func _draw_muzzle(added: Batch, p: Particle, t: float, right: Vector3, forward: Vector3, held: float = 1.0,
		fuller: float = 0.0, grow: float = 1.0) -> void:
	# Drawn: [method _step] may now let it go (a flash reuses [member Particle.bounced] for this).
	p.bounced = true
	t = minf(t, 1.0)
	var k: float = (1.0 - 0.45 * t) * p.size
	var spread: float = 1.0 - 0.3 * t
	if held < 1.0:
		k *= held
		spread *= sqrt(held)
	if grow != 1.0:
		spread *= grow
	if fuller > 0.0:
		_draw_muzzle_body(added, p, k, spread, fuller, right, forward)
	var hot: Color = Color(p.colour.r * k, p.colour.g * k, p.colour.b * k, 1.0)
	var length: float = MUZZLE_LENGTH * p.size * spread
	var across: Vector3 = p.dir.cross(forward)
	across = across.normalized() if across.length() > 0.05 else right
	# The quad's +x end is its hot head: drawn backwards from the far end, so the head sits on the muzzle.
	var width: float = MUZZLE_WIDTH * grow
	_quad(added, p.pos + p.dir * length * 0.5, -p.dir * length * 0.5, across * width,
		hot, Vector2(length * 0.5 / width, 0.0))
	for side: float in [-1.0, 1.0]:
		var petal: Vector3 = p.dir.rotated(forward.normalized(), side * (0.95 + p.spin * 0.35))
		var petal_across: Vector3 = petal.cross(forward)
		petal_across = petal_across.normalized() if petal_across.length() > 0.05 else right
		var petal_length: float = PETAL_LENGTH * p.size * spread
		_quad(added, p.pos + petal * petal_length * 0.5, -petal * petal_length * 0.5,
			petal_across * width * 0.55, hot * 0.8,
			Vector2(petal_length * 0.5 / (width * 0.55), 0.0))
	var halo: Color = Color(hot.r * MUZZLE_HALO_SHARE, hot.g * MUZZLE_HALO_SHARE, hot.b * MUZZLE_HALO_SHARE, 1.0)
	var halo_up: Vector3 = right.cross(forward).normalized()
	_quad(added, p.pos + p.dir * MUZZLE_LENGTH * 0.2, right * MUZZLE_HALO * spread, halo_up * MUZZLE_HALO * spread,
		halo, Vector2(1.0, 0.0))
	var core: Color = hot.lerp(Color(k, k, k, 1.0), 0.3)
	var radius: float = MUZZLE_CORE * p.size * spread
	_quad(added, p.pos, right * radius, halo_up * radius, core, Vector2(1.0, 0.0))


## Sprint 80 (`fxnear`): the fuller flash near the camera, under the round's own streak -- a soft hot volume of the
## fire's colour ahead of the muzzle (what the game's puffs gave, without their flood), two more streaks either side
## of the forward one (a cone) and a larger white-hot core. `k` is the flash's level, `spread` its size this frame.
func _draw_muzzle_body(added: Batch, p: Particle, k: float, spread: float, fuller: float, right: Vector3,
		forward: Vector3) -> void:
	var fire: Color = _colours.fire if _colours.fire.a > 0.0 else p.colour
	var up: Vector3 = right.cross(forward).normalized()
	var level: float = k * fuller
	var volume: float = NEAR_VOLUME * spread
	_quad(added, p.pos + p.dir * MUZZLE_LENGTH * 0.35 * spread, right * volume, up * volume,
		Color(fire.r * NEAR_VOLUME_SHARE * level, fire.g * NEAR_VOLUME_SHARE * level,
		fire.b * NEAR_VOLUME_SHARE * level, 1.0), Vector2(1.0, SHAPE_LIGHT))
	var hot: Color = Color(p.colour.r * level, p.colour.g * level, p.colour.b * level, 1.0)
	for side: float in [-1.0, 1.0]:
		var ray: Vector3 = p.dir.rotated(forward.normalized(), side * (0.2 + p.spin * 0.08))
		var ray_across: Vector3 = ray.cross(forward)
		ray_across = ray_across.normalized() if ray_across.length() > 0.05 else right
		var ray_length: float = MUZZLE_LENGTH * 0.8 * p.size * spread
		_quad(added, p.pos + ray * ray_length * 0.5, -ray * ray_length * 0.5, ray_across * MUZZLE_WIDTH * 0.8,
			hot * 0.85, Vector2(ray_length * 0.5 / (MUZZLE_WIDTH * 0.8), 0.0))
	var radius: float = MUZZLE_CORE * 1.6 * p.size * spread
	_quad(added, p.pos + p.dir * 0.04, right * radius, up * radius, Color(level, level * 0.95, level * 0.85, 1.0),
		Vector2(1.0, 0.0))


## Sprint 80 (`fxtrail`): a round's afterglow -- a faint warm line from the muzzle ([member Particle.origin]) to where
## the round ended ([member Particle.pos]), at its brightest the moment the head is home, then fading; `grow`
## (`fxreach`) its width.
## Sprint 81 (`fxpeak`): `share` (1 unless the part is on) the level it takes among the afterglows seen at once, and near
## the camera `eye` it goes down to [constant PEAK_NEAR] of its level (by the path's nearest point).
func _draw_afterglow(added: Batch, p: Particle, t: float, right: Vector3, forward: Vector3, grow: float,
		share: float = 1.0, eye: Vector3 = Vector3.INF) -> void:
	var length: float = p.origin.distance_to(p.pos)
	if length < 0.05:
		return
	var fade: float = pow(1.0 - minf(t, 1.0), 2.0)
	var across: Vector3 = p.dir.cross(forward)
	across = across.normalized() if across.length() > 0.05 else right
	var warm: Color = p.colour.lerp(_colours.fire, 0.7) if _colours.fire.a > 0.0 else p.colour
	var k: float = fade * TRAIL_SHARE
	if peak_cap:
		k *= share
		if eye != Vector3.INF:
			var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(eye, p.origin, p.pos)
			k *= close_level(eye.distance_to(nearest), PEAK_NEAR)
	var width: float = TRACER_GLOW * 0.7 * grow
	var mid: Vector3 = (p.origin + p.pos) * 0.5
	# The quad's +x end is its hot head (xxi_glow.gdshaderinc): the end where the round struck.
	_quad(added, mid, p.dir * length * 0.5, across * width, Color(warm.r * k, warm.g * k, warm.b * k, 1.0),
		Vector2(length * 0.5 / width, 0.0))


## Sprint 81 (`fxblank`): a point-blank round's bolt -- a white-hot line with a warm glow from the muzzle
## ([member Particle.origin]) to where it strikes ([member Particle.pos]), hottest there, and a small hot star on the
## strike; at once at its brightest, gone in [constant BLANK_BOLT_SECONDS]. `grow` (`fxreach`) its width.
func _draw_bolt(added: Batch, p: Particle, t: float, right: Vector3, forward: Vector3, grow: float,
		eye: Vector3 = Vector3.INF) -> void:
	var length: float = p.origin.distance_to(p.pos)
	if length < 0.05:
		return
	var k: float = pow(1.0 - minf(t, 1.0), 0.7)
	if eye != Vector3.INF:
		# Near the camera the muzzle's own flash is the event: the bolt held down (the critic's loud close streak).
		k *= close_level(eye.distance_to(Geometry3D.get_closest_point_to_segment(eye, p.origin, p.pos)), BLANK_NEAR)
	var across: Vector3 = p.dir.cross(forward)
	across = across.normalized() if across.length() > 0.05 else right
	var warm: Color = p.colour.lerp(_colours.fire, 0.6) if _colours.fire.a > 0.0 else p.colour
	var mid: Vector3 = (p.origin + p.pos) * 0.5
	var glow_width: float = TRACER_GLOW * BLANK_BOLT_WIDTH * grow
	var core_width: float = TRACER_WIDTH * BLANK_BOLT_WIDTH * grow
	# The quad's +x end is its hot head (xxi_glow.gdshaderinc): the strike.
	_quad(added, mid, p.dir * length * 0.5, across * glow_width, Color(warm.r * k * 0.5, warm.g * k * 0.5,
		warm.b * k * 0.5, 1.0), Vector2(length * 0.5 / glow_width, 0.0))
	_quad(added, mid, p.dir * length * 0.5, across * core_width, Color(p.colour.r * k, p.colour.g * k,
		p.colour.b * k, 1.0), Vector2(length * 0.5 / core_width, 0.0))
	var up: Vector3 = right.cross(forward).normalized()
	var star: float = IMPACT_SIZE * sqrt(grow)
	_quad(added, p.pos, right * star, up * star, Color(p.colour.r * k * 0.8, p.colour.g * k * 0.8,
		p.colour.b * k * 0.8, 1.0), Vector2(1.0, 0.0))


## Sprint 68 (`fxtracer`): a round's tracer -- a thin white-hot line with a warm glow round it, its head hottest,
## its trail reaching back towards the muzzle (never past it); once the record's life is over the trail closes on
## the head and fades in [constant TRACER_FADE].
## Sprint 80: `grow` (`fxreach`, 1 near) lengthens its trail and widens its line and glow.
## Sprint 81 (`fxpeak`): `share` (1 unless the part is on) the level its glow takes among the tracers seen at
## once, its line the square root of it.
func _draw_tracer(added: Batch, p: Particle, right: Vector3, forward: Vector3, grow: float = 1.0,
		share: float = 1.0) -> void:
	var step: float = p.vel.length() / TICKS_PER_SECOND
	var head: Vector3 = p.pos
	# From the muzzle (a step behind where the record is born) to the head.
	var reach: float = p.origin.distance_to(head) + step
	var fade: float = 1.0
	if p.age > p.flight:
		fade = clampf(1.0 - (p.age - p.flight) / TRACER_FADE, 0.0, 1.0)
	# Sprint 80 (`fxreach`): `grow` (1 near) lengthens its trail and widens its line and glow.
	var length: float = minf(TRACER_TRAIL * grow, reach) * (0.35 + 0.65 * fade)
	if length < 0.01 or fade <= 0.0:
		return
	var across: Vector3 = p.dir.cross(forward)
	across = across.normalized() if across.length() > 0.05 else right
	var k: float = fade * p.size
	var line_k: float = k * sqrt(share) if share < 1.0 else k
	var core: Color = Color(p.colour.r * line_k, p.colour.g * line_k, p.colour.b * line_k, 1.0)
	var warm: Color = p.colour.lerp(_colours.fire, 0.6) if _colours.fire.a > 0.0 else p.colour
	var glow: Color = Color(warm.r * k * 0.4, warm.g * k * 0.4, warm.b * k * 0.4, 1.0)
	if share < 1.0:
		glow = Color(glow.r * share, glow.g * share, glow.b * share, 1.0)
	var mid: Vector3 = head - p.dir * length * 0.5
	var glow_width: float = TRACER_GLOW * grow
	if share < 1.0 or peak_cap:
		# Sprint 81 (`fxpeak`): its glow widened by the square root only (at the full growth it bloomed into a bar).
		glow_width = TRACER_GLOW * sqrt(grow)
	var core_width: float = TRACER_WIDTH * grow
	# The quad's +x end is its hot head (xxi_glow.gdshaderinc).
	_quad(added, mid, p.dir * length * 0.5, across * glow_width, glow, Vector2(length * 0.5 / glow_width, 0.0))
	_quad(added, mid, p.dir * length * 0.5, across * core_width, core, Vector2(length * 0.5 / core_width, 0.0))


## Sprint 67 (`fxblood`): every live blood card as the layer's liquid, at the record's own position: a faint
## mist first (the spray's volume), then the droplet along the record's motion and its satellites, which spread
## as the card ages. The records are read, never written; a card leaves the picture with its record.
func _draw_cards(liquid: Batch, right: Vector3, up: Vector3, forward: Vector3) -> void:
	var live: Array[Card] = []
	for value: Variant in _cards.values():
		var card: Card = value
		if card.drawn and card.blob.alive and card.blob.delay == 0:
			live.append(card)
	var mist: Color = _colours.blood
	for card: Card in live:
		var age: float = clampf(1.0 - float(card.blob.life) / float(card.life0), 0.0, 1.0)
		var at: Vector3 = WorldSpace.to_godot(card.blob.x, card.blob.y, card.blob.z)
		var grow: float = CARD_MIST * (1.0 + 1.2 * age)
		mist.a = CARD_MIST_ALPHA * (1.0 - age)
		_quad(liquid, at, right * grow, up * grow, mist, Vector2(1.0, SHAPE_MIST))
	var drop: Color = _colours.blood
	drop.a = 0.97
	for card: Card in live:
		var age: float = clampf(1.0 - float(card.blob.life) / float(card.life0), 0.0, 1.0)
		var at: Vector3 = WorldSpace.to_godot(card.blob.x, card.blob.y, card.blob.z)
		var speed: float = maxf(card.last_vel.length(), 0.5)
		var axis: Vector3 = card.last_vel / speed if card.last_vel.length() > 0.001 else up
		var side: Vector3 = axis.cross(forward)
		side = side.normalized() if side.length() > 0.001 else right
		var half_len: float = card.size + speed * 0.012
		_quad(liquid, at, axis * half_len, side * card.size, drop, Vector2(half_len / card.size, SHAPE_DROP))
		for i: int in range(card.spread.size()):
			var size: float = card.size * card.shares[i]
			var off: Vector3 = (right * card.spread[i].x + up * card.spread[i].y) * (0.03 + 0.2 * age)
			var half2: float = size + speed * 0.008
			_quad(liquid, at + off, axis * half2, side * size, drop, Vector2(half2 / size, SHAPE_DROP))


## A closed flat band on the floor plane between two radii, one colour per edge (black adds nothing: a soft edge).
## Every vertex takes the middle of the glow shader's square, so the light is even all the way round.
static func _band(batch: Batch, centre: Vector3, from: float, to: float, from_colour: Color,
		to_colour: Color) -> void:
	from_colour = from_colour.clamp()
	to_colour = to_colour.clamp()
	for i: int in RING_SEGMENTS:
		var a0: float = TAU * float(i) / float(RING_SEGMENTS)
		var a1: float = TAU * float(i + 1) / float(RING_SEGMENTS)
		var u: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var v: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		batch.verts.append_array(PackedVector3Array([centre + u * from, centre + u * to, centre + v * to,
			centre + u * from, centre + v * to, centre + v * from]))
		batch.colours.append_array(PackedColorArray([from_colour, to_colour, to_colour,
			from_colour, to_colour, from_colour]))
		for _k: int in 6:
			batch.uvs.append(Vector2(0.5, 0.5))
			batch.uv2s.append(Vector2(1.0, SHAPE_DROP))


## The vertex colour is stored as 8-bit unorm: a channel over 1 is clamped here, deliberately (the glow
## shaders lift it by their `energy`).
static func _quad(batch: Batch, at: Vector3, dx: Vector3, dy: Vector3, colour: Color, shape: Vector2) -> void:
	colour = colour.clamp()
	var a: Vector3 = at - dx + dy
	var b: Vector3 = at + dx + dy
	var c: Vector3 = at + dx - dy
	var d: Vector3 = at - dx - dy
	batch.verts.append_array(PackedVector3Array([a, b, c, a, c, d]))
	batch.uvs.append_array(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1),
		Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]))
	for _i: int in range(6):
		batch.colours.append(colour)
		batch.uv2s.append(shape)


## How many marks lie on the floor (those fading out included) and how many particles are in the air.
func counts() -> Vector2i:
	return Vector2i(_marks.size(), _particles.size())


## How many marks are alive (not evicted), pools, splats, scorches and chips first, specks second (casings are
## not counted).
func living() -> Vector2i:
	var out: Vector2i = Vector2i.ZERO
	for mark: Mark in _marks:
		if mark.evicted_at == NOT_EVICTED:
			if mark.is_speck:
				out.y += 1
			elif mark.kind != M_CASING:
				out.x += 1
	return out


## How many pools and splats the floor's table holds now (0 unless the layer is on and the floor takes them).
func floor_pools() -> int:
	return maxi(_pool_count, 0)


## How many light pulses are lit now or waiting to light.
func pulses() -> int:
	return _pulses.size()


## Every value that decides how the node looks, as one string: the same events must give the same one
## whatever the frame rate (positions excluded: they move with the step).
func look() -> String:
	var parts: PackedFloat32Array = PackedFloat32Array()
	for mark: Mark in _marks:
		parts.append_array(PackedFloat32Array([mark.seed_value, mark.angle, mark.length, mark.width,
			mark.tint.r, mark.tint.g, mark.tint.b, float(mark.kind), mark.birth]))
	for p: Particle in _particles:
		parts.append_array(PackedFloat32Array([float(p.kind), p.life, p.size, p.delay, p.colour.r, p.colour.g,
			p.colour.b, 1.0 if p.speck != null else 0.0, p.spin]))
	for pulse: Pulse in _pulses:
		parts.append_array(PackedFloat32Array([pulse.radius, pulse.decay, pulse.colour.r, pulse.colour.g,
			pulse.colour.b, pulse.birth]))
	return parts.to_byte_array().hex_encode().sha256_text()
