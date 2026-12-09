# Garden edge cases

Every case the garden has to handle, what happens, where it is drawn on the board, and who decided it. This is the list from section 12 of the board, as of Dec 8 2026.

- **Idriss**: he decided it.
- **Claude, not confirmed**: a call made to close a gap. He has seen it on the board and has not changed it. Build it as written.
- **How the app already works**: follows from the streak, patch, ring, break and History code.
- **Waiting on Idriss**: do not build a guess. See the epic.


## Starting out

| Case | What happens | Board section | Decided by |
|---|---|---|---|
| First visit, nothing planted | One shelf, five empty pots and 5 seeds to start with, which is one daisy. | 13 | Claude, not confirmed |
| A full can and nothing planted | The can waits. The hint and the pill screen both point at Seeds. | 13 | Claude, not confirmed |
| Updating with a streak already running | The shelves that streak has earned are open on the first visit. Seeds still start at 5. | 13 | Claude, not confirmed |
| Patch or ring instead of the pill | Every worn day counts, so the can fills each morning with nothing to log. A missed change is one missed day, so plants die only after four missed changes in a row. | 13 | How the app already works |
| First visit during a break week | The garden rests. Seeds can be planted and wait for the first water. | 10 | Claude, not confirmed |

## An ordinary day

| Case | What happens | Board section | Decided by |
|---|---|---|---|
| Pill taken | One seed, and the can fills. | 1 | Idriss |
| Every seventh day in a row | Four seeds, not one. | 2 | Claude, not confirmed |
| Water never poured, or half poured | It soaks in overnight. Skipping the can costs nothing. | 3 | Claude, not confirmed |
| Pill logged from the notification | The can is full the next time the app opens. | rule only, no screen | Claude, not confirmed |
| Empty can dragged anyway | It does not pour, and the hint says today's pill fills it. | 15 | Claude, not confirmed |
| Water on a watered plant, an empty pot or a dead plant | Nothing happens and no water is used. | rule only, no screen | Claude, not confirmed |
| Pill undone on Home | Today's seed and water go back. Taking it again restores both. A day pays once. | 17 | Claude, not confirmed |
| A past day fixed in History, or caught up late | The garden is worked out again from the corrected log. | 17 | Claude, not confirmed |
| A day marked as skipped | Counts like a break day. The garden rests. | 10 | How the app already works |

## Missed days

| Case | What happens | Board section | Decided by |
|---|---|---|---|
| One missed day | Every plant dries a step and the can is empty. A can costs 10 seeds. | 10 | Idriss |
| Two missed days | One can lifts the plants a step. Two cans keep the streak. | 15 | Claude, not confirmed |
| Three missed days | The streak has ended. A can still saves the plants. This corrects the earlier board, which stopped selling cans here. | 15 | Idriss |
| Four missed days | Every plant on the wall dies at once. | 11 | Idriss |
| Seeds and bulbs still underground | They do not dry and they survive the fourth day. | 11 | Claude, not confirmed |
| Not enough seeds for a can | The button says how many are missing. Today's pill is the free way. | 15 | Claude, not confirmed |
| Pill taken first, after missed days | The can stays on sale until the end of that first day back, so the streak can still be kept. After that day it is gone. | 15 | Idriss |
| No missed day | There is no can to buy, so seeds cannot buy extra growth. | 15 | Idriss |
| A break week in the middle of missed days | The count waits through the break and picks up after it. | 18 | Claude, not confirmed |
| Coming back after a long time | The dead wall, with one kind note the first time. | 17 | Claude, not confirmed |
| Waters itself, then a missed day | Plants dry the same way. The can offer moves to the hint row. | 15 | Claude, not confirmed |

## Seeds

