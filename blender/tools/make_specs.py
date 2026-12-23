#!/usr/bin/env python3
"""Design table for all 55 unit specs. Writes blender/specs/<id>.json.

  python3 blender/tools/make_specs.py [--out blender/specs]

Every character is an original design built from the manhwa's title and genre
only (text descriptions, no copied art, logos or covers). The set shares one
grammar: chunky toy proportions, ~5 studs tall, 2-4 accent colours, and a rarity
marker: Common = grey trim, Rare = blue trim/glow, Epic = purple trim + glow,
Legendary = gold trim + glow, Mythic = black + red trim + red glow.
"""
import argparse
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
DEFAULT_OUT = HERE.parent / "specs"

ACCENTS = {
    "Common":    {"trim": "#8E98A6", "glow": None},
    "Rare":      {"trim": "#4A8BE0", "glow": {"color": "#4A8BE0", "strength": 2.2}},
    "Epic":      {"trim": "#9B5CF0", "glow": {"color": "#A45CFF", "strength": 2.8}},
    "Legendary": {"trim": "#F2B93B", "glow": {"color": "#FFC83D", "strength": 3.2}},
    "Mythic":    {"trim": "#E0362F", "glow": {"color": "#FF3B30", "strength": 3.4}},
}
CHEST_STYLES = ("long_coat", "casual", "school_blazer")  # styles that draw the chest gem/V lines


def mk(card_id, name, rarity, title, *, build="regular", height=5.0, skin="#E9BE9C",
       hair=("short", "#1A1A1F", None), expr="calm", eye="#3A2418", lip=None, blush=None,
       style="casual", top="#2B3242", sleeves=None, forearms=None, shirt="#F4F4F6",
       collar=None, cuffs=None, tie=None, ribbon=None, pants="#24262F", belt="#16171D",
       socks="#F4F4F6", shoes="#16171C", sole=None, shoeAccent=None, trim=None, buttons=None,
       metal=0.4, hands=None, skirt=None, skirt_trim=None, skirt_len=0.72,
       coat=None, coat_inner=None, sword=None, glow=None, headband=None, glasses=None, hairclip=None):
    acc = ACCENTS[rarity]
    accent = acc["trim"]
    trim = trim or accent
    buttons = buttons or trim
    sole = sole or accent
    shoeAccent = shoeAccent or accent
    sleeves = sleeves or top
    forearms = forearms or sleeves
    collar = collar or shirt
    cuffs = cuffs or shirt

    outfit = {
        "style": style, "top": top, "sleeves": sleeves, "forearms": forearms,
        "shirt": shirt, "collar": collar, "cuffs": cuffs,
        "trim": trim, "trimMetal": metal, "buttons": buttons,
        "pants": pants, "belt": belt, "socks": socks, "shoes": shoes,
        "sole": sole, "shoeAccent": shoeAccent,
    }
    if tie:
        outfit["tie"] = tie
    if ribbon:
        outfit["ribbon"] = ribbon
    if hands:
        outfit["hands"] = hands

    hair_d = {"style": hair[0], "color": hair[1]}
    if hair[2]:
        hair_d["highlight"] = hair[2]

    extras = {}
    if headband:
        extras["headband"] = dict(headband)
    if glasses:
        extras["glasses"] = dict(glasses)
    if hairclip:
        hair_d["clip"] = hairclip
        extras["hairclip"] = True
    if skirt:
        extras["skirt"] = {"color": skirt, "trim": skirt_trim or accent, "length": skirt_len}
    if coat:
        extras["coat"] = {"length": coat, "color": top, "inner": coat_inner or "#FFFFFF"}
    if sword:
        sw = {"blade": "#C3D0E0", "hilt": "#1A1D26", "angle": 32}
        sw.update(sword)
        if "glow" not in sw:
            sw["glow"] = acc["glow"]["color"] if acc["glow"] else accent
        extras["sword"] = sw

    g = None
    if glow is not None:
        g = {"color": acc["glow"]["color"] if acc["glow"] else accent, "strength": 2.0,
             "chest": style in CHEST_STYLES, "cuffs": False, "buckle": skirt is None}
        g.update(glow)
    elif acc["glow"]:
        # a skirt replaces the belt, so there is no buckle to glow on skirted cards
        g = dict(acc["glow"], chest=style in CHEST_STYLES, cuffs=True, buckle=skirt is None)
    if g:
        extras["glow"] = g

    face = {"expression": expr, "eye": eye}
    if lip:
        face["lip"] = lip
    if blush:
        face["blush"] = blush

    return {
        "id": card_id, "name": name, "rarity": rarity, "title": title,
        "height": height, "build": build, "skin": skin,
        "hair": hair_d, "face": face, "outfit": outfit, "extras": extras,
    }


