"""Makes ClassQuests.lua: the class quests of WoW Forever, for "Coming up".

Facts read from the WoW Forever part of the AllTheThings addon's database
(MIT license, see LICENSE-AllTheThings.txt). Nothing from other versions.

  python tools/make_class_quests.py <folder with .contrib/.db/forever> <raceIDs.lua>

The database's files are Lua, run here with none of Lua's own libraries.
"""
import pathlib
import re
import sys

import lupa.lua51 as lua51

SRC, RACES = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
OUT = pathlib.Path(__file__).resolve().parent.parent / "ClassQuests.lua"
CLASSES = "WARRIOR PALADIN HUNTER ROGUE PRIEST SHAMAN MAGE WARLOCK DRUID".split()
# Left out: raids, holidays, and what isn't in the game (yet).
SKIP = (".nyi", ".hqt", "00 -", "holidays", "expansion features", "profession db")
RAIDS = ("naxxramas", "ahn'qiraj", "blackwing", "molten core", "zul'gurub", "onyxia")

lua = lua51.LuaRuntime(unpack_returned_tuples=True)
run = lua.execute(r"""
local raw, set, meta, load, env_, kind, each = rawget, rawset, setmetatable, loadstring, setfenv, type, pairs
local quests, call, tostring = {}, pcall, tostring
local names = {}
local env = {}
local any
-- A quest with an Alliance and a Horde number is one table with both inside:
-- what the two share stands beside them.
local function Sides(list)
    if kind(list) ~= "table" or raw(list, "__proxy") then return end
    for _, both in each(list) do
        if kind(both) == "table" and not raw(both, "__proxy") and not raw(both, "__sides") then
            for key, side in each({ allianceQuestData = "A", aqd = "A", hordeQuestData = "H", hqd = "H" }) do
                local one = raw(both, key)
                if kind(one) == "table" and raw(one, "__call") == "q" then
                    raw(one, 2).__both, raw(one, 2).__side = both, side
                end
            end
        end
    end
end
-- Any name the files use: called (n, i, recipe, m, ...) it keeps what it was
-- given; indexed (ROOTS.Zones) it is a name again.
local Shortcut
local word = {
    __call = function(self, ...)
        for _, list in each({ ... }) do Sides(list); if kind(list) == "table" and not raw(list, "__proxy") then Sides(raw(list, "groups")) end end
        return meta({ __call = raw(self, "__proxy"), ... }, { __concat = function() return "words" end })
    end,
    __index = function(self, key) return Shortcut(raw(self, "__proxy") .. "." .. tostring(key)) end,
    __concat = function(a, b) return "words" end,
    __newindex = function() end,
}
Shortcut = function(name) return meta({ __proxy = name }, word) end
any = { __index = function(_, key) return raw(names, key) or Shortcut(tostring(key)) end }
meta(env, any)
local function Named(prefix) return meta({}, { __index = function(_, key) return prefix .. key end }) end
env.MAP, env.TIMELINE = Named("MAP."), Named("")
env.q = function(id, data)
    data = data or {}
    if kind(data) == "table" then Sides(raw(data, "groups")) end
    local quest = { __call = "q", id, data }; quests[#quests + 1] = { id, data, env.FILE }; return quest end
return function(source, file, constants)
    env.FILE = file
    local chunk, problem = load(source, file)
    if not chunk then return problem end
    if constants then
        local own = meta({}, { __index = env, __newindex = function(t, k, v) set(names, k, v); set(env, k, v) end })
        own.ipairs, own.pairs, own.table = ipairs, pairs, { insert = table.insert }
        env_(chunk, own)
    else env_(chunk, env) end
    local ok, why = call(chunk)
    if not ok then return why end
end, quests, names
""")
execute, quests, constants = run


def strip_versions(text):
    """The database's own #if lines: only what is there for Forever is kept."""
    out, keep = [], []
    for line in text.splitlines():
        word = line.strip().lower()
        if word.startswith("-- #if"):
            keep.append(word.split("#if", 1)[1].strip() in ("forever", "camelot"))
        elif word.startswith("-- #else"):
            keep[-1] = not keep[-1]
        elif word.startswith("-- #endif"):
            keep.pop()
        elif all(keep):
            out.append(line)
    return "\n".join(out)


for name in CLASSES:
    execute(f'{name} = "{name}"', name, True)
for at, name in enumerate("HATED HOSTILE UNFRIENDLY NEUTRAL FRIENDLY HONORED REVERED EXALTED".split(), 1):
    execute(f"{name} = {at}", name, True)      # only so the files' sums work
