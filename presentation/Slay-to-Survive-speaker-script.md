# Slay to Survive — Course Presentation

Allow 4 minutes 40 seconds for the six slides, including a two-minute demo. Rehearse with a 20-second buffer.

Have the game or the [demo video](Slay-to-Survive-gameplay-demo.mp4) ready with the build and boss encounter queued. Slide 2 is your cue to switch to the demo.

## 1. Slay to Survive (0:00–0:15)

Hi everyone. Slay to Survive is a top-down survival roguelike. You start with a pistol, build your loadout through upgrades, and fight through three floors.

## 2. Gameplay demo (0:15–2:15)

Let’s see the game in action. Automatic attacks let you focus on movement and dashing. Upgrade cards change your attacks. Then watch how a boss attack is signalled and avoided.

Allow about 30 seconds for movement and dashing, 40 seconds for card selection and weapon effects, and 50 seconds for the boss fight. Return to the slides by 2:15.

## 3. Playability (2:15–2:45)

The game is easy to start, but keeps giving you decisions. Auto-fire lets you focus on positioning and dash timing. Combat pauses for upgrades, so you can compare the cards. Three floors and different bosses give each run a clear goal.

## 4. Creativity (2:45–3:20)

The creative focus is the build system. Its 61 items change how attacks behave. Lasers can refract between enemies, while bullets can pierce and split. You can equip only three weapons, so every new weapon uses a limited slot. The same starting pistol can lead to different builds.

## 5. Technical mastery (3:20–4:05)

The implementation combines distinct boss attack states with consistent hit rules. Attacks share hit records, and split fragments cannot split again. A spatial grid reduces collision queries. In the 135-enemy split-shot test on an M4, median logic-frame time fell from 3.445 to 1.187 milliseconds. State summaries matched across 16,200 simulation frames before and after optimisation. This measures logic time for that test, not FPS.

The figures come from the earlier project benchmark. They are the median logic-frame times across three runs on an M4 with 135 enemies and splitting shots. Rendering was outside the measurement.

## 6. Own work and acknowledgements (4:05–4:40)

Finally, our estimated own contribution is about 50 percent of the code and 30 percent of the assets. AI assisted with writing code. Our work includes procedural effects and UI design and implementation. Monster artwork and some effect and UI graphics use existing packs. The course tutorials provided the foundations listed here. Full asset credits are in the README. Thank you.

The code and asset percentages are the authors’ estimates. The team designed and implemented the UI and procedural effects. External packs supplied monster art and some effect and UI graphics. The course references identify the foundations the team used. They do not quantify how much code came from tutorials.
