# Castle raid inspired PvP game (WT: Oil and Iron)

- possibly robot themed to allow for logical troop “generation” and allow oil from lumbar collection to power troops
- Maybe plumbing possible by creating a input from the lake and automatically creating an underground path back to the base
- Two materials required for optimal soldier generation output, one liquid and one solid. One solid material will suffice but be less temporally efficient leading to an implicit penalty
- Metal deposits line the center area attainable by both players with random distribution with a quarter each favoring one side and half in the middle
- Deposits must be mined and brought back to base to be collected
- Metal can then be converted into bodies and oil can be refined into fuel via machines possibly able to be destroyed which is necessary for troop generation
- From the table, the forge queue takes worker and soldier orders. The forge pulls metal, and fuel when the still has made some, once the bank holds enough. A side can have 10 orders waiting. Fuel counts when a unit starts, so a unit started on metal alone takes the longer time
- Workers haul metal on their own. Unordered soldiers hold and shoot a near enemy. From the table, click a soldier, then click ground to move or an enemy to attack
- Hop, leave, or death leaves carried metal and oil on the table. Either side may take a pickup. A worker takes dropped metal. Oil still needs a possessed soldier
- A mortar shot spends 1 metal from the bank
- The player ranks which unfinished plan workers haul to first. The default is bridge, then pipe, then mortar, then trench. A forge button moves that plan to the front
- Players observe the battlefield from a macro lens on opposing sides of a rectangle tabletop, looking through a glass casing over the top, with their base on the left and the opponents base on the right or vice versa via a first person constrained camera view
- Players are visible to each other via a floating head which points towards where their mouse is currently on the battlefield or where their camera is centered allowing for the opponent to observe their focus point
- Players can choose to hop into the fray by targeting a soldier and possessing them, indicated by a colored glow around the currently possessed soldier visible to the opponent. The player's head stays visible and locked on the soldier they are possessing
- Possessing plays a short camera flight from the player's view into the soldier's eyes, and a hop flies the same way. The soldier obeys only once the flight lands. The player can cancel during it, and a soldier that dies during it costs no respawn penalty
- While in the soldier first person view they have precise control over their actions and directive and are constrained by the soldier class definition
- While in the soldier first person view they can possess other soldiers by targeting them and pressing a special key to hop into their body instead, transferring the glow indicator with them. A hop leaves the new soldier facing the way it already was
- Leaving a soldier requires hopping while facing your own head, the player watching from the seat. Esc and a Leave button do not leave a soldier you already control
- Leaving plays the camera flight back from the soldier's eyes to the player's seat
- If the soldier they are possessing is killed while they are controlling them they receive a respawn penalty of a specific amount of seconds in which they are unable to perform any action and simply observe the battlefield in a Spector state
- dynamic weather conditions contained within the glass casing over the rectangle tabletop battlefield
- Destroying the opponent robots heart is the goal which will kill the opposing player. The heart is a cyber heart floating in a glass box with cables connecting to the player. The glass is a shield. Guns and shells damage the glass first. The heart can be attacked only after the glass is broken. Once the glass is shattered the heart slowly loses health on its own
- Soldiers carry a gun that fires where the player is aiming
- Soldier generation/machine zone with anti air iron dome systems for stopping aerial attacks on your heart
- Oil river in the middle. Units cannot cross it except over a bridge, which is planned from the table. Workers carry metal to finish it. A possessed soldier can deliver metal to it as well
- A surface pipe is planned from the table on your river bank. Workers carry metal to finish it. A finished pipe moves oil to the bank. Shots and shells damage it, a damaged pipe stops, and a worker can patch it. Enough damage takes it down
- Clear weather leaves the table open. Rain brings drifting clouds under the glass, and fog sinks to the ground. An enemy soldier is hidden from the table when a cloud or a building stands between the camera and that soldier. Your own soldiers stay marked
- Leaving a soldier needs a clear line from that soldier to your own head. Fog keeps that line shut. A hop with no clear line says so
- Six neutral buildings stand on the table, mirrored, and stay up until a shell hits near them. Each has a door units can walk through and viewports in the walls. Walls stop walking, shots, and sight. The door and viewports do not
- Eight trees stand mirrored on the table. Soldiers walk around them, shots stop on them, and sight does not pass through them
- Each deposit holds a lot more metal. A deposit farther from base holds more.
- Low trenches stand mirrored on the table. They hide a soldier from other soldiers more than from the table. A trench is planned from the table on your bank. Workers carry metal to finish it. A plan has no collision or sight block until it is built. Finished trenches stay, so a side can build more than one. Nothing destroys a trench, so none can be planned close to a bridge, and no bridge close to a trench
- A humvee is ordered from the forge and costs 3 metal. Any nearby soldier of that side, including an unordered one, can drive it from table orders. It has one seat, no gun, and 12 hp. Enemy shots and shells damage it, and at zero hp it is gone and the driver steps out alive. A soldier in it cannot be possessed or crew a mortar. It spends no fuel while driving. It moves at twice soldier speed and crosses the oil only over a built bridge
- A mortar is planned from the table on your bank. Workers carry metal to finish it. A soldier assigned to it must stand near it before it fires. After it is built, M or the Mortar button shows a reticle that follows the pointer. A click on enemy territory locks that aim. The mortar holds fire until that point is set, and M starts the aim again. A click that locks the aim does not order a selected soldier. A crewed mortar with 1 bank metal fires on its own every 8 seconds. The shell lands at a random point inside 10 meters of the reticle. The player cannot fire it by hand. A dome with ammo can shoot the shell down, and a hit can knock down buildings and trees. It also hurts enemy workers and humvees. Trenches stay.

## Constraints

- This project must use Godot.
- This project must leverage Sculta for all 3d modeling.
- This project must leverage Cheetah from Purrnet.
- This project will only produce unstyled graphical primitives focusing on demonstrating gameplay and mechanical/technical polish before we consider focusing on graphical improvement.
- This project must aggressively leverage the ponytail and caveman skills during development.
- This project must favor composability over inheritance.
- This project must create debug tooling to assist with human debugging passes.
- This project must make minimal assumptions and surface for user input for all pertinant decisions.
- Concerning economy, adhere as much as is possible and relevant to Austrian economics.