races = strip_versions(RACES.read_text(encoding="utf-8"))
execute(races.split("ALL_RACES")[0], "races", True)
print("races:", execute((SRC / ".config/constants/races.lua").read_text(encoding="utf-8"), "races2", True))
maps = {m: int(v) for m, v in re.findall(r"^\s*(\w+)\s*=\s*(\d+);", (SRC / ".config/constants/maps.lua").read_text(encoding="utf-8"), re.M)}

sides = {side: [int(race) for race in constants[side].values()] for side in ("ALLIANCE_ONLY", "HORDE_ONLY")}
assert 95 in sides["ALLIANCE_ONLY"] and 96 in sides["HORDE_ONLY"], "the Skyborne are missing"
people, titles, problems = {}, {}, []
for path in sorted(SRC.rglob("*.lua")):
    where = path.relative_to(SRC).as_posix()
    if where.startswith((".config",) + SKIP):
        continue
    text = path.read_text(encoding="utf-8")
    for one, name in re.findall(r"(?:\bn\(|\"n\", )(\d+)[^\n-]*--\s*([^\n]+)", text):
        people.setdefault(int(one), name)
    for one, name in re.findall(r"^\s*(\d+),\s*--\s*([^\n]*Trainer>)", text, re.M):
        people.setdefault(int(one), name)
    for one, name in re.findall(r"\bqg = (\d+),\s*--\s*([^\n]+)", text):
        people[int(one)] = name
    for one, name in re.findall(r"\bq\((\d+)\b[^\n]*--\s*([^\n]+)", text):
        titles[int(one)] = name
    why = execute(strip_versions(text), where)
    if why:
        problems.append(f"{where}: {why}")


unknown = set()


def items(table):
    if table is None:
        return []
    if lua51.lua_type(table) == "table" and isinstance(table["__proxy"], str):
        unknown.add(table["__proxy"])      # a name this tool doesn't know
        return []
    if lua51.lua_type(table) != "table":
        return [table]
    return [table[i] for i in range(1, len(table) + 1)]


def clean(name):
    """Without the database's own notes: <Trainer>, [Stormwind City], (1/8)."""
    name = re.sub(r"\s*(<[^>]*>|\[[^\]]*\])", "", name or "").split(" // ")[0].strip()
    return re.sub(r"(\s*\([^)]*\))+$", "", name).strip()


class Sided(dict):
    """One side's quest: its own facts, else what both sides share."""

    def __init__(self, data):
        super().__init__({**dict(data["__both"].items()), **dict(data.items())})
        side = items(constants["ALLIANCE_ONLY" if data["__side"] == "A" else "HORDE_ONLY"])
        races = items(self["races"])
        own = [race for race in races if race in side] if races else side
        self["races"] = lua.table_from(own)

    def __missing__(self, key):
        return None


def trainers(givers):
    """"A warrior trainer", when all who give it are that."""
    kinds = {(re.findall(r"<(\w+ Trainer)>", people.get(one, "")) or [""])[0] for one in givers}
    return "A " + kinds.pop().lower() if len(givers) > 1 and len(kinds) == 1 and "" not in kinds else ""


def split(data):
    """A quest with one number but its own givers for each side."""
    own = {side: data[long] or data[short] for side, long, short in
           (("A", "allianceQuestData", "aqd"), ("H", "hordeQuestData", "hqd"))}
    if any(lua51.lua_type(one) != "table" or one["__call"] or one["__proxy"] for one in own.values()):
        return None
    out = {}
    for side, one in own.items():
        out[side] = Plain({**dict(data.items()), **dict(one.items())})
    return out


class Plain(dict):
    def __missing__(self, key):
        return None


def start(data):
    """Where it starts, who gives it when the place isn't known, what comes first."""
    spots = [data["coord"]] if data["coord"] else items(data["coords"])
    if spots and lua51.lua_type(spots[0]) != "table":      # one place, without its own braces
        spots = [data["coords"]]
    givers = [data["qg"]] if data["qg"] else items(data["qgs"])
    # Several givers aren't always listed in the order of their places.
    who = clean(people.get(givers[0], "")) if len(givers) == 1 else trainers(givers)
    places = []
    for spot in spots:
        x, y, m = spot[1], spot[2], str(spot[3]).removeprefix("MAP.")
        if m in maps:
            places.append((maps[m], x, y, who))
    before = [data["sourceQuest"]] if data["sourceQuest"] else items(data["sourceQuests"])
    return places, "" if places else who or (clean(people.get(givers[0], "")) if givers else ""), [int(b) for b in before]


found, dropped = {}, {}
starts = set()
for entry in items(quests):
    if lua51.lua_type(entry[2]) == "table":
        starts.update([entry[2]["sourceQuest"]] if entry[2]["sourceQuest"] else items(entry[2]["sourceQuests"]))
