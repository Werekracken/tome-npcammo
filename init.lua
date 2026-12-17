long_name = "Enemy Ammo"
short_name = "npcammo"
for_module = "tome"
version = {1,7,6}
addon_version = {1,0,0}
weight = 2000
author = {"Werekracken"}
tags = {"NPC", "npc", "ammo", "alchemist", "archery", "fix"}
homepage = "https://te4.org/user/102798/addons"
description = [[
Makes sure enemies carry the quiver item their talents need.

Random elites and bosses can learn Throw Bomb and other alchemist talents without getting an alchemist gem, or end up with a bow or sling but no ammunition that fits it, so those talents never get used. On each enemy's first turn this addon checks its talents and launcher and, if something is missing, puts a fitting item in its quiver:
- Alchemist gems, of a tier matching the enemy's level, for Throw Bomb, Shockwave Bomb, Thunderclap, Gem Portal and Refit Golem.
- Arrows or shots for an equipped bow, sling or steamgun.

An enemy has one quiver slot. If it has both bomb talents and a launcher, it keeps whichever serves more of its talents.

Items this addon gives are never dropped as loot. Your own party members are not changed.

https://github.com/Werekracken/tome-npcammo

Changelog
- v1.0.0 Initial release
]]
superload = true