UNITS = [
    # ---------------- p1: romance / comedy / drama ----------------
    mk("p1-01", "The Sound of Your Heart", "Common",
       "Goofy webtoon author - mint cardigan, big round glasses",
       build="regular", skin="#F2C6A2", hair=("messy", "#2B1D16", "#4A3020"),
       eye="#2A1C14", style="casual", top="#3C9A82", shirt="#F5EEE0",
       pants="#3A3D46", belt="#23252B", shoes="#ECEAE4",
       glasses={"frame": "#2B2D33", "lens": "#9FC3D9", "shape": "round"}),
    mk("p1-02", "Seasons of Blossom", "Common",
       "Gentle class president - cream knit, blossom ribbon, long chestnut hair",
       build="slim", height=4.85, skin="#F6D0B8", hair=("long", "#6E4526", "#A9723F"),
       expr="bright", eye="#4A2F1E", lip="#E06A7A", style="preppy_girl", top="#EDE4D2",
       shirt="#FFFFFF", ribbon="#F29BB4", tie="#F29BB4", pants="#4C5570",
       shoes="#F4F0EA", skirt="#6C86A8", skirt_trim="#FFFFFF", hairclip="#F29BB4"),
    mk("p1-03", "A Good Day to be a Dog", "Common",
       "Teacher with a secret - camel sweater, ponytail, grey clip",
       build="slim", height=4.9, skin="#F4CBAE", hair=("ponytail", "#3A2418", "#5E3B26"),
       expr="bright", eye="#3A2418", lip="#E0607A", style="casual", top="#D99A4E",
       shirt="#FFF6E8", pants="#6B5E4A", belt="#3F352A", shoes="#F2EEE6", hairclip="#8E98A6"),
    mk("p1-04", "Nevertheless", "Rare",
       "Cool art student - ash-violet bob, charcoal uniform, blue ribbon",
       build="slim", height=4.85, skin="#F4D2BC", hair=("bob", "#7E6E9E", "#B7A8D6"),
       expr="calm", eye="#4B3A5A", lip="#C4566E", style="preppy_girl", top="#23252E",
       shirt="#E8E4F0", ribbon="#4A8BE0", tie="#4A8BE0", pants="#2C2E3A", socks="#2C2E3A",
       shoes="#17181D", skirt="#2C2E3A", skirt_trim="#4A8BE0", hairclip="#4A8BE0"),
    mk("p1-05", "Our Beloved Summer", "Rare",
       "Documentary filmmaker - persimmon hoodie, denim, messy black hair",
       build="regular", skin="#EDBE9C", hair=("messy", "#1E1A1C", "#3A3038"),
       eye="#3A2418", style="casual", top="#E36F4B", shirt="#FFFFFF",
       pants="#4A5A78", belt="#2A3448", shoes="#F4F4F6"),
    mk("p1-06", "See You in My 19th Life", "Epic",
       "Woman who remembers 18 lives - indigo uniform, violet eyes, glowing cuffs",
       build="slim", height=4.9, skin="#F6D2BC", hair=("long", "#12121A", "#3C3A66"),
       expr="bright", eye="#6E5BA8", lip="#D45A78", style="preppy_girl", top="#2E3140",
       shirt="#F2EDF8", ribbon="#9B5CF0", tie="#9B5CF0", pants="#2A2B3A", socks="#2A2B3A",
       shoes="#22232C", skirt="#3D3F66", skirt_trim="#9B5CF0", hairclip="#9B5CF0"),
    mk("p1-07", "My ID is Gangnam Beauty!", "Epic",
       "Cosmetics-obsessed freshman - lilac cardigan, neat brown bob, purple glow cuffs",
       build="slim", height=4.85, skin="#F7D5C2", hair=("bob", "#2A1D18", "#5A3B2C"),
       expr="bright", eye="#3A2418", lip="#E0607A", style="preppy_girl", top="#EADCE8",
       shirt="#FFFFFF", ribbon="#9B5CF0", tie="#9B5CF0", pants="#4A3F63",
       shoes="#F2EEF4", skirt="#4A3F63", skirt_trim="#9B5CF0", hairclip="#9B5CF0"),
    mk("p1-08", "Yumi's Cells", "Legendary",
       "Office worker with busy little cells - teal blazer, gold gem and cuffs, bob",
       build="slim", height=4.9, skin="#F4CDB2", hair=("bob", "#3A2A22", "#7A5236"),
       expr="bright", eye="#3A2418", lip="#E26A80", style="school_blazer", top="#2F6F8F",
       shirt="#FFFFFF", tie="#F2B93B", pants="#2A3346", belt="#1A1E2A",
       shoes="#2A2E3A", hairclip="#F2B93B"),
    mk("p1-09", "Lookism", "Mythic",
       "Tough Guy - black gakuran, slick hair, glasses, red trim and red glow",
       build="chunky", skin="#E6B48F", hair=("slick", "#101014", "#252938"),
       expr="tough", eye="#1E1613", lip="#8C4A45", style="school_gakuran", top="#15171E",
       shirt="#F1F2F4", collar="#F1F2F4", cuffs="#F1F2F4", pants="#15171E", belt="#0B0C10",
       shoes="#0C0D11", sole="#2A2D36", metal=0.5, glow={"strength": 3.2},
       glasses={"frame": "#16181D", "lens": "#3A4A5C"}),

    # ---------------- p2: fantasy romance ----------------
    mk("p2-01", "Positively Yours", "Common",
       "Dentist and mom-to-be - oatmeal cardigan, neat bun, dusty rose ribbon",
       build="regular", height=4.9, skin="#F4CCB0", hair=("bun", "#2E211B", "#5A4030"),
       expr="bright", eye="#3A2418", lip="#D96A80", style="preppy_girl", top="#E9DCC8",
       shirt="#FFFFFF", ribbon="#D98A8A", tie="#D98A8A", pants="#5E6A80", socks="#E9E4DA",
       shoes="#6B5B4B", skirt="#5E6A80", skirt_trim="#8E98A6"),
    mk("p2-02", "Winter Woods", "Common",
       "Lumberjack of the snow forest - silver short hair, slate parka",
       build="chunky", skin="#EFC3A2", hair=("short", "#D9DEE6", None),
       eye="#5E7A94", style="casual", top="#3E5568", shirt="#E8ECF0", pants="#2C323C",
       belt="#1A1E26", shoes="#2A2A2E", socks="#D9DEE6", coat="short", coat_inner="#E8ECF0"),
    mk("p2-03", "Whale Star: The Gyeongseong Mermaid", "Common",
       "Gyeongseong diver - cream jacket, navy skirt, red ribbon, long black hair",
       build="slim", height=4.9, skin="#F4CFB6", hair=("long", "#14141A", "#3A3A4A"),
       expr="bright", eye="#2A1C14", lip="#C85A6E", style="preppy_girl", top="#F0E6D2",
       shirt="#FFFFFF", ribbon="#C2382F", tie="#C2382F", pants="#2E4A66",
       shoes="#EAE4D6", skirt="#2E4A66", skirt_trim="#F0E6D2"),
    mk("p2-04", "Your Throne", "Rare",
       "Crown strategist - royal blue long coat, long blonde hair, blue gem",
       build="slim", height=4.9, skin="#F4D0B8", hair=("long", "#E3C071", "#F4E2B0"),
       expr="calm", eye="#3E86C8", lip="#C8566E", style="long_coat", top="#1E2A4A",
       shirt="#E9EEF8", cuffs="#1E2A4A", pants="#1A2238", belt="#10162A", shoes="#12182A",
       coat="long", coat_inner="#C9D6EE", glow={"strength": 2.0, "chest": True, "cuffs": False, "buckle": False}),
    mk("p2-05", "Why Raeliana Ended Up at the Duke's Mansion", "Rare",
       "Reincarnated bride - cornflower dress coat, honey hair, glowing blue cuffs",
       build="slim", height=4.9, skin="#F6D2BC", hair=("long", "#D9A85C", "#F2D49A"),
       expr="bright", eye="#4A8BE0", lip="#E0607A", style="preppy_girl", top="#3E5EA8",
       shirt="#FFFFFF", ribbon="#4A8BE0", tie="#4A8BE0", pants="#2A3A6A",
       shoes="#2A3A6A", skirt="#2A3A6A", skirt_trim="#4A8BE0", hairclip="#4A8BE0",
       glow={"strength": 2.2, "chest": False, "cuffs": True, "buckle": False}),
    mk("p2-06", "Who Made Me a Princess", "Epic",
       "Beloved runaway princess - platinum hair, lilac gown, purple tiara band",
       build="slim", height=4.9, skin="#F8D6C2", hair=("long", "#F2E4C2", "#FFF6DC"),
       expr="bright", eye="#7A4DB8", lip="#E0607A", style="preppy_girl", top="#EADFF8",
       shirt="#FFFFFF", ribbon="#9B5CF0", tie="#9B5CF0", pants="#5E3FA8",
       shoes="#F4F0FA", skirt="#5E3FA8", skirt_trim="#9B5CF0", hairclip="#9B5CF0",
       headband={"color": "#9B5CF0", "trim": "#EADFF8", "bow": False}),
    mk("p2-07", "Villains Are Destined to Die", "Epic",
       "Villainess who knows the script - black dress, sharp black bob, violet ribbon, amber eyes",
       build="slim", height=4.9, skin="#F4D0BC", hair=("bob", "#16161E", "#4A3A66"),
       expr="calm", eye="#C9962E", lip="#C2384F", style="preppy_girl", top="#1C1B24",
       shirt="#F2EDF8", ribbon="#9B5CF0", tie="#9B5CF0", pants="#2A2338", socks="#1C1B24",
       shoes="#121016", skirt="#2A2338", skirt_trim="#9B5CF0", hairclip="#9B5CF0"),
    mk("p2-08", "The Remarried Empress", "Legendary",
       "Empress in exile - emerald long coat, neat bun, gold gem and cuffs",
       build="slim", height=4.9, skin="#F6D2BC", hair=("bun", "#3A2A22", "#6E4A30"),
       expr="calm", eye="#3F8A5C", lip="#C2385A", style="long_coat", top="#165A4A",
       shirt="#F4EFE2", collar="#F4EFE2", cuffs="#F2B93B", pants="#123B33", belt="#0C2A24",
       shoes="#0F2E28", coat="long", coat_inner="#F4EFE2", metal=0.5),
    mk("p2-09", "Omniscient Reader", "Mythic",
       "Reader who knows the ending - black long coat, messy hair, red gem",
       build="regular", skin="#EEBE9C", hair=("messy", "#14141A", "#3A4058"),
       eye="#3A2418", style="long_coat", top="#17181E", shirt="#E9E9EC", collar="#E9E9EC",
       cuffs="#17181E", pants="#1B1C24", belt="#0B0B10", shoes="#101116",
       coat="long", coat_inner="#2A2B36"),

    # ---------------- p3: action / school / fantasy ----------------
    mk("p3-01", "Orange Marmalade", "Common",
       "Vampire girl hiding her fangs - orange twin tails, plum dress, pale skin",
       build="slim", height=4.85, skin="#F6DDD0", hair=("twin", "#C4622D", "#E88B4A"),
       expr="bright", eye="#B3362F", lip="#C2385A", style="preppy_girl", top="#2A2630",
       shirt="#FFFFFF", ribbon="#E8842C", tie="#E8842C", pants="#3A3542", socks="#2A2630",
       shoes="#19171D", skirt="#3A3542", skirt_trim="#E8842C", hairclip="#E8842C"),
    mk("p3-02", "Super Secret", "Common",
       "Boy next door - slate-blue gakuran, short brown hair",
       build="regular", skin="#EDBE9C", hair=("short", "#3A2418", None),
       eye="#3A2418", style="school_gakuran", top="#3E4C6E", shirt="#F4F4F6",
       collar="#F4F4F6", cuffs="#F4F4F6", pants="#2E374E", belt="#1C2233", shoes="#1D2028"),
    mk("p3-03", "Spirit Fingers", "Common",
       "Art club daydreamer - pink bob, butter cardigan, round glasses",
       build="slim", height=4.85, skin="#F6D2BC", hair=("bob", "#F2A0B4", "#FAD0DA"),
       expr="bright", eye="#5E4A3A", lip="#E26A80", style="casual", top="#F4E6C8",
       shirt="#FFFFFF", pants="#6E7A94", belt="#3A4050", shoes="#F2EEE6",
       glasses={"frame": "#6E5A4A", "lens": "#C9D9E8", "shape": "round"}),
    mk("p3-04", "Teenage Mercenary", "Rare",
       "Teen mercenary bodyguard - tactical charcoal, short coat, blue gem and cuffs",
       build="regular", skin="#E9B892", hair=("short", "#101014", None),
       expr="tough", eye="#2A1C14", style="casual", top="#2B3038", shirt="#5A6270",
       collar="#5A6270", cuffs="#4A8BE0", pants="#3A4250", belt="#1A1E26", shoes="#1A1D22",
       socks="#2B3038", hands="#1E2128", coat="short", coat_inner="#4A8BE0",
       glow={"strength": 2.2, "chest": True, "cuffs": True, "buckle": True}),
    mk("p3-05", "Burning Effect", "Rare",
       "Street fighter in a burning city - short orange hair, dark tee, blue headband and glow",
       build="slim", height=4.9, skin="#F4CBAE", hair=("short", "#E8842C", None),
       expr="tough", eye="#3A2418", style="casual", top="#1E1F26", sleeves="#1E1F26",
       forearms="#F4CBAE", shirt="#F2EEE6", collar="#F2EEE6", cuffs="#F2EEE6",
       pants="#2A2C36", belt="#14151A", shoes="#14151A", hands="#1E1F26",
       headband={"color": "#1E1F26", "trim": "#4A8BE0", "bow": False},
       glow={"strength": 2.2, "chest": False, "cuffs": True, "buckle": True}),
    mk("p3-06", "GOSU", "Epic",
       "Murim street fighter - plum robe, messy black hair, violet glowing wrist bands",
       build="chunky", skin="#E6B490", hair=("messy", "#14141A", "#3A3A4A"),
       expr="tough", eye="#3A2418", style="school_gakuran", top="#2A2433", shirt="#F2EDF8",
       collar="#F2EDF8", cuffs="#2A2433", pants="#2A2433", belt="#17141D", shoes="#17141D",
       glow={"strength": 2.8, "chest": False, "cuffs": True, "buckle": True}),
    mk("p3-07", "Hardcore Leveling Warrior", "Epic",
       "Game avatar swordsman - crimson spiky hair, purple glowing sword and chest gem",
       build="regular", skin="#EDBE9C", hair=("spiky", "#B3322A", "#E86A4A"),
       expr="tough", eye="#C9962E", style="casual", top="#2A2E3E", shirt="#E9E9EC",
       collar="#E9E9EC", cuffs="#2A2E3E", pants="#23252F", belt="#12141A", shoes="#17181D",
       sword={"blade": "#C9D2E0", "hilt": "#1A1D26"},
       glow={"strength": 2.8, "chest": True, "cuffs": True, "buckle": True}),
    mk("p3-08", "The Breaker", "Legendary",
       "Nine-Arts Dragon teacher - deep teal gakuran, short black hair, gold glow",
       build="regular", skin="#E9BC98", hair=("short", "#101014", None),
       expr="tough", eye="#3A2418", style="school_gakuran", top="#1C3A4A", shirt="#F2EEE6",
       collar="#FFFFFF", cuffs="#F2B93B", pants="#1A2C36", belt="#0E181E", shoes="#12161C",
       metal=0.5, glow={"strength": 3.0, "chest": False, "cuffs": True, "buckle": True}),
    mk("p3-09", "The God of High School", "Mythic",
       "Tournament champion - black gakuran, red headband, red streak spikes, red glow",
       build="chunky", skin="#EDBE9C", hair=("spiky", "#15161C", "#C2382F"),
       expr="tough", eye="#3A2418", style="school_gakuran", top="#16171D", shirt="#E9E9EC",
       collar="#FFFFFF", cuffs="#16171D", pants="#17181E", belt="#0A0A0E", shoes="#101116",
       metal=0.5, headband={"color": "#E0362F", "trim": "#16171D", "bow": False},
       glow={"strength": 3.4, "chest": False, "cuffs": True, "buckle": True}),

    # ---------------- p4: romance / office ----------------
    mk("p4-01", "Daytime Star", "Common",
       "Rising drama actor - soft blue blazer, slick brown hair, grey tie",
       build="regular", skin="#F0C4A2", hair=("slick", "#3A2418", "#6E4526"),
       eye="#3A2418", style="school_blazer", top="#6E86A8", shirt="#FFFFFF",
       tie="#8E98A6", pants="#3A4250", belt="#1E222B", shoes="#2A2622", metal=0.35),
    mk("p4-02", "Operation: True Love", "Common",
       "College girl with a fake plan - ivory top, apricot ribbon, sage skirt, long brown hair",
       build="slim", height=4.85, skin="#F6D2BC", hair=("long", "#5A3524", "#9A6A44"),
       expr="bright", eye="#3A2418", lip="#E0607A", style="preppy_girl", top="#F4EFE4",
       shirt="#FFFFFF", ribbon="#F0A24A", tie="#F0A24A", pants="#4E7A6E",
       shoes="#F2EEE6", skirt="#4E7A6E", skirt_trim="#8E98A6", hairclip="#F0A24A"),
    mk("p4-03", "Romance 101", "Common",
       "Honest senior - pink knit, denim skirt, brown ponytail",
       build="slim", height=4.85, skin="#F6D2BC", hair=("ponytail", "#3A2A22", "#6A4A34"),
       expr="bright", eye="#3A2418", lip="#E0607A", style="preppy_girl", top="#F0A8BE",
       shirt="#FFFFFF", ribbon="#E8556D", tie="#E8556D", pants="#4A6A9A",
       shoes="#F4F4F6", skirt="#4A6A9A", skirt_trim="#8E98A6"),
    mk("p4-04", "Something About Us", "Rare",
       "Friend who took ten years - steel blue blazer, messy hair, blue gem",
       build="regular", skin="#EDBE9C", hair=("messy", "#4A3428", "#7A5538"),
       eye="#3A2418", style="school_blazer", top="#3E5C8A", shirt="#F4F4F6",
       tie="#4A8BE0", pants="#3A3F4C", belt="#1E222B", shoes="#F2EEE6",
       glow={"strength": 2.2, "chest": True, "cuffs": True, "buckle": True}),
    mk("p4-05", "The Girl Downstairs", "Rare",
       "Former idol next door - cream tee, denim, blue headband, blue-black bob",
       build="slim", height=4.85, skin="#F6D2BC", hair=("bob", "#1A1A22", "#4A4A66"),
       expr="bright", eye="#3A2418", lip="#D45A78", style="casual", top="#F2EEE6",
       shirt="#FFFFFF", pants="#3E5C8A", belt="#2A364E", shoes="#F4F4F6", socks="#FFFFFF",
       headband={"color": "#4A8BE0", "trim": "#F2EEE6", "bow": False}, hairclip="#4A8BE0"),
    mk("p4-06", "What's Wrong with Secretary Kim?", "Epic",
       "Perfect secretary - charcoal suit, black bun, violet ribbon and glowing cuffs",
       build="slim", height=4.9, skin="#F6D2BC", hair=("bun", "#14141A", "#3A3A4A"),
       expr="bright", eye="#3A2418", lip="#D45A78", style="preppy_girl", top="#2A2D3A",
       shirt="#FFFFFF", ribbon="#9B5CF0", tie="#9B5CF0", pants="#3A3F52", socks="#2A2D3A",
       shoes="#17181D", skirt="#3A3F52", skirt_trim="#9B5CF0", hairclip="#9B5CF0",
       glow={"strength": 2.6, "chest": False, "cuffs": True, "buckle": False}),
    mk("p4-07", "Misaeng: Incomplete Life", "Epic",
       "Intern with a go board - grey suit, violet tie and gem, glasses",
       build="regular", skin="#E9BC98", hair=("short", "#17171D", None),
       eye="#3A2418", style="school_blazer", top="#4A4F5C", shirt="#F4F4F6",
       tie="#9B5CF0", pants="#3A3E4A", belt="#1E222B", shoes="#1E1E24", socks="#2A2D3A",
       glasses={"frame": "#2A2C32", "lens": "#B9C9D9"}),
    mk("p4-08", "A Business Proposal", "Legendary",
       "CEO in a secret blind date - black long coat, slick hair, gold glow",
       build="regular", skin="#EFC3A2", hair=("slick", "#2E211B", "#5E4230"),
       eye="#3A2418", style="long_coat", top="#1C1F2A", shirt="#FFFFFF", collar="#FFFFFF",
       cuffs="#FFFFFF", pants="#1C1F2A", belt="#0E1016", shoes="#101116",
       coat="long", coat_inner="#2E3446", metal=0.5),
    mk("p4-09", "True Beauty", "Mythic",
       "Bright Style - coral top, teal skirt, black-red bow and red glow, long brown hair",
       build="regular", height=4.85, skin="#F4C9AE", hair=("long", "#5A3524", "#B3774A"),
       expr="bright", eye="#3A2418", lip="#E8556D", blush="#F58FA4", style="preppy_girl",
       top="#FF6B7F", forearms="#F4C9AE", shirt="#FFFFFF", tie="#E0362F", ribbon="#E0362F",
       pants="#FFFFFF", belt="#1C1A20", socks="#FFFFFF", shoes="#FFFFFF", sole="#1C1A20",
       skirt="#2F86B8", skirt_trim="#FFFFFF", hairclip="#E0362F", metal=0.25,
       headband={"color": "#1C1A20", "trim": "#E0362F", "bow": True},
       glow={"strength": 3.0, "chest": False, "cuffs": True, "buckle": False}),

    # ---------------- p5: horror / thriller / urban fantasy ----------------
    mk("p5-01", "Ghost Teller", "Common",
       "Silver-haired ghost storyteller - long silver hair, charcoal dress, grey trim",
       build="slim", height=4.9, skin="#EAD8CE", hair=("long", "#C9CED8", "#EEF1F6"),
       expr="calm", eye="#6E7A88", lip="#B07A8A", style="preppy_girl", top="#2A2C36",
       shirt="#E9E9EE", collar="#E9E9EE", ribbon="#8E98A6", tie="#8E98A6",
       pants="#3A3D4A", socks="#2A2C36", shoes="#17181D", skirt="#3A3D4A",
       skirt_trim="#8E98A6"),
    mk("p5-02", "Days of Hana", "Common",
       "Werewolf boy - rust flannel, messy chestnut hair, amber eyes",
       build="regular", skin="#D9A57E", hair=("messy", "#6E4526", "#A9723F"),
       eye="#B9772E", style="casual", top="#A65A3E", shirt="#F2E8D8", collar="#F2E8D8",
       pants="#3A4250", belt="#23252B", shoes="#4A3A2C", socks="#F2E8D8"),
    mk("p5-03", "Refund High School", "Common",
       "Second-chance student - cream blazer, dark teal twin tails, amber tie",
       build="slim", height=4.85, skin="#F6D2BC", hair=("twin", "#1E5A5A", "#4A9A94"),
       expr="bright", eye="#3F8A5C", lip="#E0607A", style="school_blazer", top="#E9E2D2",
       shirt="#FFFFFF", tie="#D99A4E", pants="#4A5568", belt="#2A303E",
       shoes="#6B5B4B", sleeves="#E9E2D2", forearms="#E9E2D2"),
    mk("p5-04", "Bastard", "Rare",
       "Quiet boy with a dark secret - charcoal school blazer, messy black hair, blue tie and gem",
       build="regular", skin="#E9BC98", hair=("messy", "#121218", "#3A3A4A"),
       eye="#3A2418", style="school_blazer", top="#23252E", shirt="#C9CDD6", collar="#C9CDD6",
       tie="#4A8BE0", pants="#2A2D38", belt="#12141A", shoes="#15161B", socks="#C9CDD6",
       glow={"strength": 2.0, "chest": True, "cuffs": True, "buckle": True}),
    mk("p5-05", "Pyramid Game", "Rare",
       "Transfer student in the voting game - navy uniform, black bob, blue ribbon and glow cuffs",
       build="slim", height=4.85, skin="#F6D2BC", hair=("bob", "#14141A", "#3A3A4A"),
       expr="calm", eye="#3A2418", lip="#C2385A", style="preppy_girl", top="#2C3A5E",
       shirt="#FFFFFF", ribbon="#4A8BE0", tie="#4A8BE0", pants="#3A4A70",
       shoes="#1E2028", skirt="#3A4A70", skirt_trim="#FFFFFF", hairclip="#4A8BE0",
       glow={"strength": 2.2, "chest": False, "cuffs": True, "buckle": False}),
    mk("p5-06", "The Uncanny Counter", "Epic",
       "Spirit-hunting counter - charcoal tracksuit, purple headband, purple gem and cuffs",
       build="chunky", skin="#EDBE9C", hair=("messy", "#1E1A1A", "#45353A"),
       expr="tough", eye="#B9772E", style="casual", top="#2E3140", shirt="#F2EEE6",
       collar="#F2EEE6", cuffs="#2E3140", pants="#343848", belt="#1A1C24",
       shoes="#F2EEE6", socks="#F2EEE6",
       headband={"color": "#9B5CF0", "trim": "#2E3140", "bow": False}),
    mk("p5-07", "Tomb Raider King", "Epic",
       "Relic thief - khaki explorer coat, tied hair, purple glowing relic sword",
       build="regular", skin="#E9BC98", hair=("ponytail", "#221A16", "#46342A"),
       expr="tough", eye="#C9962E", style="casual", top="#6B5A3E", shirt="#F2EAD8",
       collar="#F2EAD8", cuffs="#6B5A3E", pants="#4A4034", belt="#2A231C",
       shoes="#3A2E24", socks="#4A4034", coat="short", coat_inner="#9B5CF0",
       sword={"blade": "#D4C28A", "hilt": "#2A231C"}),
    mk("p5-08", "Sweet Home", "Legendary",
       "Monster-era survivor - charcoal short coat, messy hair, gold gem and cuffs",
       build="chunky", skin="#E6B896", hair=("messy", "#101014", "#3A3A4A"),
       expr="tough", eye="#B9772E", style="casual", top="#2A2E36", shirt="#E9E9EC",
       collar="#E9E9EC", cuffs="#2A2E36", pants="#2E323C", belt="#16181E",
       shoes="#17181D", socks="#2E323C", coat="short", coat_inner="#4A4F5C",
       glow={"strength": 3.2, "chest": True, "cuffs": True, "buckle": True}),
    mk("p5-09", "Noblesse", "Mythic",
       "Awakened noble - black long coat, crimson lining, red eyes, silver-streaked slick hair",
       build="regular", skin="#EAD5C8", hair=("slick", "#1A1A22", "#C9CED8"),
       expr="calm", eye="#C2382F", style="long_coat", top="#16161C", shirt="#E9E9EC",
       collar="#E9E9EC", cuffs="#16161C", pants="#16161C", belt="#0A0A0E",
       shoes="#101116", coat="long", coat_inner="#7A1F33", metal=0.5),

    # ---------------- p6: action / fantasy (10 cards) ----------------
    mk("p6-01", "Overgeared", "Rare",
       "Blacksmith gamer - leather brown work shirt, short brown hair, blue gem",
       build="chunky", skin="#EDBE9C", hair=("short", "#4A3428", None),
       eye="#3A2418", style="casual", top="#5A4636", shirt="#D9D2C4", collar="#D9D2C4",
       cuffs="#4A8BE0", pants="#3A3A42", belt="#1E1E24", shoes="#2A2622", socks="#D9D2C4",
       glow={"strength": 2.2, "chest": True, "cuffs": True, "buckle": True}),
    mk("p6-02", "The World After the Fall", "Rare",
       "Climber in a ruined world - slate long coat, messy black hair, blue gem and blue inner",
       build="regular", skin="#E9BC98", hair=("messy", "#14141A", "#3A4058"),
       eye="#5E7A94", style="long_coat", top="#262B38", shirt="#DCE3EF", collar="#DCE3EF",
       cuffs="#262B38", pants="#242834", belt="#12141A", shoes="#15171D",
       coat="long", coat_inner="#3F66B0",
       glow={"strength": 2.2, "chest": True, "cuffs": True, "buckle": True}),
    mk("p6-03", "Return of the Blossoming Blade", "Epic",
       "Blossoming Blade swordsman - pale lilac robe, tied black hair, purple sword",
       build="regular", skin="#F0C6A4", hair=("ponytail", "#111116", "#3A3A4A"),
       eye="#3A2418", style="school_gakuran", top="#EDE6F2", shirt="#FFFFFF",
       collar="#FFFFFF", cuffs="#9B5CF0", pants="#2A2438", belt="#17141D", shoes="#17141D",
       sword={"blade": "#D9DEE8", "hilt": "#2A2438"},
       glow={"strength": 3.0, "chest": False, "cuffs": True, "buckle": True}),
    mk("p6-04", "Nano Machine", "Epic",
       "Murim descendant with nanomachines - steel gakuran, violet eyes, glowing circlet",
       build="chunky", skin="#E9BC98", hair=("messy", "#14141A", "#4A3A8A"),
       expr="tough", eye="#9B5CF0", style="school_gakuran", top="#2A2C38", shirt="#E9E9EE",
       collar="#E9E9EE", cuffs="#2A2C38", pants="#2A2C38", belt="#14151A",
       shoes="#17181D", headband={"color": "#2A2C38", "trim": "#9B5CF0", "bow": False},
       glow={"strength": 2.8, "chest": False, "cuffs": True, "buckle": True}),
    mk("p6-05", "Lout of Count's Family", "Epic",
       "Trash noble turned hero - plum blazer and short coat, copper messy hair, purple gem",
       build="regular", skin="#F0C6A4", hair=("messy", "#8A3B22", "#C4622D"),
       eye="#3A2418", style="school_blazer", top="#3E2C4A", shirt="#F2EDF8",
       collar="#F2EDF8", cuffs="#F2EDF8", tie="#9B5CF0", pants="#2A2233",
       belt="#17131D", shoes="#1A1622", coat="short", coat_inner="#9B5CF0"),
    mk("p6-06", "Cheese in the Trap", "Legendary",
       "Model senior with two faces - cream blazer, short dark hair, gold tie and gem",
       build="regular", skin="#F0C6A4", hair=("short", "#2E211B", None),
       eye="#3A2418", style="school_blazer", top="#E9E4D8", shirt="#FFFFFF",
       collar="#FFFFFF", cuffs="#FFFFFF", tie="#F2B93B", pants="#3A4250",
       belt="#1E222B", shoes="#2A2622", socks="#F4F4F6"),
    mk("p6-07", "Eleceed", "Legendary",
       "Fast-handed cat lover - sky blue hoodie, messy brown hair, gold gem and cuffs",
       build="regular", skin="#EDBE9C", hair=("messy", "#3A2418", "#8A5A32"),
       eye="#B9772E", style="casual", top="#3E6FB0", shirt="#FFFFFF", collar="#FFFFFF",
       cuffs="#3E6FB0", pants="#3A4250", belt="#1E222B", shoes="#F2EEE6", socks="#F4F4F6"),
    mk("p6-08", "Weak Hero", "Legendary",
       "Quiet tactician - navy gakuran, short black hair, gold buttons and glow",
       build="slim", height=4.95, skin="#F0C6A4", hair=("short", "#14141A", None),
       eye="#3A2418", style="school_gakuran", top="#2A2E3E", shirt="#F2EEE6",
       collar="#F2EEE6", cuffs="#2A2E3E", pants="#232733", belt="#12141A",
       shoes="#17181D", metal=0.5, glow={"strength": 3.0, "chest": False, "cuffs": True, "buckle": True}),
    mk("p6-09", "Solo Leveling", "Mythic",
       "Shadow Hunter - dark long coat, spiky hair, back sword, red glow",
       build="chunky", skin="#E9C6AC", hair=("spiky", "#0C0D13", "#26375C"),
       expr="calm", eye="#3E86C8", lip="#8A5550", style="long_coat", top="#121826",
       shirt="#2C3A55", cuffs="#121826", pants="#171C2A", belt="#0C1018",
       shoes="#0B0E16", sole="#3A2530", coat="long", coat_inner="#3A2A33", metal=0.5,
       sword={"blade": "#B9C9DD", "hilt": "#10141E", "angle": 32},
       glow={"strength": 3.4, "chest": True, "cuffs": True, "buckle": True}),
    mk("p6-10", "Tower of God", "Mythic",
       "Irregular climbing the tower - black blazer and short coat, messy hair, golden eyes, red glow",
       build="regular", skin="#EDBE9C", hair=("messy", "#2A1D16", "#5A3B26"),
       expr="calm", eye="#C9962E", style="school_blazer", top="#17181E", shirt="#E9E9EC",
       collar="#E9E9EC", cuffs="#17181E", tie="#E0362F", pants="#17181E", belt="#0A0A0E",
       shoes="#101116", coat="short", coat_inner="#5A1F22",
       glow={"strength": 3.4, "chest": True, "cuffs": True, "buckle": True}),
]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(DEFAULT_OUT))
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    ids = [u["id"] for u in UNITS]
    assert len(ids) == len(set(ids)), "duplicate card ids"
    for u in UNITS:
        (out / f"{u['id']}.json").write_text(json.dumps(u, indent=2) + "\n", encoding="utf-8")
    print(f"WROTE {len(UNITS)} specs to {out}")


if __name__ == "__main__":
    main()
