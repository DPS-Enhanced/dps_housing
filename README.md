# dps_housing

Houses, apartments and MLO homes for the Del Perro Sands server, made and sold in the world, at
the front door.

For Qbox servers on FiveM for GTAV Enhanced.

## Credit

This is our port of [ps-housing](https://github.com/Project-Sloth/ps-housing) by Project Sloth
(Xirvin, BackSH00TER, Byte Labs Project and the Project Sloth team). Their property code is the
base of this resource: furniture, stashes, wardrobes, keys, the doorbell, raids, garages and
apartments. It is licensed
[CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/), as this resource is: free,
with credit, never sold.

## What it does

- **Homes in shells, apartments, and MLO homes.** Furniture, a stash, a wardrobe, keys shared
  with other players, a doorbell, police raids, a garage. All from ps-housing.
- **Every shell the server streams, in one list.** The shell list comes from
  [dps_studio](https://github.com/DPS-Enhanced/dps_studio). Each shell has a name, a type
  (Trailer, Cabin, Small house, Family house, Mansion, Apartment, Loft, Motel, Garage, Warehouse,
  Office, Store, Illegal), furnished or empty, and its floor space and floors.
- **An ad for every shell, like on a real estate site.** 286 shells have a plain name, bedrooms,
  bathrooms, square feet, floors, furnished or not, and a few selling lines, with nothing about where
  the place is. The ad shows in the shell list, on the info card, at the door before buying or renting,
  and on the sale sign. It is filled in as the description of a new place, and the agent may change it.
- **Make a property at its front door.** Staff, or a real estate agent on duty, stand at the door
  and pick the shell, the deal (for sale, for rent, or both), the prices, and a garage spot.
- **Make a home in a real building.** For a house on the map with a real inside (an MLO), they
  mark its doors and walk its outline. The doors lock. The agency can open them to show the home
  until it is sold. After that only the owner and their key holders can.
- **The bank holds every home nobody owns** until someone buys or rents it.
- **Rent.** A home listed for rent is rented at its front door, alone or through an agent. Rent
  falls due every 10 hours the tenant is in the city. Three notices, then eviction. See "Rent".
- **Buy at the door.** Anyone can buy alone at the door, or buy through an agent for less.
- **Property lines.** An agent draws the lines of a property from above before the home is made. The
  front door, garage and yard are inside them, and no property can cross another.
- **The house builder.** Staff and agents answer five questions and get a house with rooms, halls and
  closets in a plain box shell (`k4_box_*`). Then they change it in seven steps: rooms, doors and
  windows, upstairs, ceilings, looks. See "The house builder". The server checks every save. What was built is
  kept apart from the furniture, so an eviction leaves the walls standing. Up to 600 pieces a home.
- **Gardens.** The land inside the lines is the garden of a shell home. The owner places furniture
  there, outside.
- **Apartments.** An agent gives a resident standing near them an apartment in one of the
  apartment buildings.
- **Homes on the map.** Anyone can turn on a marker at every home for sale or rent. Staff and
  agents can also mark the homes someone owns.
- **Every sale is in the record.** Listings, sales, keys, furniture and raids are written to the
  `dps_core` record, searched in game with `/dpslogs`.
- **One screen, one command.** `/realestate` opens the real estate screen: the homes, a new home, the
  shells. It is drawn from the parts of the DPS look: one tall panel, detail cards, a form, key
  hints. The fonts ship inside this resource.

## What it looks like

Preview pictures: the real screen drawn in a browser with sample data, on a plain background.
In game the world shows behind it.

| The parts | One home, for an agent |
|---|---|
| ![The parts of the housing screen](docs/housing-parts.png) | ![One home open with its actions and facts](docs/housing-all.png) |

| The shell list | The form for a new home |
|---|---|
| ![The shell list with the info card](docs/housing-shells.png) | ![The form for a new home](docs/housing-form.png) |

| Keys |
|---|
| ![The keys of a home](docs/housing-keys.png) |

## Prices

The seller, the bank or a player, always gets the price that was set.

| How it is bought | The buyer pays | Where the extra goes |
|---|---|---|
| Alone, at the door (and online, when that is built) | The price + 40% | The bank |
| Through a real estate agent | The price + the agent's cut | The cut is 20% of the price, at most $50,000. 70% of it goes to the agent and 30% to the agency's account in the bank. |

A $100,000 home costs $140,000 alone, or $120,000 through an agent. Of that $20,000 cut the agent
earns $14,000 and the agency $6,000.

The agency is the agent's own real estate job. Its part is paid with `dps_core`'s `AccountAdd`, so
the manager sees it in the job's account at the bank. If that account cannot be paid, the agent
gets the whole cut, so no money is lost. Staff who broker a sale without the job keep the whole cut.

## Rent

A home listed for rent, or for sale and rent, can be rented while the bank holds it.

| Step | What happens |
|---|---|
| Moving in | At the front door: Rent Property, or an agent's Broker Lease. The tenant pays the first rent from the bank. |
| The rent clock | Counts only the minutes the tenant is in the city. Every 10 hours of that, the next rent is owed. |
| Paying | From the bank by itself (the default), or by hand on `/realestate`. The tenant can switch. |
| A missed rent | If the last rent is still owed when the next falls due, the tenant gets a notice. |
| Eviction | After three notices, the next missed rent evicts the tenant. |
| After eviction | Furniture and storage are kept for 7 real days. Paying what is owed on `/realestate` moves the tenant back in. After 7 days the home is emptied and listed again. |
| Moving out | On `/realestate`, once nothing is owed. The home is emptied and listed again. |

- **Where the rent goes.** To the city's account, through `dps_core`. With an agent, half of the
  first rent is the agent's cut, shared with the agency the same way as a sale's cut.
- **A tenant lives in the home like an owner:** doors, keys for friends, furniture, storage and the
  garage. In the data the tenant is the home's owner, and a row in `dps_housing_rent` marks it as
  a tenancy. A rented home cannot be sold.
- **Renting a second home** is refused while rent is owed on another.
- A home for sale and rent comes off sale while it is rented, and goes back on sale after.
- The numbers are in `Config.Rent` in `shared/config.lua`.
- **The lease** is a paper in the tenant's Files app on the phone, in a folder named Housing. It is
  an official city lease with a number, a city letterhead and a seal. The text is locked, the tenant cannot delete it, and they
  sign it with their phone signature. It needs `sd-phone`. Without the phone there is no paper and
  rent still works.
- The letterhead and seal are the pictures in `html/lease/`. They are served from this script, and
  nothing loads from outside. Their lettering is the Cinzel font, under the SIL Open Font Licence:
  see `html/lease/OFL.txt`.
- Not built yet: long leases at a lower price.

## Owners selling and renting out their homes

An owner puts their own home on the market through a real estate agent.

1. The owner and an agent on duty meet at the home's front door.
2. The agent picks **List for Owner** on the door and sets the deal: for sale, for rent, or both.
3. The owner is asked on their screen. Nothing is listed without their yes.
4. The owner takes it off the market again on `/realestate`.

- **A sale** pays the owner the price. The owner need not be in the city. The buyer pays the price and the fee, as for any home. The
  home is sold empty. The seller's furniture goes in their boxes and what was in the storage is kept, both
  until they buy or rent their next home. There they place a storage unit, look at it and pick **Things
  from your old home**. A seller who was away is told when they are back. The keys the seller gave out
  stop working.
- **With the furniture.** The agent ticks **Sell with the furniture** and the owner agrees. The buyer sees how many pieces
  come with it, at the door, on `/realestate` and in the contract, and gets all of them where they stand. Nobody can take a
  piece out while the home is for sale like that. What is in the storage is still the seller's. So a designer can buy a
  home, furnish it and sell it finished.
- **Rent** is paid to the owner's bank, in the city or away. The agency keeps a share of each rent
  for managing it: `Config.Rent.agencyShare`, 10% as shipped.
- **While a tenant lives there** the owner cannot go in, and the keys the owner gave out stop
  working. The tenant uses the furniture and storage that are there.
- **When the tenant leaves or the hold time ends** the home goes back to the owner as it stands.
  Anything the tenant left is the owner's. The home is for rent again until the owner takes it off.
- A let home cannot be sold until the tenant is gone.
- **A tenant who never comes back.** Rent only falls due while the tenant is in the city. So when
  the tenant has been away for 14 real days (`Config.Rent.absentDays`), the owner can pick **End
  the tenancy** on `/realestate`. The home comes back as it stands.

## The agent record

Every listing an agent makes, and every sale and lease an agent closes, is kept with what the agent
and the agency earned from it.

- An agent opens `/realestate` and picks **My record**: their totals, what they earned, and their
  last 15 deals.
- A boss of the agency (the grade that may delete homes, `Config.RealtorGrades.delete`) also sees
  each agent's totals and what the agency earned from them. Staff see every agent.
- The record is kept by citizen ID in the table `dps_housing_agent_record`.
- It starts from this version. Deals made before it are not in it.

## Sale signs

An agent on duty stands a sale sign anywhere near a home that is on the market.

- On `/realestate`, open the home and pick **Place a sale sign**. Choose the kind, walk to the
  spot, face the way the sign should face, and press E.
- Anyone can look at a sign and pick **Read the Sign**. It shows the price or the rent and marks
  the front door on their map.
- An agent on duty takes a sign down at the sign: **Take the Sign Down**.
- A sign comes down by itself when the home is sold, rented or taken off the market.
- The game's own map has 165 for-sale signs at houses. One on a home's property, or within 10 feet
  of its lines, is hidden while that home is off the market. It is back when the home is for sale or
  rent again. If a property has several homes, it stays while any of them is on the market. For a
  home with no lines, it is the signs within 50 feet of the front door. The list is in
  `shared/map_signs.lua`.
- A home has 3 signs at most, within about 490 feet of its front door. Both numbers (the distance in
  metres, as the game counts), and the signs to choose from, are in `Config.SaleSigns`. The signs are the game's own for-sale props.

## Papers

Official city papers go to the phone's Files app, in a folder named Housing. Each has a number, the
city letterhead and the city seal. The text is locked, and the holder signs with the phone signature.

| Paper | Who gets it | When |
|---|---|---|
| Lease | The tenant | On renting. It cannot be deleted. |
| Contract of Sale | The buyer, and an owner who sells | On a sale. |
| Deed of Title | The buyer | On a sale. |

They need `sd-phone`. Without the phone there are no papers, and sales and rent still work.

## Real estate agencies

Any job with `type = 'realestate'` is a real estate agency. The DPS job list,
[dps_jobs](https://github.com/DPS-Enhanced/dps_jobs), has one: `realestate`. Add a second job of
that type there and the city has two agencies.

An agent must be on duty to make properties, broker a sale, show a home, or read who owns one.
Every check asks the same thing: is the job's type `realestate`, and is the player on duty. There
is no list of job names in the config.

Staff are players with the ACE `dps.entityselector`. They need no job.

## Install

Needs `ox_lib`, `ox_target`, `ox_inventory`, `ox_doorlock`, `oxmysql`, `qbx_core`, `fivem-freecam`, and
[dps_core](https://github.com/DPS-Enhanced/dps_core) for the record. For the full shell list it
needs [dps_studio](https://github.com/DPS-Enhanced/dps_studio).

Four of those names are answered by DPS resources:
[DPS Inventory](https://github.com/DPS-Enhanced/dps_inventory) is `ox_inventory` (its folder keeps
that name), [dps_lib](https://github.com/DPS-Enhanced/dps_lib) answers to `ox_lib`,
[dps_target](https://github.com/DPS-Enhanced/dps_target) answers to `ox_target`, and
[dps_doorlock](https://github.com/DPS-Enhanced/dps_doorlock) answers to `ox_doorlock`.

1. Import `README - INSTALL INSTRUCTIONS/QBOX/properties.sql` once.
2. Put this folder in `resources` and start it after the resources above:

```
ensure fivem-freecam
ensure dps_studio
ensure dps_housing
```

3. Start the server. These tables are made by the resource itself on first start:
   `dps_housing_shells`, `dps_housing_shell_dims`, `dps_housing_shell_facts`, `dps_housing_deals`,
   `dps_housing_rent`, `dps_housing_signs`, `dps_housing_agent_record`, `dps_housing_cameras`,
   `dps_housing_lots`, `dps_housing_lot_homes`, `dps_housing_plans`,
   `dps_housing_designs`.
4. Look for this line in the console:

```
[dps_housing] 0 shells set up in game
```

The number grows as staff and agents set up shells under Prepare a shell on the housing screen.

## How to use it in game

| Command or option | Who | What it does |
|---|---|---|
| `/realestate` | Anyone | The housing screen. Everyone gets My places and For sale or rent, and can set a waypoint to a home. |
| `/realestate`, My places | Anyone | The homes you own, rent or hold a key to. A tenant pays rent here, switches between paying by hand and from the bank, and moves out. Open one for its keys (owner: give a key to someone standing near you, or take one back), its furniture (when you stand inside) and its door camera. |
| `/realestate`, Market on the map | Anyone | Turns the map markers for homes for sale or rent on or off. Your choice is kept between visits. |
| `/realestate`, Owned homes on the map | Staff, or real estate on duty | Turns the map markers for homes someone owns or rents on or off. |
| `/realestate`, All properties | Staff, or real estate on duty | Every home. Open one to put it up for sale or take it off, change its price, description or shell, set its front door, draw or change its property lines, add or remove its garage, or delete it. Only staff change the lines of a home someone lives in. |
| `/realestate`, Apartments | Staff, or real estate from grade 1 | Pick an apartment building, then a resident standing within 16 feet of you. They get an apartment there. One they have elsewhere moves. |
| `/realestate`, Make a place | Staff, or real estate on duty | Two questions: what is it (a home, a garage or a business; apartment building is not built yet), then the land: draw the property lines, or add to the property you stand on. Then how its inside is made, and only the steps that case needs, numbered at the top. |
| Make a place, Shell | Staff, or real estate on duty | Pick a shell (a home shows home shells, a business shows the rest, but no garage shells), then the street, deal, prices, description and garage. Then, in the world, set the front door with the entrance box (see below). For the garage, stand where cars come out, face the road and press E. You are then taken inside to set the entrance: you start at the shell's front door, walk to where people should come in, face into the room and press E. Press E at once to keep the shell's own door. |
| Make a place, Game interior | Staff, or real estate on duty | 218 closed rooms of the game itself, and rooms in our maps such as the Little Italy Loft. Each is used once: the list says Free or Taken. Left and right change the kind, typing searches. Go look walks you round inside and brings you back. Then fill in the street, deal, prices and description, set the front door on the street, and the entrance inside. No property lines or yard. |
| Other doors | Staff, or real estate on duty | On a place in a game interior: up to 6 more doors. A door has its own spot on the street and inside. A garage is driven into, with everybody in the car, and can lead to another interior (a nightclub and its garage), which is then Taken too. From that garage you can go inside on foot, and back from the front door inside. |
| Make a place, Building on the map | Staff, or real estate on duty | For a house on the map with a real inside (an MLO). Fill in the street, deal, prices, description, floors and garage. Then, in the world: look at each closed door and press E, front door first (G adds the other half of a double door). Walk to each corner of the building and press E. Enter ends each step, Backspace undoes one. |
| `/realestate`, Prepare a shell | Staff, or real estate on duty | Set up a shell before it is first used: you stand inside it, walk to the front door, face into the room and press E, then check its name, type and description. Picking a shell with no door under Make a place asks for this on the spot. |
| Make a place, Garage | Staff | A garage on its own, kept by JG Advanced Garages. Step 1, once for each garage shell: "Set up an inside" lists the 16 garage shells, Enter takes you into one. There, open the garage admin, Interiors, Create interior: set the entry point, the car spots and the exits. Step 2: stand where the garage goes, "Make the garage" opens the garage admin. Under Garages, make a private garage, pick its inside and put it up for sale. |
| `/garagepark 1` to `16` | Staff | Takes you into that garage shell of the garage park. `/garagepark` alone takes you back. |
| `/materials` | Staff | Stands all 102 wall and floor materials up in front of you, as two rows of walls with floors between them. The name of the nearest one shows. Needs flat, open ground about 215 feet long. Again takes it away. Only you see it. |
| `/design`, or Design on the wheel, inside a home | The buyer of the home, staff, or real estate on duty | Click a thing in the room and change its look. Only in a home made with the house builder. |
| `/build`, or Build on the wheel, inside a home | Staff, or real estate on duty | Opens the floor plan of a home in a plain box shell. The home changes round you as you draw. The last step saves it for good, Tab puts the plan away so you can walk round, `/build` brings it back. |
| `/build`, `/build 2`, `/build 3` anywhere else | Staff | The same, in a practice box. It opens on the houses you made there before, and every house saves itself after each change. New house starts another one. Esc brings you back. |
| Buy Property (at the door) | Anyone | Buy alone, for the price + 40%. |
| Rent Property (at the door) | Anyone | Rent a home that is listed for rent. You pay the first rent. |
| List for Owner (at the door) | Real estate on duty | Put an owner's own home on the market. The owner stands with you and is asked. |
| Broker Lease (at the door) | Real estate on duty | Pick the tenant standing at the door. They are asked, and pay the first rent. You earn a cut of it. |
| Broker Sale (at the door) | Real estate on duty | Pick the buyer standing at the door. They are asked, and pay the price + your cut. |
| Showcase Property (at the door) | Real estate on duty | Go inside to show the home. |
| Property Info (at the door) | Real estate on duty | The owner's name, the street, the price and the shell. No other player is told who owns a home. |

On the screen: up and down to move, Enter to choose, Esc to go back one step. In a list with a
search box, type to search (a street, a shell name, a type, "small", "2 floors", "furnished").
In the shell list, left and right change the type.

**Who may change a home.** The server checks every change against the agent's job grade:
`Config.RealtorGrades` (list and sell from grade 0, change a home from 1, delete from 2). Staff
may do all of it. A home someone owns can be deleted by staff only.

**The info card.** Beside the list, a card shows what is known about the shell in focus: use,
type, bedrooms, bathrooms, floor space, floors, furniture, style, tier, front door and model, then the ad.
Floor space is the floor people can walk on, all floors together, worked out from the walk check in
`dps_studio`. What is typed in under Prepare a shell (name, description, rooms, bedrooms, bathrooms)
comes before the ad.

**The pictures.** Beside the info card, and on the game interiors, the pictures `dps_studio` took: outside
and inside large, the other rooms and the view from above small. A shell or a game interior has no outside
of its own, so the outside is the street door of the place made with it. They show in the shell list, the
interior list, the form of a new place and the list of places. Not yet seen in game.

**The look inside.** While the shell list is open, the game shows the inside of the shell in focus:
from its front door if the door is set, from inside the room if not. Drag the mouse on the game
side to look around.

**The entrance box.** Look at the front door and a see-through box stands on it. It is the place
people point at to view, buy, rent or enter.

| Key | What it does |
| --- | --- |
| E | Hold the box where it is. Press again to move it |
| Mouse wheel | Wider or narrower |
| Shift + mouse wheel | Taller or lower |
| Q, C | Turn it |
| Enter | Save. Stand where people should come out first |
| Backspace | Leave it |

The box and the place you stand must be inside the property lines, within 13 feet of each other. A
red box says why it cannot go there. People come out where you stood, with their back to the door. To
change it later, open the home on `/realestate` and pick **Set the front door**. The doors of a real
building are its own, so it has no box.

**The entrance inside.** Each new home keeps its own entrance, so two homes in the same shell can
have different ones. It is also where you leave from. Moving the front door outside does not change
it. Changing the shell does: the home then uses the new shell's front door. Homes made before
2.9.0 use their shell's front door.

**When a listing is refused.** The agent is told why, and the server log keeps the reason with the
street, shell and prices: look for "listing refused". A sale price is $100,000,000 at most, a rent
$10,000,000.

**The starter shells.** The 16 K4MB1 starter shells show in the shell list as ready: their front
doors come from `shared/config.lua`. The shell files are not in this resource. They come from
the `K4MB1-StarterShells` pack, which must be running.

**The home's garage.** With JG Advanced Garages running, a home with a garage spot gets a
garage of its own there, named `House <id>`. At the garage spot the owner presses
E on foot to open it, or E in a car to park it. No staff step. The spot is anywhere inside the
property lines, or on the second piece of land.

**The inside of a garage.** `/realestate`, the home, "Garage inside". In a car E parks it on a spot inside, on foot E walks in.
E at your own car drives it out. The spots of each garage are in `shared/garage_insides.lua`, and the test is
`lua5.4 tests/garages.lua`. JG Advanced Garages still saves the cars; `dps_housing_garage_cars` only holds which spot each has.

**The property lines.** They are drawn first, before the home. The camera goes straight up over the
place, at noon with a clear sky for you alone.

| Key | Does |
|---|---|
| Click | Adds a corner. Near a neighbour's line it goes onto that line. |
| Drag a corner | Moves it |
| W A S D, or the arrows | Looks around |
| Wheel | Closer, or further away |
| Backspace | Takes the last corner away |
| G | Starts a second piece of land, for a garage away from the house |
| Enter | Saves, once the lines are good |
| Esc | Leaves. It asks first when there are corners. |

Properties near you show with their names. The server checks after each corner and says what is
wrong. Lines may touch a neighbour's but not cross them. A property has 40 corners at most in each
piece, and is about 1,640 feet across at most, both pieces together (`Config.LotMax` in
`shared/config.lua`, in metres). The front door, every other door and the outline of a real building are
inside the first piece. While you mark a door or a garage the lines show as a low wall.

If a listing is not finished, its lines are still there the next time you draw at that place, until
you leave the drawing with Esc or leave the game.

**Homes made before the lines.** They have none, and work as they did. Draw them on the home's page
with "Draw the property lines". Until then a garage cannot be added or moved. Apartments and
garages with no home have no lines.

**Several homes on one property.** Stand on it and pick "Add to this property". The yard is then
shared, and nobody can put furniture in it. When one home is left, the yard is its garden again.
When the last home is deleted, the property goes with it.

**The garden.** The first piece of land is the garden of a shell home. There the owner gets the
furniture menu, and what they place stays outside. A home in a real building has no garden yet:
furniture goes inside its outline only. Lines cannot change in a way that leaves furniture on the
wrong side of them: take it inside first.

**Seeing your lines.** An owner opens their home under My places and turns on "Show my property
lines": a low wall, seen only by them, until they turn it off or leave.

**Homes on the map.** The markers are made from the list the screen shows you, so the map never
shows more than the screen does. A player sees homes on the market. Staff and agents on duty
can also mark owned homes. The markers are brought up to date each time you open `/realestate`.

**Who gets in.** The owner and key holders walk in. A home that is for sale with no owner is
open to anyone: "View Property" at the door. At any other home a visitor rings the doorbell and
comes in only when someone inside lets them in. Nobody home: "No one answers."

**Slipping in.** When a guest is let in, the door stays open for `Config.DoorHeldOpen` seconds
(6). Anyone standing at the door in that time gets "Slip In". The people inside are not told.

**Furniture comes in boxes.** What you buy in a store waits in the boxes of the home you picked. Anyone with
a key can unpack them there. When you have no key to that home any more, your boxes come along to your next
one. Taking a piece out puts it back in the box of the one who bought it, or of the owner when that person is
gone. A storage unit and a wardrobe are free in every home.

**Inside a home.** The radial menu has "Furniture Menu" for the owner and key holders, and
"Manage Property" for the owner, to give and take back keys.

**Raids need a warrant.** With `Config.RaidNeedsWarrant` on and the sd-phone MDT running, police
can raid a home only when the MDT holds an active warrant on its owner or one of its key
holders. The raid is logged with the warrant number. A home nobody owns cannot be raided.
Without the MDT, raids work as before: job, duty, rank and the ram item.

**Door cameras.** The owner carries a `home_camera` item (`Config.DoorCameraItem`) to the front
door and picks "Fit Door Camera". The owner and key holders then get the home in the Home
Cameras app on the sd-phone: "Watch" opens the live view from the door, mouse to look around,
Backspace to close. The app marks a home when someone is ringing. Only a shell home can have
one: not a home in a building, not an apartment. The item needs adding to
your inventory's item list and to a shop:

```lua
['home_camera'] = { label = 'Home Camera', weight = 500, stack = true, close = true,
    description = 'A door camera. Fit it at the front door of a home you own.' },
```

## For other scripts

| Export | Side | What it gives |
|---|---|---|
| `GetProperties` | Server and client | Every property. |
| `GetApartments` | Server and client | The apartment buildings. |
| `registerProperty(propertyData, preventEnter, source)` | Server | Makes a property. Returns its id. |
| `getMainDoor(propertyId, doorIndex, isShell)` | Server | The door of a home: a shell's door spot, or a building's door from the door lock. |
| `getApartmentDoor(apartment)` | Server | The door of an apartment building from `Config.Apartments`. |
| `IsOwner(src, property_id)` | Server | True for the owner and for a key holder. |
| `GetProperty(property_id)` | Client | One property. |
| `GetApartment(apartment)` | Client | One apartment building. |
| `GetShells` | Client | `Config.Shells`. |
| `GetShellData(shellName)` | Client | One shell from `Config.Shells`. |
| `CreateTempShell(shellName, position, rotation, leaveCb)` | Client | Puts the player in a shell that is not a property. Returns the shell. |
| `DespawnTempShell(shellEntity)` | Client | Removes that shell. |

## The house builder

It builds the inside of a shell home. The shell is a plain empty box (`k4_box_*`), and what is drawn
is put up inside it as real walls. It does not change a building on the map.

The floor plan is on the left, the real room is behind it. Lengths show in feet while you draw.

**Your houses.** In the practice box every house saves itself, about two seconds after a change. The next time
`/build` opens on your list, newest first, with the chosen house drawn on the plan. Open goes on with it, New house
starts another, Delete asks first. A house belongs to your character, and nobody else sees it. 40 houses at
most. A real home is different: it is only saved when you press Save. The houses are in the table
`dps_housing_houses`, which makes itself.

**Two ways to work, always on screen.** Change the look: stand in the room and click a thing (see Design).
Move walls: the floor plan. F goes between them. After Draw my house, or Open, you stand in the
biggest room, ready to click.

Move walls goes in seven steps. Each one shows only its own tools and one line that says what to do. Next, or
Enter, goes on. A number key opens any step.

| Step | What you do there |
|---|---|
| 1 Start | Answer the questions: footprint, stories, bedrooms, bathrooms, open or closed kitchen. The plan shows the house, with a person and a car for scale. "Draw my house" puts it up. Or start empty |
| 2 Rooms | Room (drag a box: walls, floor and ceiling at once), wall, half wall, floor, erase |
| 3 Doors and windows | Doorway, window, plain wall (closes one up). With 10 ft walls you pick the style first: six windows, a square doorway or an arch, molding round it, and one of ten doors that swing |
| 4 Upstairs | Stairs, and a button that copies the outside walls, floors and ceilings up one floor |
| 5 Ceilings | Pick a look and click a room. With 10 ft walls there are also seven finished ceilings |
| 6 Looks | What walls and floors are made of |
| 7 Finish | Says what is missing (front door, ceilings, stairs), keeps the plan as a design, saves the home |

| Footprint | Shell, outside | Stories | Houses to start from |
|---|---|---|---|
| Small | 27 x 17 ft | 1 | Studio |
| Medium | 34 x 27 ft | 1 or 2 | 1 or 2 bedrooms |
| Large | 50 x 40 ft | 1 to 3 | 2 to 4 bedrooms |
| Extra large | 67 x 54 ft | 1 to 3 | 2 to 5 bedrooms |

A house of three stories starts empty. In a home the shell is fixed, so the first step only shows houses
that fit it. The houses are in `html/homes.js`.

There are two sets of pieces. A home uses one of them, because their sizes
differ. All the materials work on both. The houses of step 1 use the 10 ft set.

| Set | One square | Windows | Needs |
|---|---|---|---|
| 12 ft walls | About 7 ft | A hole in the wall | `dps_housing_props` |
| 10 ft walls | About 6.5 ft | A frame with a view behind it | `kq_shellbuilder_props` |

**Windows by day and night.** A shell stands under the street, so there is no real outside. Behind a
window of the 10 ft set is a picture of the sky, and it follows the game clock: dawn, day, sunset, dusk
and night. By day some light falls in through the four nearest windows. A window between two rooms has
no view, you look through it. T shows another time of day while you build. The pictures are in
`textures/`.

| Key | Does |
|---|---|
| 1 to 7 | Opens that step |
| Q, E | The tool before, the next tool |
| R | Turns the stairs before you place them |
| T | With 10 ft walls: the time in the windows. Game time, morning, noon, sunset, night |
| F | Change the look, and back to Move walls |
| V | Look from above, straight down into the rooms, with the roof off. You stand in it, for scale. V again goes back inside |
| W A S D, drag, wheel | Move, turn and lift the view. From above the wheel goes closer and further |
| Backspace | Takes back one change |
| Tab | Puts the plan away to walk round. `/build` brings it back |
| Enter | Goes to the next step. On the last one it saves, in a home |
| Esc | Leaves. It asks first when something is not saved |

**Looks.** Pick Walls or Floors, how much to change (one piece, a room, or the whole floor of the
home), and one of 102 materials. Any of them can go on a wall, a floor or a ceiling. A right click on the plan
copies the look that is there. New walls and floors get the look you picked last. A wall can look
different on each side. Room changes the side in that room. One piece and Whole floor change both sides.

**Design.** Change a home after it is built, from inside the room. Pick Design on the wheel, or type
`/design`. Click a thing and a small card shows what it can do. Every choice shows at once.

| Click | What you can change | How much of it |
|---|---|---|
| A wall | Its look | The whole wall from corner to corner (an accent wall), the room, or one piece |
| The floor, the ceiling | Its look | The room, or one piece |
| A window (10 ft walls) | One of six styles | This one, the room, or the whole house |
| A doorway (10 ft walls) | Square or arch, molding round it, one of ten doors or none | The same |

Drag looks round, W A S D moves. Hold C to see how it was. Backspace takes back one change. Enter saves.
Esc closes the card, then leaves. F goes to the floor plan and back, for staff and agents. Design works in
homes made with the house builder. An arch has no door.

**Designs.** Give what you drew a name and save it, from a home or from the practice box. Use it in any
box shell it fits. The list says when a shell is too small or has too few floors. Using one replaces
what is on the plan (Backspace brings that back), and the home still has to be saved. Each
home gets its own copy, so changing or deleting a design never changes a home. Staff can delete any
design, an agent only their own. 200 designs at most.

Staff and real estate agents on duty can build and design. The player who bought a home can use Design in
it. It is free, and the server refuses it when a wall, an opening, a floor or a staircase was moved. A
tenant cannot.

## Still to come

- The house builder: baseboards and crown molding, room styles, furniture and lights in Design, a price for
  owners, and building in an empty building on the map.
- Leases: a year or more, about 25% cheaper than rent. Leaving early pays out what is left.
- Agency offices, and ads for players selling their homes.
- On the housing screen: commercial spaces (shop shells).
- For a home in a building: moving or adding doors after it is made.
- The furniture screen redrawn in the DPS look.

## Recent changes

- **30 December 2026, 2.35.0.** An owner can sell a home with its furniture. Checked with `tests/sold.lua`. Not yet tried in game.
- **30 December 2026, 2.34.0.** A listed home sells while its owner is away. The owner is paid, and told when they are back.
  Their furniture goes in boxes and what was in the storage is kept, both for the next home they buy or rent. An owner who
  can not be paid stops the sale and the buyer gets the money back. Checked with `tests/sold.lua`. Not yet tried in game.
- **30 December 2026, 2.33.1.** An owner who is offline when their home sells is paid. It wrote to a column that does not exist, so they
  got nothing. Only the server can move an old apartment's stash. Not yet tried in game.
- **28 December 2026, 2.33.0.** Garages you drive into. A home that has a garage on the street can get an inside: `/realestate`,
  the home, "Garage inside". Three to choose from now: two small ones for 2 cars and the hall with the blue floor for 10. The
  owner drives up and presses E; the car is saved by JG Advanced Garages and stands on its own spot inside. Everybody inside
  sees the same cars on the same spots. E at your own car drives it out. A door leads into the house. Full is full: the car
  stays outside. A long truck takes two spots. When a home is sold, rented out or deleted, cars that are not the new holder's
  go to the Legion Square garage. People with a key can walk in; parking for friends and shared apartment garages come later.
  Dents are not kept, engine and body damage are. Not seen in game yet.
- **28 December 2026, 2.32.1.** The shell ads have an attitude now. The facts in them stay true. Not yet seen in game.
- **28 December 2026, 2.32.0.** Every shell has an ad: a plain name, bedrooms, bathrooms, square feet, floors, furnished or
  not, and a short text. Pack names are gone from what people read. The size is now the floor people can walk on; before it was
  the outer box, which was far too big. Typing searches the ads too. The name of a shell can be changed at any time, also when
  places use it. Not yet seen in game.
- **28 December 2026, 2.31.0.** One step back, everywhere in Make a place. Backspace in the world goes to the step before,
  and from the first one to the details on the screen. The name, prices, shell, lines, door and garage stay as they were. A new
  last step, Check, shows everything before the place is made: Enter on a line changes just that. A place that is not finished
  is offered again as "Go on with your place", until the game is closed. A finished place can get another name ("Change name").
  Not seen in game yet.
- **28 December 2026, 2.30.1.** The DPS HUD is away for the whole of `/realestate`: the screen, choosing a shell, and every step in
  the world until the home is listed. In the house builder it now stays away on a walk round too. Not seen in game yet.
- **28 December 2026, 2.30.0.** Game interiors are sorted by what they are for (Entertainment, Homes, Offices, Garages
  and workshops, Crime, Heist places and so on) and each says what is in it. Typing "arcade", "bar" or "lab" finds it.
  The words come from `dps_studio` 1.19.0. Not seen in game yet.
- **28 December 2026, 2.29.1.** Client export `RoomFloors(x, y, z)`: the measured floors of the rooms near a spot, for `dps_studio`.
- **28 December 2026, 2.29.0.** Homes in real buildings (MLOs) have pictures of the inside. When an admin makes one, the
  camera of `dps_studio` takes them right away, and the front door too. `/realestate` has "Take the pictures" and "Take
  my own pictures" for admins, on a building and on a game interior. Needs `dps_studio` 1.18.0. Not seen in game yet.
- **28 December 2026, 2.28.3.** The Union Depository vault has its floors and parts from the game's own collision: the
  boxes of its rooms are about 150 feet too high in the game files. The photo camera gets floor spots all over the
  Little Italy loft. Not seen in game yet.
- **28 December 2026, 2.28.2.** When the game does not notice that somebody is in a game room, it is told which room that
  is, so the room is drawn. Three rooms are off the list: Trevor's meth lab (a map replaces that building), and two
  apartments with nothing outside their windows (High-end Underground, Modern Tinsel Towers 1). Not seen in game yet.
- **28 December 2026, 2.28.1.** The photo camera of `dps_studio` gets the measured floors too.
- **28 December 2026, 2.28.0.** Nobody is dropped into the air. The floor of every game interior was measured in the
  game's own collision files (`shared/roomfloors.lua`), and people are put on a measured spot. When the room or its
  floor does not load, they go back to the door they came from with a message, never into the void. Five rooms with no
  floor we trust are off the list. Not seen in game yet.
- **28 December 2026, 2.27.0.** Game interiors are complete. The game keeps the walls, floors and furniture of
  many rooms switched off until asked; every room that has a choice now gets its fully upgraded version
  (`client/roomparts.lua`), the same for everybody. The screen stays dark until the room is loaded and sharp.
  Nineteen tunnels, shafts, corridors and bare rooms are off the list, kept for jobs and heists (`jobs = true` in
  `shared/gamerooms.lua`). Not seen in game yet.
- **28 December 2026, 2.26.0.** Furniture comes in boxes. The menu in the home no longer sells: it places what
  you own. A furniture store delivers to the home, the server decides everything, and a piece you take out
  goes back in its box. Not seen in game yet.
- **28 December 2026, 2.25.0.** Pictures of every place, from outside and inside, taken in `dps_studio`.
- **28 December 2026, 2.24.0.** Game interiors: all 242 closed rooms of the game can be a place, each once, with Go look,
  Free or Taken, more doors, and garages you drive into. Not seen in game yet.
- **27 December 2026, 2.23.0.** Interior on the map: a home in a real room of a building, with its front door on the
  street. First one: the Little Italy Loft. Not seen in game yet.
- **26 December 2026, 2.22.0.** The practice box remembers: every house saves itself, and `/build` opens on the
  houses you made. After Draw my house you stand in the room, ready to click. Two buttons are always on
  screen: Change the look, and Move walls. Not seen in game yet.
- **26 December 2026, 2.21.0.** 188 new pieces in the furniture menu, in four new groups: Second Hand, Boho
  Bathroom, Wall Art, and Garden and Picnic. Not seen in game yet.
- **26 December 2026, 2.20.0.** Design: click a wall, floor, ceiling, window or doorway in the real room and
  change it, also for the owner of a home. A wall can look different on each side. New: six window styles,
  arches, molding round a doorway, and doors that swing. Not seen in game yet.
- **26 December 2026, 2.19.0.** The house builder goes in seven steps and starts with five questions that
  draw a house. New: a Room tool, ceilings, room names, four footprints, and 600 pieces in place of 400.
  Plans saved before this still work. Not seen in game yet.
- **25 December 2026, 2.18.0.** The house builder: a second set of pieces with 10 ft walls, and windows
  that follow the game clock. Not seen in game yet.
- **25 December 2026, 2.17.1.** The house builder's floor was hidden under the shell's own floor. It is
  about 4 inches higher now. Not seen in game yet.
- **25 December 2026, 2.17.0.** Designs: save what you drew under a name and use it in other homes. Seen
  in game and works, from the practice box.
- **25 December 2026, 2.16.0.** The house builder: looks for walls and floors, a view from above, and
  lengths while drawing. Seen in game and works. Sizes on every screen are in feet. The DPS HUD goes
  away while property lines are drawn too.
- **25 December 2026, 2.15.1.** The DPS HUD goes away while the house builder is open.
- **25 December 2026, 2.15.0.** `/build`: draw walls, doorways, windows, half walls, floors and stairs on
  a floor plan, in a home or in a practice box. Drawing was seen in game and works. Saving in a home was
  not tried yet: no home is in a box shell.
  The sample home that measured the speed is gone, its work is done.
- **25 December 2026, 2.13.0 to 2.14.0.** A sample home to measure with, one floor and two. Both were
  walked through in game and work. On the test PC: 163 fps in the empty shell, 162 with 114 walls and
  floors, 152 with 377 props on top. Two floors, 227 pieces: 157 fps. The game cannot find the floor of
  a box shell by looking down at it, so the builder works from the shell's measured size.
- **25 December 2026, 2.12.1.** `/materials` waits for the first download of the materials (14 MB) and
  says so. Before, it gave up after 10 seconds.
- **25 December 2026, 2.12.0.** Materials for walls and floors, the first part of the house builder:
  102 of them in 10 groups, listed in `shared/materials.lua`. The pieces and the pictures are not in this repository. They come from the Quasar shell creator and MLO creator, which
  you must own: the `qs_hsc_custom_*` pieces with `qs_hsc_customs.ytd`, and `qs_mlo_textures.ytd`.
  Without them the rest of the script works as before.
- **25 December 2026, 2.11.1.** People come out straight away from the door, also when the agent stood
  right in the doorway while saving the box.
- **25 December 2026, 2.11.0.** The entrance box. The agent puts a see-through box on the front door,
  and that box is where people point to use it. They come out where the agent stood, with their back
  to the door. A home already made keeps the 2.10.1 spot until its front door is set again. The for-sale
  signs built into the game's own map are hidden at a home of ours that is off the market.
- **25 December 2026, 2.10.1.** The spot you point at to use a shell home's front door is bigger: 2.5
  metres in front of where the door was marked and 1 metre to each side, before it was 1 metre and
  half a metre. Homes already made have it too.
- **25 December 2026, 2.10.0.** Property lines. An agent draws the property from above before the
  home is made, and no property can cross another. The front door, garage and yard are inside the
  lines, so the 300 metre limits are gone, and so is walking the corners of a garden. A property can
  have a second piece of land for a garage, and several homes. An owner can see their own lines.
  New files `shared/lots.lua`, `server/lots.lua`, `client/lots.lua`, `html/lots.js` and
  `html/lots.css`, new tables `dps_housing_lots` and `dps_housing_lot_homes`.
- **25 December 2026, 2.9.2.** Big properties. Garden and outline corners can be up to 300 metres
  from the front door, before it was 80, and the distance shows while you walk them. Furniture
  outside, and in a real building, now loads over the whole plot, before it was within 40 metres of
  one spot. A new garden on a slope counts from its lowest to its highest corner. Garden furniture is
  taken away when you leave, before it stayed and was made a second time when you came back.
- **25 December 2026, 2.9.1.** A garage can be up to 300 metres from the front door, before it was
  100. The distance shows while you mark it, and a spot too far away cannot be marked. For a home in
  a real building, the doors and outline are now measured from the front door, so a far garage no
  longer refuses the listing.
- **25 December 2026, 2.9.0.** Making a home always takes you inside to set its entrance, and each
  home keeps its own. Before, a shell that had a front door skipped this. Two fixes. Saved homes
  now load after the shells set up in game, and a home that cannot load is named in the log and
  left out: before, one such home stopped the whole list, so no saved home worked. And marking a
  garage or garden more than 15 metres from the door no longer refuses the listing. Refused
  listings go in the server log with the reason.
- **25 December 2026, 2.8.4.** The 16 starter shell files are no longer inside this resource.
  They were a second copy of the `K4MB1-StarterShells` pack under the same names, and two
  different files with one name can crash the game. Run that pack for the starter shells.
- **21 December 2026, 2.8.2.** The apartment buildings no longer put a blip on the map. The door
  and its target are unchanged. A home you own still has its own blip.
- **20 December 2026, 2.8.1.** Two fixes. `/migratehouses`, a tool left from ps-housing that
  copies qb-houses homes in, is now for staff only (the ACE `dps.entityselector`): before, any
  player could run it. And `ui/public` now holds the same housing screen and lease files as
  `html`, so a screen build no longer rolls the housing screen back or removes the lease pictures.
- **20 December 2026, 2.8.0.** Garages. The one shell test passed in game: JG Advanced Garages
  takes a garage shell as its inside. All 16 garage shells now stand in the garage park.
  "Make a place, Garage" (staff) has two steps: set up an inside in a garage shell, then make
  the garage in the garage admin.
- **20 December 2026, 2.7.0.** The garage park, a first test with one shell. A garage shell stands
  at a fixed spot far under the map so JG Advanced Garages can use it as a garage inside. It is
  drawn only for a player who is there, with no sun or rain. Staff go in with `/garagepark 1` and
  back with `/garagepark`. The list is `shared/garage_park.lua`.
- **20 December 2026, 2.6.0.** Make a place. "New home" and "New home in a building" are one row
  that asks what the place is and how its inside is made, then shows the steps for that case,
  numbered. Each step done in the world is announced ("Step 3 of 4: mark the garage"). A garden
  can be walked while the home is made. "Shell doors" is now "Prepare a shell". Garage shells
  cannot be picked until the garage case is built.
- **20 December 2026, 2.5.0.** The last three things the old realtor tablet did are on
  `/realestate`: gardens, apartments for residents, and homes on the map. The old `dps_realtor`
  resource is no longer needed. No new tables. Fixed on the way: an agent giving an apartment to
  someone who already had it was not told.
- **12 December 2026, 2.1.0.** Rent works. A home listed for rent is rented at its door, alone or
  through an agent. Rent falls due every 10 hours the tenant is in the city, paid from the bank
  or by hand. Three notices, then eviction, with the tenant's things kept for 7 days. Rent goes to
  the city's account. Before, a rent could be set on a listing and nothing else happened. New
  file `server/rent.lua`, new table `dps_housing_rent`.
- **12 December 2026, 2.4.1.** An owner can end the tenancy of a tenant who has been away for 14
  days. New column `dps_housing_rent.seen_at`, added at start.
- **12 December 2026, 2.4.1.** Fixed: when a home was sold, the people the seller had given keys to
  could still get in. Their keys now stop working, in shells and in buildings.
- **12 December 2026, 2.4.1.** Fixed: the papers put the street on a line of its own, where a web
  address typed as a street name would have loaded as a picture. It now reads "Address: ...".
- **12 December 2026, 2.4.0.** The agent record: My record on `/realestate`. New file
  `server/record.lua`, new table `dps_housing_agent_record`.
- **12 December 2026, 2.3.0.** Sale signs. An agent stands a sign near a home on the market, and
  anyone can read it. New files `server/signs.lua` and `client/signs.lua`, new table
  `dps_housing_signs`. The sign props are not yet seen in game.
- **12 December 2026, 2.2.0.** Owners sell and rent out their own homes through an agent. The agent
  lists it at the front door and the owner is asked. Rent is paid to the owner, less the agency's
  share. New columns `dps_housing_deals.lessor` and `dps_housing_rent.landlord`, added at start.
- **12 December 2026, 2.1.1.** A sale gives papers. The buyer gets a Deed of Title and a Contract of
  Sale in the phone's Files app. An owner who sells gets the contract too. Both are official city
  papers like the lease.
- **12 December 2026, 2.1.0.** The tenant gets the lease as an official paper in the phone's Files
  app.
- **12 December 2026, 2.1.0.** Fixed with rent: two people buying the same home in the same moment
  could both pay, and one got nothing. The home now changes hands the moment the money is taken.
- **12 December 2026, 2.1.0.** Fixed with rent: every change of owner gave every player a new map
  blip for the home, and a building's old owner kept its walk-in zone. Both are now removed first.
- **12 December 2026, 2.1.0.** Fixed with rent: a player who lost access while inside a home stayed
  marked as inside it after walking out.
- **12 December 2026, 2.0.10.** The agent's cut on a sale is shared with the agency: 30% goes to
  the agency's account in the bank (`Config.AgencyShare`), 70% to the agent. Before, the agency
  earned nothing. Needs `dps_core` 0.9.1 for the money to reach the bank.
- **12 December 2026, 2.0.9.** Homes in real buildings can be made on the `/realestate` screen:
  New home in a building. The agent marks the doors and the outline in the world. The doors are
  made in `ox_doorlock` by the server, so the agent needs no admin right. Buying a building home
  now gives the buyer its doors and takes them from the seller and the agency: before, the new
  sale did not touch the doors. Buy and Broker Sale now find the front door of a building home.
- **12 December 2026.** One check for who is a real estate agent: the job's type is `realestate`
  and the player is on duty. `Config.RealtorJobNames` is removed. Showcase Property now needs the
  agent on duty in the door menu, as the server already did. Property Info is answered only to an
  agent on duty: before, any other player could be told the owner's name.

## Change it

- Prices: `MARKUP`, `CUT` and `CUT_MAX` in `server/realtor.lua`.
- The agency's part of the cut: `Config.AgencyShare` in `shared/config.lua`.
- Sale signs: `Config.SaleSigns` in `shared/config.lua`.
- The agency's share of an owner's rent: `Config.Rent.agencyShare` in `shared/config.lua`.
- Rent: `Config.Rent` in `shared/config.lua` (the clock, the notices, the days things are kept, the agent's cut).
- Who may change a home: `Config.RealtorGrades` in `shared/config.lua`.
- The ads of the shells: `shared/shell_ads.lua`. A new shell without one gets a first type and text from `shared/dps_shell_info.lua`.
- The parts of those rooms that are on, off and coloured: `client/roomparts.lua`, by room model, or by map file for one place.
- The game's closed rooms: `shared/gamerooms.lua`, read from the game's own map files. A room's `at` must never change once a place uses it.
- Rooms on the map a home can be made in: `shared/interiors.lua`. One is only offered when its map is started. The Little Italy Loft needs the Little Italy map, which is not in this repo.
- A furniture store: the server exports `FurnitureHomes(src)`, `AddExternalFurnitures(src, propertyId, items)`
  (`items` = `{ { object, label } }`, all or none) and `CountFurniture(propertyId, object)`. The store takes the money.
- Furniture: `Config.Furnitures` in `shared/config.lua` (the free pieces, and which models are doors). Four categories (Kawaii Gaming, Killstore, Lunatic Studio, GCOM and MURM; 169 pieces) need their prop pack started: `KawaiixQuasar_props`, `KillstorexQuasar_props`, `lunaticstudio_promo001`, `murm_dec_pack`. Four more (188 pieces) need these: Second Hand `ac_sth_pack`, `quixotic_daybeds` and `quix_coffin_v1`, Boho Bathroom `BohoBathroom`, Wall Art `lumi_art_prop`, Garden and Picnic `4bit_props_picnic`. Without the pack, take that category out.
- The housing screen: `html/housing.js` and `html/housing.css`, plain files, with the
  lease pictures in `html/lease`. `ui/public` holds the same files. The furniture screen is still
  the Svelte one in `ui`. `npm ci` and `npm run build` in `ui` empty `html` and write it again
  from `ui`, so make each change in `ui/public` as well, or the next build undoes it.
