# Castle raid inspired PvP game (WT: Oil and Iron)

- possibly robot themed to allow for logical troop “generation” and allow oil from lumbar collection to power troops
- Maybe plumbing possible by creating a input from the lake and automatically creating an underground path back to the base
- Two materials required for optimal soldier generation output, one liquid and one solid. One solid material will suffice but be less temporally efficient leading to an implicit penalty
- Metal deposits line the center area attainable by both players with random distribution with a quarter each favoring one side and half in the middle
- Deposits must be mined and brought back to base to be collected
- Metal can then be converted into bodies and oil can be refined into fuel via machines possibly able to be destroyed which is necessary for troop generation
- Players observe the battlefield from a macro lens on opposing sides of a rectangle tabletop, looking through a glass casing over the top, with their base on the left and the opponents base on the right or vice versa via a first person constrained camera view
- Players are visible to each other via a floating head which points towards where their mouse is currently on the battlefield or where their camera is centered allowing for the opponent to observe their focus point
- Players can choose to hop into the fray by targeting a soldier and possessing them, indicated by a colored glow around the currently possessed soldier visible to the opponent. This will be evident when it happens because the head of the player overlooking the battleground will zoom into the possessed soldier disappearing until they return to the macro view
- While in the soldier first person view they have precise control over their actions and directive and are constrained by the soldier class definition
- While in the soldier first person view they can possess other soldiers by targeting them and pressing a special key to hop into their body instead, transferring the glow indicator with them
- If the soldier they are possessing is killed while they are controlling them they receive a respawn penalty of a specific amount of seconds in which they are unable to perform any action and simply observe the battlefield in a Spector state
- dynamic weather conditions contained within the glass casing over the rectangle tabletop battlefield
- Destroying the opponent robots heart is the goal which will kill the opposing player. The heart is a cyber heart floating in a glass box with cables connecting to the player
- Bow that fires upwards with a late engaging precision missile
- Soldier generation/machine zone with anti air iron dome systems for stopping aerial attacks on your heart
- Oil river in the middle

## Constraints

- This project must use Godot.
- This project must leverage Sculta for all 3d modeling.
- This project must leverage Cheetah from Purrnet.
- This project will only produce unstyled graphical primitives focusing on demonstrating gameplay and mechanical/technical polish before we consider focusing on graphical improvement.
- This project must aggressively leverage the ponytail and caveman skills during development.
- This project must favor composability over inheritance.
- This project must create debug tooling to assist with human debugging passes.
- This project must make minimal assumptions and surface for user input for all pertinant decisions.
