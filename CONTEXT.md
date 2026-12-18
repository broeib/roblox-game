# Mochi Frogs

A Roblox collector simulator where players hatch, merge, and mutate pastel frogs onto a plot, gather pearls, unlock themed pond areas, and prestige through rebirths.

## Language

### Core Entities

**Frog**:
A creature on a player's Plot, defined by its Egg Family, Tier, and optional Mutation.
_Avoid_: Pet, unit, pull

**Plot**:
The active lily-pad grid where a player's Frogs sit and drop Pearls during a run (holds at most 12, or 15 with the Plot Slots pass, plus +1 at Rebirth 10).
_Avoid_: Base, inventory, island

**Sanctuary**:
Permanent trophy pedestals at the front of a player's Plot (outside the active Plot cap) unlocked through Rebirth milestones; Sanctuary Frogs survive Rebirth, stay usable as a Buddy, and grant passive Earnings and Luck buffs scaled by Tier and Mutation.
_Avoid_: Vault, Bank, Storage

**Buddy**:
The single owned Frog chosen to hop alongside a player in the world as a visual flex.
_Avoid_: Follower, Equipped Pet

**Locked Frog**:
A Frog marked as protected in the Frog Manager so it cannot be auto-released at the Plot cap or accidentally traded away.
_Avoid_: Favorited Frog, Pinned Frog

**Pearls**:
What a Frog drops on a Plot. Pearls are collected and sold for Coins at a Sell Ring.
_Avoid_: Cash, gems, drops

**Coins**:
The single balance that pays for Eggs, Rebirths, Areas, and permanent upgrades. Coins from play and coins bought with Robux are the same balance.
_Avoid_: Gems, earned coins, paid coins, tickets

### Hatching, Merging & Variants

**Egg**:
A coin purchase that hatches a Frog (or up to 3/8 with Multi-Hatch).
_Avoid_: Crate, spin, chest, roll

**Egg Family**:
A themed lineage of Frogs (Frog, Golden, Marsh, Cosmic, Moon, Rainbow) with its own value multiplier, visual identity, and unlock gate.
_Avoid_: Egg Type, Egg Tier

**Hatch**:
The moment an Egg becomes a Frog. A Hatch always yields a Frog.
_Avoid_: Pull, spin, roll

**Tier**:
How rare a Frog is: Common, Uncommon, Rare, Epic, Legendary, Secret. Secret is the top tier.
_Avoid_: Mythic, grade

**Mutation**:
An optional permanent modifier on a Frog: Shiny, Crystal, or Glitch. A Frog can have none.
_Avoid_: Aura, skin (a skin is a cosmetic the player equips)

**Merge**:
Three Frogs that share an Egg Family, Tier, and Mutation become one Frog of the next Tier. Secret is never a merge result. A random Hatch can roll a stronger Mutation onto the result; a Posted Hatch keeps the Mutation the three already shared.
_Avoid_: Fuse, craft

**Duplicate**:
A hatched Frog that matches Frogs already on the Plot. It is progress toward a Merge, and the Hatch says how many of the three you have.
_Avoid_: Loss, consolation, dupe

**Posted Hatch**:
A Hatch bought by a player who cannot use paid random items. The Frog comes from that Egg's fixed schedule and is named before Coins are spent. It does not roll.
_Avoid_: Pity, bonus roll, guaranteed legendary

**Release**:
Removing a Frog from the Plot. A Hatch on a full Plot automatically releases the weakest unlocked Frogs until the Plot is back at the cap; a player can also release an unlocked Frog by hand from the Frog Manager.
_Avoid_: Sell

**Free Rare Egg**:
A bonus egg token earned from quests, daily streaks, playtime gifts, or codes that hatches from the player's highest unlocked Egg Family with an elevated minimum Tier.
_Avoid_: Rare Egg, Gift Egg

### Progression, Odds & Events

**Rebirth**:
Resetting Coins, Carried Pearls, Egg prices, and non-Sanctuary Plot Frogs to a single starter Frog in exchange for a permanent earnings multiplier and mechanical unlocks (Sanctuary slots, Multi-Hatch, Auto-Hatch). Permanent upgrades and Sanctuary trophies stay.
_Avoid_: Prestige, Reset

**Index**:
The permanent discovery catalog tracking both base and Mutated Frogs across all Egg Families, granting per-entry earnings bonuses and milestone rewards.
_Avoid_: Collection, bestiary, Pokedex

**Luck Boost**:
A temporary increase to the chance of every Tier above an Egg's lowest Tier, and to Mutation chances (2× Luck Boost or 4× Super Luck). While active, shown Odds reflect the boosted odds.
_Avoid_: Lucky potion

**Odds**:
The chance of each Frog an Egg can hatch. Every combination of Tier and Mutation is a percentage summing to 100, shown on screen before Coins are spent.
_Avoid_: Rate

**Banner**:
A server-wide announcement that a player rolled a Secret, a Crystal, or a Glitch. It quotes the Odds of that roll. A Legendary, a Shiny, or a Posted Hatch does not raise one.
_Avoid_: Jackpot call, global chat spam

**Area**:
An unlockable pond island beyond the Hub featuring its own Egg Family, atmosphere, local Sell Ring bonus, and World Events.
_Avoid_: Zone, Biome, World

**World Event**:
A timed server-wide event in the Hub or an Area (such as Golden Rain, Firefly Swarm, or Lunar Eclipse) that temporarily boosts drop speed, Mutation odds, or spawns bonus catchable Pearls.
_Avoid_: Weather, Raid, Mini-event

### Trading

**Soft-Capped Frog**:
A traded Frog from an Egg Family the recipient has not yet unlocked; it can be displayed and used as a Buddy, but its Pearl output is capped to the recipient's highest unlocked Egg Family until unlocked.
_Avoid_: Locked Frog, Nerfed Frog