| Case | What happens | Board section | Decided by |
|---|---|---|---|
| Not enough seeds for a plant | Faded tiles can still be tapped. The button says how many are missing. | 14 | Claude, not confirmed |
| No seeds at all | The menu opens and says where seeds come from. | 14 | Claude, not confirmed |
| Every pot full | The menu opens and says why it cannot plant. Nothing is spent. | 14 | Claude, not confirmed |
| Packet dropped on a taken pot, or off the shelf | It goes back to the tray and no seeds are spent. | 14 | Claude, not confirmed |
| Changing your mind while carrying a packet | Cancel sits beside the hint. | 8 | Claude, not confirmed |
| Planting while the garden is wilting or resting | Allowed. The seed waits for water and does not dry. | rule only, no screen | Claude, not confirmed |
| 72 kinds in one menu | Three tabs, and each one scrolls. | 8 | Idriss |
| Long plant names in other languages | Names break onto a second line and the row grows with them. | 14 | Claude, not confirmed |

## Shelves

| Case | What happens | Board section | Decided by |
|---|---|---|---|
| Locked shelf tapped | A sheet offers it early for seeds and says how many days are left. | 16 | Idriss |
| Not enough seeds for the shelf | The button says how many are missing. | 16 | Claude, not confirmed |
| Shelf opened by the streak | The pill screen says so, and the new shelf is marked once. | 16 | Idriss |
| Streak ends | Shelves never close. The next one needs a new streak or seeds. | 16 | Idriss |
| The sixth shelf | Opens at 100 days in a row, or early for 85 seeds. | 16 | Claude, at Idriss's request (Dec 8) |
| All six shelves full | Thirty pots is the whole wall. Clear a pot to plant something new. | 14 | Claude, not confirmed |

## Plants

| Case | What happens | Board section | Decided by |
|---|---|---|---|
| Leaf or stem cut | It grows back with the next watering. | 7 | Idriss |
| Bloom or fruit picked | It goes to the vase and grows back. The pot stays planted. | 17 | Claude, not confirmed |
| Living plant removed | The app asks first. Its seeds do not come back. | 17 | Claude, not confirmed |
| Dead plant | One cut at the soil clears the pot. Its seeds do not come back. | 11 | Idriss |
| A grown plant | Stays grown for as long as it is watered. | rule only, no screen | Claude, not confirmed |
| Tall plants | They reach the front of the shelf above and stop there. | 5 | Idriss |

## Settings, time away and access

| Case | What happens | Board section | Decided by |
|---|---|---|---|
| Waters itself | The pill waters the garden. The can leaves the tray. | 4 | Idriss |
| Garden hidden | No card and three tabs. The garden is frozen: nothing grows, dries or dies. | 4 | Claude, not confirmed |
| Garden turned back on | As it was left, with the seeds earned meanwhile. | 18 | Claude, not confirmed |
| No Pillie Plus (trial over, subscription lapsed, or the app locked) | The garden is a Pillie Plus feature. Without Plus it freezes: nothing grows, dries or dies, and it carries on from the same place when Plus is back. If the person can still open the app, the Garden tab stays and shows the frozen wall with a button to get Plus, and Home shows nothing of the garden. | not drawn | Idriss made the garden a Plus feature (Dec 8). The rest is Claude, not confirmed |
| VoiceOver | Each pot is one element with its actions. Water all is a button, so nothing needs a drag. | 18 | Claude, not confirmed |
| Reduce Motion | Plants hold still, rain cross-fades, and stepping closer is a fade. | 7 | Claude, not confirmed |
| Larger text | Tray labels and the hint wrap to two lines. Not drawn yet. | not drawn yet | Not drawn yet |
| New phone or reinstall | The garden lives on the phone and travels in a phone backup. A fresh install starts over. | rule only, no screen | How the app already works |
| Clock changes and travel | The garden uses the app's own day. A day pays one seed and one can. | rule only, no screen | How the app already works |
| Dark mode | Pillie is light only today, so the garden is too. | rule only, no screen | How the app already works |
| Notifications | The garden sends none. The pill reminder is the only one. | rule only, no screen | Claude, not confirmed |
