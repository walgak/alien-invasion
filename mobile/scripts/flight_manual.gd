extends RefCounted
const TEXT := """[b]Intercept escaping scouts[/b]
Small aliens that flee through the bottom leave your hull intact. Intercept them to earn 100 points each and work toward support drops and gravity shots. Clear a complete formation of three or more for a 150-point bonus. Shoot the first scout with gold chevrons to earn a gun upgrade.

[b]Read the flock[/b]
Small aliens follow curved, wavy lines like a flock of birds. They can enter or leave through either side, turn together and make several circuits before a final dive toward the bottom. The sparks and colored glow announce that final dive, wherever your ship is. A pause or sharp turn can produce an aimed shot even from an alien that does not fire regularly. Watch the turn, then move.

[b]Fog and depth[/b]
Fog lies on the ship's flight plane. Your movement disturbs it and leaves a wake, helping you judge speed. Some alien lines rise above the fog or dip below it. This altitude and fog are visual depth cues, not another control axis or protection from a hit. Keep following the aliens when the haze crosses their path.

[b]Move and fire[/b]
Hold your ship or the lower part of the screen to fire. Drag that finger sideways or up and down to steer within the lower flight area. Follow either side for additional flight space as the view scrolls. Lift to stop firing. A second finger can use a weapon button or tap a target without interrupting steering.

[b]Cannons[/b]
Briefly tap an alien to send one homing cannon. Holding or dragging in the flight area steers and fires the primary guns. Tap the cannon button to launch a volley at visible aliens; with no small targets, it can fire at the boss. The alien volley requires at least five cannons. Cannons share one stock, and only one cannon can target a boss at a time.

[b]Gravity resistance[/b]
Rapid taps briefly cancel the pull or push. Holding your finger does not repeat resistance, and taps do not regain ground already lost. Survive until the field closes. Contact with a black event horizon is fatal; the swallowing animation continues afterward. During a white-hole attack, the luminous world boundary shows where the push can end your run.

[b]Your gravity cannon[/b]
Every ten eligible alien defeats earn one gravity shot; you can store five. The button shows ready shots, while its rim shows progress toward the next shot and becomes full when all five are stored. Tap the gravity button, then tap and release a destination in the upper half. You have three seconds to choose; otherwise it fires at the automatic target. Tap the button again to cancel. Launch spends one shot and preserves the remaining shots and partial progress. A collected shield allows you to fire while enemy gravity is active. Your own gravity kills do not recharge it. Your fields also pull you: distant fields last longer to allow the full journey, so do not rely on them expiring before they reach you.

[b]Shields and asteroid redirection[/b]
A shield pickup gives ten seconds of protection and freedom to steer through gravity. Position the shield below an incoming asteroid to turn it back up the screen. The angle matters. Redirected rocks can hit aliens and exposed bosses. During a gravity fight the ship automatically sparks approaching asteroids away. The temporary ward during gravity tapping protects against ordinary hazards, but it is not full protection from a gravity core or white boundary.

[b]Comets[/b]
Comets have luminous tails and an explosive core. Shooting one breaks it into smaller comets and creates a damaging blast. Even the smallest fragment explodes when destroyed. A nearby blast kills a small alien, costs an unshielded ship one life, or damages an exposed boss. Keep your distance or collect a shield before detonating one. A shield can return a comet toward the aliens. Comets have their own blast rewards.

[b]Laser[/b]
A laser pickup adds a stored charge. Equip it with its button, then hold to fire. Each charge has ten seconds of actual firing: lifting your finger preserves the remaining time. Tap the laser button again to return to normal guns. Asteroids and comet nuclei reflect the beam away from you; sustained contact also pushes them. The laser does not directly detonate a comet. Move to control the reflection and the direction of the push. Black holes absorb beams; white fields bend them.

[b]Electron weapon[/b]
Every infinite run starts with ten electron shots. The lightning button spends one stored charge when it finds a target; an empty-screen tap spends nothing. Pickups refill the stock up to ten. Its near-instant curling strike clears crowded screens, reaching nearby targets in sequence. Contact stuns targets immediately; they explode half a second later. Rocks melt instead of splitting. Comet nuclei detonate at that delayed instant without leaving new fragments, so keep clear of their blast zones.

[b]Visual dodges[/b]
The cockpit core is the hit area. A bullet or rock grazing the wider hull can trigger a 3D tilt or roll. Faster, longer swipes can make the maneuver more elaborate. These animations do not grant immunity or change the hitbox. Keep steering to avoid the core being struck.

[b]Hull and gun upgrades[/b]
You have at most three lives. Ordinary bullets and alien collisions cost one life and downgrade your permanent guns: plasma → triple → double → single. A life pickup repairs hull but never restores guns. Only weapon pickups upgrade them. A temporary laser returns to the downgraded gun tier. An unshielded asteroid hit or gravity failure can end the run outright.

[b]Bosses[/b]
Destroy a boss's alien guards before attacking the hull. When the gold brackets appear around its core, shots do double damage briefly. Watch for this after a special attack or a shield return into Asteroid Forge. Armor breaks away as bosses weaken. Black and white bosses leave active fields when defeated, so keep resisting until all fields close. The asteroid forge leaves an active core that finally explodes. Clearing an entire large rock family can earn a special pickup.

[b]Leviathan capital carrier[/b]
After every five ordinary boss victories, the much larger Leviathan arrives. Its three reactors open in order: left, right, then center. Attack the active glowing reactor; the other armor stays protected. Column barrages alternate across the screen. Read the warning lanes and move into a clear opening before the shots arrive. Each destroyed reactor causes a brief overload pause before the next one opens. Defeating Leviathan does not advance the ordinary-boss difficulty counter.

[b]The Comet Forge[/b]
This boss keeps its own shield on permanently. Direct bullets, cannons, lasers and electron strikes cannot hurt its hull. Its thrown comets are the opening: detonate one while its center is inside the shield and its outer rim has crossed the shield's edge. The explosion can reach the boss. An explosion fully outside the shield cannot. Each comet family can damage it once; its smaller fragments cannot repeat that hit. Read each throw, prime the comet and time the final shot. It joins the boss rotation after the opening encounters.

[b]Equipment and pauses[/b]
Bright, larger buttons have equipment ready. A dim button with a bright + is empty. Tapping it pauses the flight and opens resupply choices; ads and purchases are not connected in this preview. Closing the panel restores the pause menu. Pausing, opening another app, or leaving the game freezes gameplay timers and releases your held touch. Resume, then hold again to fire.

[b]Sound and display[/b]
Settings lets you control music, effects, and vibration separately. Reduced Effects softens flashes and distortion and disables screen shake. Incoming shots, gravity boundaries, and boss warning cues stay visible.

[b]Infinite flight and practice[/b]
Tap the home screen to begin an infinite run. Clear alien flocks, manage incoming rocks and survive escalating boss encounters. Tutorial practice does not change your records or consume equipment from a real run. Replay it from Settings whenever you want.

[b]Pilot Log[/b]
The Pilot Log tracks bosses you have reached and feats such as a complete interception, a reflected laser kill, a shield-returned rock hitting a boss or a successful Comet Forge overload. Reaching a boss unlocks a practice flight at your chosen difficulty. Practice starts with triple guns and its own fresh supplies. Survive the boss and its aftermath to record a practice victory.

[b]Difficulty and hints[/b]
Easy with Hints uses the same combat settings as Easy and adds advice and weapon highlights during flight. The other settings keep tips in quiet transition windows. Difficulty changes alien and meteor frequency, alien shooting, boss endurance and support drops, especially shields. Choose the difficulty for your next run in Settings. Repeated early losses, including at the first boss, can bring up the option to adjust it.
"""
