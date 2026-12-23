# Enemy Ammo

- [Enemy Ammo](#enemy-ammo)
  - [What it gives](#what-it-gives)
  - [What it does not fix](#what-it-does-not-fix)
  - [Testing](#testing)
  - [AI disclosure](#ai-disclosure)
  - [License](#license)
  - [Changelog](#changelog)

---

This addon for [Tales of Maj'Eyal](https://te4.org/) makes sure enemies carry the quiver item their talents need.

Random elites and bosses can learn Throw Bomb and other alchemist talents without getting an alchemist gem, or end up with a bow or sling but no ammunition that fits it, so those talents never get used. The most common case is random bosses with alchemist talents such as Throw Bomb that could not use them because they had no alchemist gem. The first time an enemy's talent looks for a gem or ammunition and finds none, this addon puts a fitting item in its quiver.

## What it gives

- Alchemist gems, of a tier matching the enemy's level, for talents such as Throw Bomb, Shockwave Bomb and Thunderclap.
- Arrows or shots for an equipped bow, sling or steamgun (Embers of Rage).

It works through the game's own gem and ammunition checks, so it covers every talent that uses them, including talents from DLCs and other addons.

An enemy has one quiver slot. A gem never replaces ammunition that fits the enemy's launcher, and ammunition never replaces a gem, so whichever its talents ask for first keeps the slot.

Items this addon gives are never dropped as loot. Your own party members are not changed.

## What it does not fix

This addon only supplies missing gems and ammunition. It does not fix other ways random bosses can end up with talents they cannot use. For example, a boss with two classes that need different weapons (a shield and a two-handed weapon, dual wielding, a staff, mindstars, or a bow) can only wield one class's weapons, so the other class's weapon talents stay unusable.

## Testing

See [TESTING.md](TESTING.md) for how the addon is tested and how to run the checks.

## AI disclosure

Sometimes AI assistance is used for code and documentation, but not for art or audio.

## License

The code is licensed under the [GNU GPL v3](LICENSE), the same license as ToME's.

## Changelog

- v1.0.0 Initial release