for entry in items(quests):
    number, data, where = entry[1], entry[2], entry[3]
    if lua51.lua_type(data) != "table":
        continue
    both = split(data)
    if data["__both"]:
        data = Sided(data)
    if both:
        data = both["A"]
    if lua51.lua_type(data["classes"]) != "table":
        continue
    title = titles.get(number, "")
    reason = None
    shared = len(items(data["classes"])) > 1 and where.startswith("dungeons")      # steps of everyone's dungeon lines
    if shared or where.startswith(SKIP) or any(r in where for r in RAIDS) or "NYI" in title:
        reason = "not for the list"
    elif (data["repeatable"] and number not in starts) or data["isYearly"]:
        reason = "repeatable"
    elif data["minReputation"] or data["maxReputation"] or data["requireSkill"]:
        reason = "needs a reputation or a profession"
    elif any("REMOVED" in str(t) or "DELETED" in str(t) for t in items(data["timeline"])):
        reason = "removed"
    if reason:
        dropped.setdefault(reason, []).append(number)
        continue
    places, giver, before = start(data)
    spells, gear = [], []
    for reward in items(data["groups"]):
        if lua51.lua_type(reward) == "table" and isinstance(reward[1], (int, float)):
            if reward["__call"] in ("recipe", "spell"):
                spells.append(int(reward[1]))
            elif reward["__call"] == "i":
                gear.append(int(reward[1]))
    level = data["lvl"]
    if lua51.lua_type(level) == "table":
        level = level[1]
    found[number] = dict(
        name=clean(title), level=int(level or 1), classes=[str(c) for c in items(data["classes"]) if str(c) in CLASSES],
        races=[int(r) for r in items(data["races"])], places=places,
        giver=giver, before=before, need=int(data["sourceQuestNumRequired"] or 0),
        other=[int(a) for a in items(data["altQuests"])], extra=bool(data["isBreadcrumb"] or data["repeatable"]),
        spells=spells, gear=gear, where=where, nolevel=level is None)
    if both:
        found[number]["horde"] = start(both["H"])

if __name__ == "__main__":
    print("read", len(items(quests)), "quests; kept", len(found), {k: len(v) for k, v in dropped.items()})
    print("problems", len(problems), problems[:8])
    print("names not known", sorted(unknown)[:20])


def text(value):
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'


def at(places):
    return "at = { " + ", ".join(f"{{ {m}, {x:g}, {y:g}{', ' + text(w) if w else ''} }}" for m, x, y, w in places) + " }"


def row(number, q):
    parts = [text(q["name"]), str(q["level"])]
    if len(q["classes"]) != 1:
        parts.append("classes = { " + ", ".join(f"{c} = true" for c in q["classes"]) + " }")
    if q["races"]:
        parts.append("races = { " + ", ".join(map(str, q["races"])) + " }")
    if q["places"]:
        parts.append(at(q["places"]))
    elif q["giver"]:
        parts.append("from = " + text(q["giver"]))
    for key in ("before", "other", "spells", "gear"):
        if q[key]:
            parts.append(f"{key} = {{ " + ", ".join(map(str, q[key])) + " }")
    if q["need"]:
        parts.append(f"need = {q['need']}")
    if q["extra"]:
        parts.append("extra = true")
    if "horde" in q:
        places, giver, before = q["horde"]
        own = [at(places)] if places else ["from = " + text(giver)] if giver else []
        if before:
            own.append("before = { " + ", ".join(map(str, before)) + " }")
        parts.append("horde = { " + ", ".join(own) + " }")
    return f"    [{number}] = {{ " + ", ".join(parts) + " },"


lines = ["local _, ns = ...", "",
         "-- Made by tools/make_class_quests.py. Don't edit by hand. Facts from the",
         "-- AllTheThings addon's WoW Forever database, MIT license: see",
         "-- LICENSE-AllTheThings.txt. Version of it: " + (SRC / "SHA").read_text().strip()[:7] + ".",
         "--",
         "-- [quest] = { name, level, races, at = { { map, x, y, who } }, before = the",
         "-- quests that come first, need = how many of those are enough, other = quests",
         "-- you get instead of it, extra = only sends you to the next one, spells and",
         "-- gear = what it gives, horde = the start for the Horde }. `classes`",
         "-- where it is for more than one.", "",
         "ns.CLASS_QUESTS = {}", ""]
for who in CLASSES + [None]:
    mine = [n for n in sorted(found) if (found[n]["classes"] == [who] if who else len(found[n]["classes"]) > 1)]
    lines.append(f"ns.CLASS_QUESTS.{who or 'SHARED'} = {{")
    lines += [row(n, found[n]) for n in mine]
    lines += ["}", ""]
OUT.write_text("\n".join(lines), encoding="utf-8", newline="\r\n")
print("written", OUT.stat().st_size, "bytes")
