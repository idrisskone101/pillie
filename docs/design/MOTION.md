# How Pillie moves

This is the motion language for the app. Idriss approved it on November 29, 2026, from the A2 redesign's motion specs (ENG-251). Read it before you add or change an animation, and stay inside it the way you stay inside the colours and the type.

- The worked examples, with frames and every number: Paper board **A2 · Motion specs (ENG-251)** on the App elevation page, https://app.paper.design/file/01M0CY46QC0KP5Q2YY1VB87H28/p-V-0
- A playable version of those examples: `docs/design/app-elevation-2026-11/motion/` (see its README).
- The tokens in code: `Pillie/Pillie/Shared/PillieMotion.swift`.

## The rules

1. **One thing travels.** Each movement has a single object that carries the eye: the pill, the coral pill in the tab bar, the week row, the colour. Everything else fades where it stands. If two things are moving across the screen at once, one of them should be fading instead.
2. **The surface is the screen.** When something opens, the thing you tapped grows into the new screen and keeps its colour the whole way. Do not slide a new page over it. Going back is the same path in reverse.
3. **Leaving is quicker than arriving.** The way back uses a shorter, tighter spring than the way in.
4. **Movement follows its cause.** Something the person earned gets a small celebration that starts from the thing they touched (sage spreading from the pill). Something that happened on its own drifts in slowly, with no haptic. A correction gets the plain standard change.
5. **A finger drives progress, not time.** If something is pulled, it tracks the finger one to one. A spring only takes over on release, starting from the finger's speed.
6. **Bounce belongs to small things.** Controls the size of a thumb may stretch and overshoot (the tab pill, a badge). Full-screen surfaces and layout changes settle without a visible bounce.
7. **The first frame only draws.** Prepare haptics on touch down. Keep analytics queued. Allocate nothing on the frame that starts a movement.
8. **Reduce Motion fades, it never travels.** Nothing crosses the screen, grows or stretches. Changes cross-fade on the calmer timings `PillieMotion` already has.
9. **No replay for what you missed.** A state that changed while the app was away is simply there when it opens.

## The curves

Springs are written `response / dampingFraction`.

| Name | Value | Use it for | In `PillieMotion` |
|---|---|---|---|
| Surface open | spring 0.5 / 0.86, settles in about 365 ms | A surface growing to fill the screen | `surfaceOpen` |
| Surface close | spring 0.42 / 0.9, about 345 ms | The way back, and a pulled sheet or fold settling on release | `surfaceClose` |
| Pill front | spring 0.28 / 0.72 | The leading edge of a stretching control | `pillFront` |
| Pill back | spring 0.4 / 0.72 | Its trailing edge | `pillBack` |
| Capsule return | spring 0.45 / 0.5, dips 16% under | A container springing back after it widened | `capsuleReturn` |
| Reward | spring 0.35 / 0.6 | A badge or mark popping in after a success | `rewardSpring` |
| Commit | spring 0.3 / 0.7 | A press or a commit on a small control | `commitSpring` |
| Entrance | timing curve 0.2, 0.8, 0.2, 1 | Content arriving, a colour wash spreading | `entrance` (500 ms) |
| Standard | ease in out, 250 ms | Plain state changes, the tab page slide | `standard` |
| Quick | ease in out, 160 ms | Small fades | `quick` |
| Drift | ease in out, 400 ms | A state change nobody caused (a pill going late) | `drift` |

Reduce Motion and constrained devices use the calmer profiles in `PillieMotion`: 120 ms for quick, 160 ms for standard, drift and the springs (every spring in the table), 220 ms for entrance.

Short fades of 80 to 200 ms with no curve named are linear.

## The patterns

**A card grows into a screen.** The card's frame and corner radius animate to the full screen on Surface open. The one object that links both views travels on the same spring and cross-fades into its larger self while it is still small. The card's other content fades out in place in 120 ms and does not scale. The new screen's content fades in and rises 10 pt on Entrance, staggered 40 to 60 ms from top to bottom, starting at 160 ms. Chrome that does not belong to the new screen (the tab capsule) fades out underneath. Back: content fades out first, then the surface shrinks on Surface close. Stepping back from a garden shelf is one move: its content fades in 120 ms as the shelf starts to shrink, and the wall comes in on the shelf's own progress, under a pinch too, so it is whole as the shelf lands.

**A wash.** A colour change that someone earned spreads as a circle from the thing they touched, clipped to the surface, on Entrance over 450 ms. Use it for the reward only, never for the way back.

**A stretching pill.** Give the two edges their own springs: the edge facing the destination on Pill front, the other on Pill back. The control stretches, lands, dips slightly under its width and rests. Its height does not change. Whatever sits under it takes its "selected" look from a mask, with no timing of its own.

**A pill held by a finger.** A finger that moves along the tab capsule picks the pill up, like the system tab bar's lens. The pill grows to 1.16 on Commit under clear glass tinted coral and follows the finger one point per point, no further than the first and last tabs. Each tab it crosses gives one selection tick. On release it lands on the nearest tab on Pill back, starting from the finger's speed, the glass fades out in 160 ms where the finger left it, and the capsule breathes as for a tap. The pages slide once, on release. With Reduce Motion the pill is not carried: it fades from tab to tab under the finger.

**A container that breathes.** When the pill moves, its container widens from the centre in 85 ms (8 pt for one step, 12 for two), then comes back on Capsule return. Only its padding grows. What is inside stays put. The tab capsule is dark liquid glass, so it widens as one piece of glass with the pill stretching on top of it (board **A2 · Tab capsule · liquid glass**).

**A fold driven by the finger.** Map the pull to a progress from 0 to 1 and derive every position and opacity from it. The piece under the finger moves one point per point. Rows that leave slide out under a pinned edge and are clipped, not faded. On release, settle to the nearer state on Surface close. A flick faster than 500 pt a second decides the direction.

**A state change nobody caused.** 400 ms, ease in out, colour and layout together, no haptic. It plays only if the screen is visible at that moment.

**A correction.** Standard, 250 ms. No wash, no bounce.

## How to work on motion

1. Decide which single thing travels. Write down what every other element does: stays, fades, or is covered.
2. Prototype it where it can be played and scrubbed. The `motion/` folder has a small time-driven engine for this. It uses the SwiftUI spring formulas, so the numbers carry over.
3. Put frames and a timing table on Paper. Say what happens with Reduce Motion on.
4. Build it from the numbers. Do not guess a timing.
5. Judge the feel on a phone, in a Release build. The simulator and the browser both lie about smoothness. Tune the spring there, then carry the new number back to the prototype, the board and this file.

## What stays as it is

- The tab pages keep their full-width slide. It was tried as a fade with a nudge and rejected.
- The pack's pop is stop motion: snap, crunch, pop, with no cross-fade.
- `CADisableMinimumFrameDurationOnPhone` stays on.
