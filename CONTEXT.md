# Mochi Frogs

A collector game where players hatch frogs onto a plot, gather what those frogs drop, and merge matches to climb a rarity ladder.

## Language

**Frog**:
A creature on a player's plot, defined by its egg line, its tier, and its mutation.
_Avoid_: Pet, unit, pull

**Egg**:
A coin purchase that hatches exactly one Frog.
_Avoid_: Crate, spin, chest, roll

**Hatch**:
The moment an Egg becomes a Frog. A Hatch always yields a Frog.
_Avoid_: Pull, spin, roll

**Tier**:
How rare a Frog is: Common, Uncommon, Rare, Epic, Legendary, Secret. Secret is the top tier.
_Avoid_: Mythic, grade

**Mutation**:
An optional modifier on a Frog: Shiny, Crystal, or Glitch. A Frog can have none.
_Avoid_: Aura, skin (a skin is a cosmetic the player equips)

**Merge**:
Three Frogs that share an egg line, a tier, and a mutation become one Frog of the next tier. Secret is never a merge result. A random Hatch can roll a stronger mutation onto the result. A Posted Hatch keeps the mutation the three already shared.
_Avoid_: Fuse, craft

**Duplicate**:
A hatched Frog that matches Frogs already on the plot. It is progress toward a Merge, and the Hatch says how many of the three you have.
_Avoid_: Loss, consolation, dupe

**Posted Hatch**:
A Hatch bought by a player who cannot use paid random items. The Frog comes from that egg's fixed schedule and is named before the Coins are spent. It does not roll.
_Avoid_: Pity, bonus roll, guaranteed legendary

**Release**:
The Frog a player chooses to remove so a Hatch can fit on a full Plot. A random Hatch, free or paid, always asks for one. A Posted Hatch asks only when the named Frog would still not fit after Merges. It leaves only when that Hatch succeeds.
_Avoid_: Auto-release, sell

**Pearls**:
What a Frog drops. Pearls are sold for Coins.
_Avoid_: Cash, gems

**Coins**:
The single balance that pays for Eggs, a rebirth, and permanent upgrades. Coins from play and coins bought with Robux are the same balance.
_Avoid_: Gems, earned coins, paid coins, tickets

**Plot**:
The Frogs a player has out. A plot holds at most 12, or 15 with the Plot Slots pass.
_Avoid_: Base, inventory

**Rebirth**:
Resetting Coins, egg prices, and the Plot to a single starter Frog, in exchange for a permanent earnings multiplier. Permanent upgrades stay.
_Avoid_: Prestige

**Index**:
The set of Frogs a player has hatched at least once. Each new entry raises earnings.
_Avoid_: Collection, bestiary

**Luck Boost**:
A temporary increase to the chance of every tier above an egg's lowest tier, and to mutation chances. While it is active, the shown odds are the boosted odds.
_Avoid_: Lucky potion

**Odds**:
The chance of each Frog an Egg can hatch. Every combination of tier and mutation is a percentage, and those percentages sum to 100. They are on screen before Coins are spent.
_Avoid_: Rate

**Banner**:
A server-wide announcement that a player rolled a Secret, a Crystal, or a Glitch. It quotes the Odds of that roll. A Legendary, a Shiny, or a Posted Hatch does not raise one.
_Avoid_: Jackpot call, global chat spam
