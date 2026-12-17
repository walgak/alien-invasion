# Space Warp — build 18 follow-up list

## Current design and source changes

- Infinite flight is the player-facing game mode. Levels, chapter selection, mission briefings/results, and split mode-difficulty controls have been removed. Home contains the infinite-flight prompt and one Settings button.
- Tutorial completion offers infinite flight, practice again, or Home. Written How to play describes the current endless game.
- Previous campaign unlocks and medals remain in saved records. Older split-difficulty saves retain their selected infinite-flight difficulty when migrating to the single flight setting.
- Small aliens show their exhaust while resisting gravity again, including the five 3D hull variants. Their existing gravity steering and physics remain intact.
- Leviathan is a new 3D capital carrier whose broad, thick hull dwarfs the ordinary bosses. It arrives after each five ordinary boss victories: 5, 10, 15, and onward.
- Leviathan opens its reactors left → right → center. Attack the active glowing reactor; an overload interval separates stages. Telegraphs identify alternating column barrages and their safe lane. Its victory does not advance the ordinary-boss difficulty counter or consume the pending ordinary boss deck.
- The irregular reconstructable asteroids, icy comet fragments/tails, thirty planets, five scout hulls, parallel triple fire, black-hole traffic and smooth shield deflection from earlier updates are retained.

Build 18 installation, native package verification and signing status belong to the final receipts in `build/dec03-update/` and `INSTALL-ON-IPHONE.md`. This list does not claim that the new build has already been installed or physically playtested.

## Retired because the design changed

- Campaign levels and chapter/batch expansion are no longer pending work. The former proposal is archived in `LEVELS-AND-FUTURE-ENCOUNTERS.md`; its stored progress is retained for compatibility.
- The old early-level balance findings, optional campaign medal balance, and review of the second level batch no longer apply to the player-facing game. The ten-shot electron loadout remains in infinite flight.
- Separate level/infinite difficulties and the prompt to reconcile those modes have been removed with levels.

## Skipped by request

- Real rewarded ads, store purchases, payment processing and reward delivery. Resupply offers remain previews and cannot charge money or claim a real ad reward.
- APK AirDrop. The APK remains local.

## Left for review or verification

- Playtest Leviathan's readable safe lanes, reactor aim windows, health, pressure/relief and reward value across difficulties. Automated checks establish mechanics and reachability; they do not establish final enjoyment or balance.
- Store endless personal bests separately by difficulty. An Extreme Easy score is currently still displayed after switching to Extreme.
- Expand practical training for cannon/electron use and sustained gravity survival. Teach comet timing when it first appears in endless flight. The current gravity lessons validate tapping before the full event ends.
- Add last-good save recovery. A deliberately malformed test record silently falls back to fresh progress; that experiment does not demonstrate spontaneous save corruption.
- Unify remaining art detail density, especially the ornate original Specter versus the four broad-panel models. The recommended direction remains stylized, physically lit 2.5D with shared graphite armor, bevel highlights, restrained glow and readable blue player ammunition.
- Broaden audio variety and add separate music/effects controls. Actual speaker/headphone listening remains unassessed.
- Physical Android checks of the tutorial audio fix, vibration cancellation, launcher theme behavior, startup and sustained performance. Previous native package checks do not replace a device playtest.
- Extended iPhone gameplay, touch feel and sustained performance, especially the larger carrier, crowded fights, interruptions and pause/resume. Installation and a verified running process are separate from a full physical playtest.
- Recheck pausing during active black-hole gravity on a physical iPhone. The December 8 simulator retest passed Leviathan's pause and resume checks, but the alien gravity scene advanced during its paused capture. The same gravity setup stayed frozen in the desktop logic check. See `build/dec07-simulator/simulator-delivery.json` and `simulator-recheck-results/report.txt` for the simulator results.
- Store-release setup and the final economy remain future work; live ads and purchases are intentionally skipped for now.

## Historical finished-game review

The **6.5/10** assessment dated 28 November 2026 reviewed the game before levels were removed and before Leviathan and the restored gravity exhaust. It is historical, not a rating of build 18. Its campaign-specific balance and progression criticisms are retired with that design. The independent unfinished items retained above still need review.

The historical category scores and evidence remain in `build/nov28-review/review_notes.json` and `review_probe_results.json`. That review included source inspection, actual GPU frames, isolated simulations and disposable-save probes. It did not include sustained physical Android/iPhone testing or a speaker/headphone listening review. Build 18 has not been assigned a replacement finished-game score.
