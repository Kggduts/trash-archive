since r28000;

/***
 * preskillgrind.ash
 *
 * Automated pre-autoscend skill grinding for KoLmafia.
 * Plays Hardcore runs, perms skills in priority order, farms meat in aftercore,
 * and loops until autoscend's hard requirements (plus your priorities) are met.
 *
 * Requirements: KoLmafia r28925+, active account, no IOTMs needed.
 *
 * IMPORTANT NOTE ON CLASS ROTATION:
 *   Several of your priority skills require specific classes to learn them in-run.
 *   This script rotates classes automatically to hit each perm target.
 *   Run order:
 *     Run 1  -> Turtle Tamer   -> perm Amphibian Sympathy   (your priority #1)
 *     Run 2  -> Sauceror       -> perm Advanced Saucecrafting (your priority #2)
 *     Run 3  -> Any (Sauceror) -> learn from Gnomads, perm Torso Awaregness (your priority #3)
 *     Run 4  -> Sauceror       -> perm Saucestorm           (autoscend REQUIRED)
 *     Run 5  -> Pastamancer    -> perm Cannelloni Cocoon     (autoscend REQUIRED)
 *              ** AUTOSCEND IS NOW RUNNABLE **
 *     Run 6  -> Seal Clubber   -> perm Liver of Steel
 *     Run 7  -> Sauceror       -> perm Saucegeyser
 *     Run 8  -> Sauceror       -> perm Curse of Weaksauce
 *     Run 9  -> Pastamancer    -> perm Leash of Linguini
 *     Run 10 -> Accordion Thief-> perm The Ode to Booze
 *     Run 11 -> Sauceror       -> perm Saucemaven
 *     Run 12 -> Turtle Tamer   -> perm Stomach of Steel
 *              ** SMOOTH AUTOSCEND ACHIEVED **
 *
 * Usage: type "preskillgrind" in KoLmafia's gCLI.
 *
 * Source references: autoscend, KoLmafia RuntimeLibrary.java, auto_path_util.ash
 ***/


// ============================================================
//  CONFIGURATION
// ============================================================

boolean DEBUG_MODE      = false;   // set true for verbose logging
int MEAT_RESERVE        = 30000;   // meat we always keep in pocket
int AFTERCORE_FARM_GOAL = 200000;  // stop farming aftercore when meat reaches this
int SAFETY_LOOP_LIMIT   = 3000;    // maximum iterations per run to prevent infinite loops

// Moon signs by stat type - we pick based on the class we're playing
// Vole / Opossum / Marmot are the three Mysticality signs  (best for myst classes)
// Mongoose / Wallaby / Vole ...etc.  We use Vole for myst, Mongoose for muscle, Wallaby for moxie.
string MOON_MYST   = "Vole";
string MOON_MUSCLE = "Mongoose";
string MOON_MOXIE  = "Wallaby";


// ============================================================
//  RECORD: PERM TARGET
// ============================================================

record PermTarget {
    skill  sk;
    class  cl;
    string description;
    string moonsign;
};


// ============================================================
//  PERM TARGET LIST  (ordered priority)
// ============================================================

PermTarget[int] PERM_LIST;

void buildPermList() {
    int i = 0;

    // --- Your explicit priorities ---
    PERM_LIST[i] = new PermTarget(
        $skill[Amphibian Sympathy],
        $class[Turtle Tamer],
        "Amphibian Sympathy – familiar weight +5",
        MOON_MUSCLE
    ); i++;

    PERM_LIST[i] = new PermTarget(
        $skill[Advanced Saucecrafting],
        $class[Sauceror],
        "Advanced Saucecrafting – craft better potions",
        MOON_MYST
    ); i++;

    PERM_LIST[i] = new PermTarget(
        $skill[Torso Awaregness],
        $class[Sauceror],  // Gnomads: any class can learn it
        "Torso Awaregness – unlock shirt slot (Gnomads camp)",
        MOON_MYST
    ); i++;

    // --- autoscend HARD REQUIREMENTS (must have before running autoscend) ---
    PERM_LIST[i] = new PermTarget(
        $skill[Saucestorm],
        $class[Sauceror],
        "Saucestorm – REQUIRED by autoscend",
        MOON_MYST
    ); i++;

    PERM_LIST[i] = new PermTarget(
        $skill[Cannelloni Cocoon],
        $class[Pastamancer],
        "Cannelloni Cocoon – REQUIRED by autoscend (Pastamancer healing)",
        MOON_MYST
    ); i++;

    // --- autoscend strongly recommended ---
    PERM_LIST[i] = new PermTarget(
        $skill[Liver of Steel],
        $class[Seal Clubber],
        "Liver of Steel – +1 inebriety capacity",
        MOON_MUSCLE
    ); i++;

    PERM_LIST[i] = new PermTarget(
        $skill[Saucegeyser],
        $class[Sauceror],
        "Saucegeyser – powerful Sauceror combat skill",
        MOON_MYST
    ); i++;

    PERM_LIST[i] = new PermTarget(
        $skill[Curse of Weaksauce],
        $class[Sauceror],
        "Curse of Weaksauce – deleveling debuff",
        MOON_MYST
    ); i++;

    // --- Additional quality-of-life perms ---
    PERM_LIST[i] = new PermTarget(
        $skill[Leash of Linguini],
        $class[Pastamancer],
        "Leash of Linguini – familiar weight +5",
        MOON_MYST
    ); i++;

    PERM_LIST[i] = new PermTarget(
        $skill[The Ode to Booze],
        $class[Accordion Thief],
        "Ode to Booze – +1 adv per booze consumed",
        MOON_MOXIE
    ); i++;

    PERM_LIST[i] = new PermTarget(
        $skill[Saucemaven],
        $class[Sauceror],
        "Saucemaven – bonus adv from Sauceror pasta",
        MOON_MYST
    ); i++;

    PERM_LIST[i] = new PermTarget(
        $skill[Stomach of Steel],
        $class[Turtle Tamer],
        "Stomach of Steel – +1 fullness capacity",
        MOON_MUSCLE
    ); i++;
}

// Returns the next skill we need to perm, or $skill[none] if all done.
skill nextPermTarget() {
    foreach i, pt in PERM_LIST {
        if (!have_skill(pt.sk)) {
            return pt.sk;
        }
    }
    return $skill[none];
}

// Returns the class required to learn the next perm target.
class nextPermClass() {
    foreach i, pt in PERM_LIST {
        if (!have_skill(pt.sk)) {
            return pt.cl;
        }
    }
    return $class[none];
}

// Returns the moon sign to pick for the next perm target.
string nextPermMoon() {
    foreach i, pt in PERM_LIST {
        if (!have_skill(pt.sk)) {
            return pt.moonsign;
        }
    }
    return MOON_MYST;
}

boolean allHardReqsMet() {
    return have_skill($skill[Saucestorm]) && have_skill($skill[Cannelloni Cocoon]);
}

boolean allPermsDone() {
    return nextPermTarget() == $skill[none];
}


// ============================================================
//  LOGGING
// ============================================================

void log(string msg) {
    print("[PSG] " + msg, "blue");
}

void log_warn(string msg) {
    print("[PSG] WARNING: " + msg, "orange");
}

void log_err(string msg) {
    print("[PSG] ERROR: " + msg, "red");
}

void dbg(string msg) {
    if (DEBUG_MODE) print("[PSG-DBG] " + msg, "gray");
}


// ============================================================
//  UTILITY
// ============================================================

boolean questFinished(string q) {
    return get_property(q) == "finished";
}

boolean questStarted(string q) {
    string v = get_property(q);
    return v != "unstarted" && v != "";
}

int questStep(string q) {
    string v = get_property(q);
    if (v == "finished") return 999;
    if (v == "started")  return 1;
    if (v.starts_with("step")) return to_int(v.substring(4));
    return 0;
}

boolean inRun() {
    return in_hardcore() || in_softcore();
}

boolean inAftercore() {
    return get_property("kingLiberated").to_boolean();
}

int safeMeat() {
    return max(0, my_meat() - MEAT_RESERVE);
}

// Guild skill buy helper – uses the sequential skillid within that guild's buy page.
// These IDs come directly from autoscend's auto_path_util.ash source.
void guildBuy(int skillid, skill sk, int minLevel, int minMeat) {
    if (have_skill(sk)) return;
    if (my_level() < minLevel) return;
    if (my_meat() < MEAT_RESERVE + minMeat) return;
    visit_url("guild.php?action=buyskill&skillid=" + skillid, true);
    if (have_skill(sk)) {
        log("Bought skill: " + sk);
    }
}

// Gnomad camp skill buy (for Torso Awaregness, whichskill=12)
void gnomadBuy(int whichskill, skill sk, int minLevel, int minMeat) {
    if (have_skill(sk)) return;
    if (my_level() < minLevel) return;
    if (my_meat() < MEAT_RESERVE + minMeat) return;
    if (!get_property("gnasirProgress").to_boolean() && my_level() < 11) return;
    // Gnomads are unlocked after completing The Obligatory Pirate's Cove quest
    // or just adventuring enough. Try to visit.
    visit_url("gnomes.php?action=trainskill&whichskill=" + whichskill, true);
    if (have_skill(sk)) {
        log("Bought Gnomad skill: " + sk);
    }
}


// ============================================================
//  GUILD SKILL PURCHASING (per class)
//  IDs from autoscend's auto_path_util.ash (battle-tested)
// ============================================================

void buyClassSkills() {
    switch (my_class()) {

    case $class[Seal Clubber]:
        guildBuy(4,  $skill[Lunge Smack],         1, 800);
        guildBuy(8,  $skill[Fortitude of the Muskox], 1, 1500);
        guildBuy(28, $skill[Cold Shoulder],        3, 2500);
        guildBuy(29, $skill[Wrath of the Wolverine], 4, 5500);
        guildBuy(33, $skill[Club Foot],            8, 8000);
        guildBuy(35, $skill[Ire of the Orca],     10, 12000);
        guildBuy(14, $skill[Batter Up!],          11, 12000);
        // Liver of Steel: level 9, costs ~30k in guild
        guildBuy(11, $skill[Liver of Steel],       9, 30000);
        break;

    case $class[Turtle Tamer]:
        guildBuy(30, $skill[Blessing of the War Snapper], 2, 800);
        guildBuy(3,  $skill[Headbutt],             2, 1250);
        guildBuy(14, $skill[Amphibian Sympathy],   3, 1000);
        guildBuy(4,  $skill[Skin of the Leatherback], 2, 5000);
        guildBuy(9,  $skill[Empathy of the Newt],  8, 3500);
        guildBuy(15, $skill[Kneebutt],             7, 13000);
        guildBuy(31, $skill[Spiky Shell],          9, 12000);
        guildBuy(5,  $skill[Shieldbutt],          11, 9000);
        guildBuy(34, $skill[Butts of Steel],      11, 9000);
        guildBuy(28, $skill[Shell Up],             5, 11000);
        // Stomach of Steel: level 9 TT skill
        guildBuy(12, $skill[Stomach of Steel],     9, 30000);
        break;

    case $class[Pastamancer]:
        guildBuy(4,  $skill[Spaghetti Spear],      1, 800);
        guildBuy(3,  $skill[Macaroni Tornado],     1, 1250);
        guildBuy(7,  $skill[Cannelloni Cocoon],    2, 3000);
        guildBuy(5,  $skill[Entangling Noodles],   3, 2500);
        guildBuy(6,  $skill[Leash of Linguini],    3, 3000);
        guildBuy(8,  $skill[Tempuramancy],         4, 4000);
        guildBuy(9,  $skill[Stuffed Mortar Shell], 8, 8000);
        guildBuy(10, $skill[Cannelloni Cannon],    9, 10000);
        break;

    case $class[Sauceror]:
        guildBuy(4,  $skill[Expert Panhandling],   3, 1000);
        guildBuy(28, $skill[Inner Sauce],          4, 1000);
        guildBuy(7,  $skill[Elemental Saucesphere],4, 3000);
        guildBuy(5,  $skill[Saucestorm],           5, 4000);
        guildBuy(6,  $skill[Advanced Saucecrafting],5, 5000);
        guildBuy(27, $skill[Soul Saucery],         6, 2500);
        guildBuy(34, $skill[Curse of Weaksauce],  12, 20000);
        guildBuy(30, $skill[Itchy Curse Finger],   8, 12000);
        guildBuy(39, $skill[Saucemaven],          11, 20000);
        // Saucegeyser is a higher-level skill, buy when we can
        guildBuy(16, $skill[Saucegeyser],         11, 30000);
        break;

    case $class[Disco Bandit]:
        guildBuy(10, $skill[Overdeveloped Sense of Self Preservation], 2, 2100);
        guildBuy(14, $skill[Advanced Cocktailcrafting], 5, 2500);
        guildBuy(4,  $skill[Nimble Fingers],       6, 2500);
        guildBuy(6,  $skill[Mad Looting Skillz],   8, 7500);
        break;

    case $class[Accordion Thief]:
        guildBuy(4,  $skill[The Moxious Madrigal], 1, 400);
        guildBuy(7,  $skill[The Magical Mojomuscular Melody], 2, 1250);
        guildBuy(8,  $skill[The Power Ballad of the Arrowsmith], 4, 3500);
        guildBuy(5,  $skill[Accordion Bash],       4, 2000);
        // Ode to Booze: high-level AT skill
        guildBuy(11, $skill[The Ode to Booze],    11, 30000);
        break;
    }

    // Torso Awaregness from Gnomads – any class can learn this!
    // Gnomads are accessible once you're in the right zone (level 9+)
    if (my_level() >= 9 && !have_skill($skill[Torso Awaregness]) && my_meat() >= MEAT_RESERVE + 5000) {
        gnomadBuy(12, $skill[Torso Awaregness], 9, 5000);
    }
}


// ============================================================
//  HP / MP RECOVERY
// ============================================================

void recoverHP() {
    if (my_hp() > my_maxhp() * 0.4) return;

    // Free rest at campsite first
    if (my_hp() < my_maxhp() * 0.25) {
        cli_execute("rest");
        if (my_hp() > my_maxhp() * 0.5) return;
    }

    // Scroll of drastic healing
    if (item_amount($item[scroll of drastic healing]) > 0) {
        use(1, $item[scroll of drastic healing]);
        return;
    }
    // Doc Galaktik products (available NPC, soft only – can use in HC if in stock)
    foreach it in $items[Doc Galaktik's Homeopathic Elixir, Doc Galaktik's Restorative Balm,
                          Doc Galaktik's Pungent Unguent, Doc Galaktik's Ailment Ointment] {
        if (item_amount(it) > 0) {
            use(1, it);
            if (my_hp() > my_maxhp() * 0.5) return;
        }
    }
    // Last resort rest
    cli_execute("rest");
}

void recoverMP() {
    if (my_mp() >= 15) return;

    foreach it in $items[magical mystery juice, phonics down, Knob Goblin seltzer, soda water,
                          Mountain Stream soda, big rock] {
        if (item_amount(it) > 0) {
            use(1, it);
            if (my_mp() >= 15) return;
        }
    }
    cli_execute("rest");
}

void recover() {
    recoverHP();
    recoverMP();
}


// ============================================================
//  CONSUMPTION (eat / drink / spleen)
// ============================================================

// Returns number of free adventures we expect from one cast of a buff.
// Used to decide whether to eat now or wait.

void eatUp() {
    int space = fullness_limit() - my_fullness();
    if (space <= 0) return;

    // Cast Song of the Glorious Lunch if available (Accordion Thief perm / in-run skill)
    if (have_skill($skill[Song of the Glorious Lunch]) && have_effect($effect[Song of the Glorious Lunch]) == 0) {
        use_skill(1, $skill[Song of the Glorious Lunch]);
    }

    // Craft and eat Knob pasty (3 fullness, decent adv, always craftable with right ingredients)
    while (space >= 3 && creatable_amount($item[Knob pasty]) > 0) {
        create(1, $item[Knob pasty]);
        eat(1, $item[Knob pasty]);
        space -= 3;
    }

    // Eat pr0n chow mein (3 full, very good adv)
    if (space >= 3 && item_amount($item[pr0n chow mein]) > 0) {
        eat(1, $item[pr0n chow mein]);
        space -= 3;
    }

    // Gnocchetti di Nietzsche (craftable pasta, 5 full)
    while (space >= 5 && creatable_amount($item[Gnocchetti di Nietzsche]) > 0) {
        create(1, $item[Gnocchetti di Nietzsche]);
        eat(1, $item[Gnocchetti di Nietzsche]);
        space -= 5;
    }

    // Magical spaghetti (5 full, craftable)
    while (space >= 5 && creatable_amount($item[magical spaghetti]) > 0) {
        create(1, $item[magical spaghetti]);
        eat(1, $item[magical spaghetti]);
        space -= 5;
    }

    // Eat any quality food in inventory (high adv/fullness ratio)
    foreach it in $items[Hell ramen, cold hi mein, hot hi mein, spooky hi mein,
                          stinky hi mein, sleazy hi mein] {
        if (space >= 3 && item_amount(it) > 0) {
            eat(1, it);
            space -= 3;
        }
    }

    // Cheap filler from NPC stores (use coin-operated dispensary etc.)
    if (space >= 1 && item_amount($item[fortune cookie]) > 0) {
        int qty = min(space, item_amount($item[fortune cookie]));
        eat(qty, $item[fortune cookie]);
        space -= qty;
    }

    // Rock and roll legend – 1 full, moderate adv
    if (space >= 1 && item_amount($item[rock and roll legend]) > 0) {
        int qty = min(space, item_amount($item[rock and roll legend]));
        eat(qty, $item[rock and roll legend]);
        space -= qty;
    }

    // Aftercore: buy cheap food from mall if very cheap (>5 adv/full ratio items)
    if (space > 0 && can_interact() && safeMeat() > 10000) {
        // Crimbo cookie: 1 full
        int price = mall_price($item[Crimbo cookie]);
        if (price > 0 && price < 500) {
            buy(space, $item[Crimbo cookie], 500);
            int qty = min(space, item_amount($item[Crimbo cookie]));
            eat(qty, $item[Crimbo cookie]);
            space -= qty;
        }
    }
}

void drinkUp() {
    int space = inebriety_limit() - my_inebriety();
    if (space <= 0) return;

    // Cast Ode to Booze if we have it (adds +1 adv per drink)
    if (have_skill($skill[The Ode to Booze]) && have_effect($effect[Ode to Booze]) == 0) {
        use_skill(5, $skill[The Ode to Booze]);
    }

    // Drink anything we happen to have with good adv/drunk ratio
    foreach it in $items[bottle of Calcutta Emerald, bottle of Lieutenant Freeman,
                          bottle of Jorge Sinsonte, boxed champagne, bottle of rum,
                          bottle of whiskey, box of wine] {
        if (space >= to_int(it.inebriety) && item_amount(it) > 0 && to_int(it.inebriety) > 0) {
            drink(1, it);
            space = inebriety_limit() - my_inebriety();
        }
    }

    // Soda water (1 drunk, 3 adv) – cheap and available
    if (space >= 1 && item_amount($item[soda water]) > 0) {
        int qty = min(space, item_amount($item[soda water]));
        drink(qty, $item[soda water]);
        space = inebriety_limit() - my_inebriety();
    }

    // Knob Goblin liqueur (1 drunk)
    if (space >= 1 && item_amount($item[Knob Goblin liqueur]) > 0) {
        int qty = min(space, item_amount($item[Knob Goblin liqueur]));
        drink(qty, $item[Knob Goblin liqueur]);
        space = inebriety_limit() - my_inebriety();
    }

    // Aftercore mall
    if (space > 0 && can_interact() && safeMeat() > 15000) {
        int price = mall_price($item[boxed wine]);
        if (price > 0 && price < 1000) {
            buy(space, $item[boxed wine], 1000);
            int qty = min(space, item_amount($item[boxed wine]));
            drink(qty, $item[boxed wine]);
        }
    }
}

void spleenUp() {
    int space = spleen_limit() - my_spleen_use();
    if (space <= 0) return;

    foreach it in $items[tweak, Tweak, squamous powder, antimatter wad] {
        if (space >= 1 && item_amount(it) > 0 && to_int(it.spleen) > 0) {
            int qty = min(space, item_amount(it));
            chew(qty, it);
            space = spleen_limit() - my_spleen_use();
        }
    }
}

void consume() {
    eatUp();
    drinkUp();
    spleenUp();
}


// ============================================================
//  EQUIPMENT SETUP
// ============================================================

void gearForCombat() {
    // Use KoLmafia's maximizer for stat-appropriate gear.
    // -tie means don't break ties with extra purchases.
    string goal = "mysticality, spell damage -tie";
    switch (my_class()) {
        case $class[Seal Clubber]:
            goal = "muscle, weapon damage percent -tie"; break;
        case $class[Turtle Tamer]:
            goal = "muscle, familiar weight -tie"; break;
        case $class[Pastamancer]:
            goal = "mysticality, spell damage -tie"; break;
        case $class[Sauceror]:
            goal = "mysticality, spell damage -tie"; break;
        case $class[Disco Bandit]:
            goal = "moxie, item drop -tie"; break;
        case $class[Accordion Thief]:
            goal = "moxie, initiative -tie"; break;
    }
    maximize(goal, false);
}


// ============================================================
//  COMBAT MACRO
// ============================================================

// Sets a simple class-appropriate kill macro via KoLmafia properties.
// This replaces whatever macro was previously set.
void setupCombat() {
    string macro = "attack";
    switch (my_class()) {
        case $class[Sauceror]:
            if (have_skill($skill[Saucegeyser])) {
                macro = "skill Saucegeyser; skill Saucestorm; attack";
            } else if (have_skill($skill[Saucestorm])) {
                macro = "skill Saucestorm; attack";
            } else {
                macro = "skill Saucy Salve; attack";
            }
            break;
        case $class[Pastamancer]:
            if (have_skill($skill[Cannelloni Cannon])) {
                macro = "skill Cannelloni Cannon; attack";
            } else {
                macro = "skill Spaghetti Spear; attack";
            }
            break;
        case $class[Seal Clubber]:
            if (have_skill($skill[Lunge Smack])) {
                macro = "skill Lunge Smack; attack";
            } else {
                macro = "attack";
            }
            break;
        case $class[Turtle Tamer]:
            if (have_skill($skill[Headbutt])) {
                macro = "skill Headbutt; attack";
            } else {
                macro = "attack";
            }
            break;
        case $class[Accordion Thief]:
            macro = "attack";
            break;
        case $class[Disco Bandit]:
            macro = "attack";
            break;
    }
    set_property("defaultCombatScript", macro);
    dbg("Combat macro set: " + macro);
}


// ============================================================
//  SAFE ADVENTURE WRAPPER
// ============================================================

// Wraps adv1 with safety checks: recover, verify we have adventures, return bool.
boolean go(location loc) {
    if (my_adventures() <= 0) return false;
    recover();
    if (my_hp() == 0) {
        log_err("HP is zero, cannot adventure.");
        return false;
    }
    boolean result = adv1(loc, -1, "");
    dbg("Adventured at " + loc + " -> " + result);
    return result;
}


// ============================================================
//  POWER LEVELING
// ============================================================

// Adventures in the best available zone to gain stats until targetLevel.
void powerLevel(int targetLevel) {
    if (my_level() >= targetLevel) return;
    log("Power leveling to " + targetLevel + " (currently " + my_level() + ")...");

    location zone;
    if (my_level() < 4) {
        zone = $location[The Spooky Forest];
    } else if (my_level() < 6) {
        zone = $location[Cobb's Knob Barracks];
    } else if (my_level() < 8) {
        zone = $location[The Haunted Pantry];
    } else if (my_level() < 10) {
        zone = $location[The Penultimate Fantasy Airship];
    } else if (my_level() < 12) {
        zone = $location[The Castle in the Clouds in the Sky (Basement)];
    } else {
        zone = $location[The Castle in the Clouds in the Sky (Top Floor)];
    }

    go(zone);
}


// ============================================================
//  QUEST: TOOT ORIOLE  (mandatory first-day tutorial)
// ============================================================

void doTootOriole() {
    if (questFinished("questM05Toot")) return;
    log("Toot Oriole quest...");
    visit_url("tutorial.php?action=toot");
    // Use the letter you receive from the King
    if (item_amount($item[Letter From King Ralph XI]) > 0) {
        use(item_amount($item[Letter From King Ralph XI]), $item[Letter From King Ralph XI]);
    }
    cli_execute("refresh quests");
    if (item_amount($item[Pork Elf Goodies Sack]) > 0) {
        use(item_amount($item[Pork Elf Goodies Sack]), $item[Pork Elf Goodies Sack]);
    }
    council();
}


// ============================================================
//  QUEST: L2 – THE LARVA (Spooky Forest)
// ============================================================

boolean doL2() {
    if (questFinished("questL02Larva")) return false;
    if (!questStarted("questL02Larva")) {
        if (my_level() >= 2) { council(); return true; }
        return false;
    }
    if (item_amount($item[mosquito larva]) > 0) {
        council();
        return true;
    }
    log("L2: Searching for mosquito larva in Spooky Forest");
    go($location[The Spooky Forest]);
    return true;
}


// ============================================================
//  QUEST: L3 – THE TAVERN (cellar rats)
// ============================================================

boolean doL3() {
    if (questFinished("questL03Rat")) return false;
    if (!questStarted("questL03Rat")) {
        if (my_level() >= 3) { council(); return true; }
        return false;
    }
    log("L3: Clearing Tavern cellar");
    // KoLmafia knows how to navigate the cellar to find the faucet automatically.
    go($location[The Typical Tavern Cellar]);
    return true;
}


// ============================================================
//  QUEST: L4 – THE BOSS BAT
// ============================================================

boolean doL4() {
    if (questFinished("questL04Bat")) return false;
    if (!questStarted("questL04Bat")) {
        if (my_level() >= 4) { council(); return true; }
        return false;
    }
    log("L4: Boss Bat");

    // Craft sonar-in-a-biscuit (opens bat lair levels) from bat wing + Knob mushroom
    if (item_amount($item[sonar-in-a-biscuit]) == 0 && creatable_amount($item[sonar-in-a-biscuit]) > 0) {
        create(3, $item[sonar-in-a-biscuit]);
    }
    if (item_amount($item[sonar-in-a-biscuit]) > 0) {
        use(item_amount($item[sonar-in-a-biscuit]), $item[sonar-in-a-biscuit]);
    }

    int step = questStep("questL04Bat");
    if (step <= 1) {
        go($location[The Bat Hole Entrance]);
    } else if (step == 2) {
        go($location[Guano Junction]);
    } else if (step == 3) {
        go($location[The Batrat and Ratbat Burrow]);
    } else {
        go($location[The Boss Bat's Lair]);
    }
    return true;
}


// ============================================================
//  QUEST: L5 – COBB'S KNOB KING (questL05Goblin)
// ============================================================

boolean doL5() {
    if (questFinished("questL05Goblin")) return false;
    if (!questStarted("questL05Goblin")) {
        if (my_level() >= 5) { council(); return true; }
        return false;
    }
    log("L5: Cobb's Knob King");

    // Need Cobb's Knob map (from council) + encryption key (from knob sausage trade)
    if (item_amount($item[Cobb's Knob map]) == 0 && item_amount($item[encrypted Cobb's Knob map]) > 0) {
        if (item_amount($item[Knob Goblin encryption key]) > 0) {
            create(1, $item[Cobb's Knob map]);
        }
    }
    if (item_amount($item[Cobb's Knob map]) > 0) {
        use(1, $item[Cobb's Knob map]);
    }

    int step = questStep("questL05Goblin");
    if (step <= 1) {
        go($location[Cobb's Knob Barracks]);
    } else {
        go($location[Cobb's Knob Throne Room]);
    }
    return true;
}


// ============================================================
//  QUEST: L6 – FRIARS' GATE (questL06Friar) – 3 dark forest zones
// ============================================================

boolean doL6() {
    if (questFinished("questL06Friar")) return false;
    if (!questStarted("questL06Friar")) {
        if (my_level() >= 6) { council(); return true; }
        return false;
    }
    log("L6: Dark Elbow / Heart / Neck of the Woods");

    // Need to adventure in all three Dark Forest zones and collect items
    // Then bring them to the Friars at friars.php
    boolean elbow_done  = $location[The Dark Elbow of the Woods].turns_spent  > 0;
    boolean heart_done  = $location[The Dark Heart of the Woods].turns_spent  > 0;
    boolean neck_done   = $location[The Dark Neck of the Woods].turns_spent   > 0;

    // Visit Friars first to start quest properly
    if ($location[The Dark Elbow of the Woods].turns_spent == 0) {
        visit_url("friars.php?action=friars&pwd");
    }

    if (!elbow_done) {
        go($location[The Dark Elbow of the Woods]);
        return true;
    }
    if (!heart_done) {
        go($location[The Dark Heart of the Woods]);
        return true;
    }
    if (!neck_done) {
        go($location[The Dark Neck of the Woods]);
        return true;
    }

    // All three done: turn in at Friars
    visit_url("friars.php?action=ritual&pwd");
    cli_execute("refresh quests");
    return true;
}


// ============================================================
//  QUEST: L7 – HIDDEN TEMPLE (unlocks via Spooky Forest)
// ============================================================

boolean doL7() {
    if (get_property("hiddenTempleUnlocked").to_boolean()) return false;

    // Need Spooky Temple map + Spooky Sapling + Spooky-Gro Fertilizer
    // These all come from Spooky Forest choice adventures.
    boolean hasMap  = item_amount($item[Spooky Temple map]) > 0;
    boolean hasSap  = item_amount($item[Spooky Sapling]) > 0;
    boolean hasFert = item_amount($item[Spooky-Gro Fertilizer]) > 0;

    if (!hasMap || !hasSap || !hasFert) {
        dbg("L7: Getting Spooky Forest temple items (map=" + hasMap + " sapling=" + hasSap + " fert=" + hasFert + ")");
        go($location[The Spooky Forest]);
        return true;
    }

    // Use the map to unlock
    if (hasMap && hasSap && hasFert) {
        use(1, $item[Spooky Temple map]);
    }

    return false;
}


// ============================================================
//  QUEST: L8 – THE TRAPPER (Mt. McLargeHuge)
// ============================================================

boolean doL8() {
    if (questFinished("questL08Trapper")) return false;
    if (!questStarted("questL08Trapper")) {
        if (my_level() >= 8) { council(); return true; }
        return false;
    }
    log("L8: Trapper");

    int step = questStep("questL08Trapper");

    // Phase 1: get 3 yeti furs + 3 goat cheeses → give to Trapper
    int furs   = item_amount($item[yeti fur]);
    int cheese = item_amount($item[goat cheese]);

    if (furs < 3) {
        go($location[Mist-shrouded Peak]);
        return true;
    }
    if (cheese < 3) {
        go($location[The Goatlet]);
        return true;
    }

    // Turn them in to Trapper
    if (step == 1 && furs >= 3 && cheese >= 3) {
        visit_url("place.php?whichplace=mclargehuge&action=trapper");
        cli_execute("refresh quests");
        return true;
    }

    // Phase 2: get ore from the mine, then turn in
    if (step == 2) {
        go($location[Itznotyerzitz Mine]);
        return true;
    }

    // Phase 3: fight the Trapper's quarry (Groar the Abominable)
    go($location[Mist-shrouded Peak]);
    return true;
}


// ============================================================
//  QUEST: L9 – THE GIANT (Airship + Castle)
// ============================================================

boolean doL9() {
    if (questFinished("questL09Topping")) return false;
    if (!questStarted("questL09Topping")) {
        if (my_level() >= 9) { council(); return true; }
        return false;
    }
    log("L9: Castle");

    int step = questStep("questL09Topping");

    // Need to adventure on Airship until we get the S.O.C.K. (unlocks castle basement)
    if (item_amount($item[S.O.C.K.]) == 0 && step <= 1) {
        go($location[The Penultimate Fantasy Airship]);
        return true;
    }

    // Castle – work upward through floors
    if (step <= 2) {
        go($location[The Castle in the Clouds in the Sky (Basement)]);
        return true;
    }
    if (step == 3) {
        go($location[The Castle in the Clouds in the Sky (Ground Floor)]);
        return true;
    }
    // Top floor
    go($location[The Castle in the Clouds in the Sky (Top Floor)]);
    return true;
}


// ============================================================
//  QUEST: L10 – GARBAGE / PALINDOME (questL10Garbage)
// ============================================================

boolean doL10() {
    if (questFinished("questL10Garbage") && questFinished("questL11Palindome")) return false;
    if (!questStarted("questL10Garbage") && !questStarted("questL11Palindome")) {
        if (my_level() >= 10) { council(); return true; }
        return false;
    }

    // Twin Peak (A-Boo Peak / Oil Peak / Camp Logging Camp) for L10
    if (!questFinished("questL10Garbage") && questStarted("questL10Garbage")) {
        log("L10: Garbage areas");
        // These areas give items needed for the L10 quest
        if ($location[A-Boo Peak].turns_spent < 11) {
            go($location[A-Boo Peak]);
            return true;
        }
        if ($location[Oil Peak].turns_spent < 11) {
            go($location[Oil Peak]);
            return true;
        }
        if ($location[Camp Logging Camp].turns_spent < 11) {
            go($location[Camp Logging Camp]);
            return true;
        }
        go($location[The Smut Orc Logging Camp]);
        return true;
    }

    // Palindome
    if (!questFinished("questL11Palindome") && questStarted("questL11Palindome")) {
        log("L10/11: Palindome");
        // Need photographs for quest: Copperhead Club gives items
        if (item_amount($item[photograph of a dog]) == 0 ||
            item_amount($item[photograph of a red nugget]) == 0 ||
            item_amount($item[photograph of God]) == 0 ||
            item_amount($item[photograph of an ostrich egg]) == 0) {
            go($location[The Copperhead Club]);
            return true;
        }
        go($location[Inside the Palindome]);
        return true;
    }

    return false;
}


// ============================================================
//  QUEST: L11 – DESERT + MACGUFFIN (questL11MacGuffin)
//  This is a meta-quest covering desert, pyramid, manor, and hidden city
// ============================================================

boolean doL11() {
    // L11 is a family of subquests: Desert, Pyramid, Manor (Spookyraven),
    // Hidden Temple/City, and the Palindome (handled in L10 above).
    // We focus on the path to get the MacGuffin.

    if (questFinished("questL11MacGuffin")) return false;
    if (!questStarted("questL11MacGuffin")) {
        if (my_level() >= 11) { council(); return true; }
        return false;
    }
    log("L11: MacGuffin / Desert");

    // Desert: need to collect 15 worm-riding manual pages → combine → get drum machine
    int pages = item_amount($item[worm-riding manual page]);
    if (pages < 15 && item_amount($item[worm-riding manual]) == 0 && item_amount($item[drum machine]) == 0) {
        go($location[The Arid, Extra-Dry Desert]);
        return true;
    }
    if (pages >= 15 && item_amount($item[worm-riding manual]) == 0) {
        use(pages, $item[worm-riding manual page]);
    }

    // Trade manual for drum machine at Gnasir's
    if (item_amount($item[worm-riding manual]) > 0 && item_amount($item[drum machine]) == 0) {
        // Gnasir also needs desert pages; visit him
        visit_url("place.php?whichplace=desertbeach&action=db_gnasir");
        return true;
    }

    // Use drum machine to enter the Oasis
    if (item_amount($item[drum machine]) > 0) {
        use(1, $item[drum machine]);
        go($location[The Oasis]);
        return true;
    }

    // Manor (Spookyraven) – work through haunted zones
    if (!questFinished("questL11Manor")) {
        if ($location[The Haunted Wine Cellar].turns_spent < 5) {
            go($location[The Haunted Wine Cellar]);
            return true;
        }
        if ($location[The Haunted Laundry Room].turns_spent < 5) {
            go($location[The Haunted Laundry Room]);
            return true;
        }
        go($location[The Haunted Ballroom]);
        return true;
    }

    // Hidden City (Pyramid etc.)
    if (!questFinished("questL11Worship")) {
        go($location[The Hidden Temple]);
        return true;
    }

    return false;
}


// ============================================================
//  QUEST: L12 – ISLAND WAR (questL12War / questL12HippyFrat)
// ============================================================

boolean doL12() {
    if (questFinished("questL12War")) return false;
    if (!questStarted("questL12War") && !questStarted("questL12HippyFrat")) {
        if (my_level() >= 12) { council(); return true; }
        return false;
    }
    log("L12: Island War");

    // Strategy: fight for the Fratboys side (easier for mysticality classes).
    // Need Frat Warrior Fatigues disguise to infiltrate Hippy Camp.
    boolean hasFatiguess = have_outfit("Frat Warrior Fatigues");

    if (!hasFatiguess) {
        // Get disguise items by adventuring in Hippy Camp normally
        go($location[Hippy Camp]);
        return true;
    }

    int step = questStep("questL12War");
    if (step <= 1) {
        // Start the war
        go($location[The Orcish Frat House (In Disguise)]);
        return true;
    }

    // War in progress – farm kills (200 kills ends the war)
    int hippyKills = get_property("hippiesDefeated").to_int();
    int fratKills  = get_property("fratboysDefeated").to_int();

    if (fratKills < 1000) {
        go($location[The Battlefield (Frat Uniform)]);
    } else {
        go($location[The Battlefield (Hippy Uniform)]);
    }
    return true;
}


// ============================================================
//  QUEST: L13 – NAUGHTY SORCERESS TOWER (questL13Final)
// ============================================================

boolean doL13() {
    if (questFinished("questL13Final")) return false;
    if (!questStarted("questL13Final")) {
        if (my_level() >= 13) { council(); return true; }
        return false;
    }
    log("L13: NS Tower");

    // Need three "hero keys": Boris's Key, Jarlsberg's Key, Sneaky Pete's Key
    // OR Fat Loot Tokens (from Daily Dungeon).
    // Also need: Star Key (from stars+lines) and Digital Key (from 8-Bit Realm).

    // Get star key ingredients
    if (item_amount($item[star]) < 8 || item_amount($item[line]) < 7) {
        if (!contains_text(get_property("nsTowerDoorKeysUsed"), "star key")) {
            go($location[The Hole in the Sky]);
            return true;
        }
    }
    // Craft star key
    if (item_amount($item[star]) >= 8 && item_amount($item[line]) >= 7 &&
        item_amount($item[Richard's Star Key]) == 0 &&
        !contains_text(get_property("nsTowerDoorKeysUsed"), "star key")) {
        create(1, $item[Richard's Star Key]);
    }

    // Digital key: need 10,000 points in 8-Bit Realm
    if (item_amount($item[digital key]) == 0 &&
        !contains_text(get_property("nsTowerDoorKeysUsed"), "digital key")) {
        if (get_property("8BitScore").to_int() < 10000) {
            go($location[8-Bit Realm]);
            return true;
        }
    }

    // Hero keys / Fat Loot Tokens via Daily Dungeon
    int tokens = item_amount($item[Fat Loot Token]);
    foreach it in $items[Boris's Key, Jarlsberg's Key, Sneaky Pete's Key] {
        if (item_amount(it) > 0) tokens++;
    }
    if (tokens < 3 && !get_property("dailyDungeonDone").to_boolean()) {
        cli_execute("adventure * The Daily Dungeon");
        return true;
    }

    // Enter the Tower
    go($location[Naughty Sorceress' Tower]);
    return true;
}


// ============================================================
//  MAIN RUN LOOP  – called repeatedly each session
// ============================================================

// Runs one tick of quest progression. Returns true if something was done.
boolean questTick() {
    recover();
    if (my_adventures() <= 0) return false;

    buyClassSkills();

    // Toot Oriole (mandatory on day 1)
    doTootOriole();

    // Hidden Temple unlock (passive benefit throughout)
    if (!get_property("hiddenTempleUnlocked").to_boolean()) {
        if (doL7()) return true;
    }

    // L2 first: larva unlocks more council quests and gives you a familiar
    if (!questFinished("questL02Larva")) {
        if (my_level() >= 2 || doL2()) return true;
        powerLevel(2); return true;
    }

    // L3 – Tavern rats
    if (my_level() >= 3) {
        if (!questFinished("questL03Rat") && doL3()) return true;
    }

    // L4 – Boss Bat
    if (my_level() >= 4) {
        if (!questFinished("questL04Bat") && doL4()) return true;
    }

    // L5 – Cobb's Knob
    if (my_level() >= 5) {
        if (!questFinished("questL05Goblin") && doL5()) return true;
    }

    // L6 – Friars
    if (my_level() >= 6) {
        if (!questFinished("questL06Friar") && doL6()) return true;
    }

    // L8 – Trapper
    if (my_level() >= 8) {
        if (!questFinished("questL08Trapper") && doL8()) return true;
    }

    // L9 – Castle
    if (my_level() >= 9) {
        if (!questFinished("questL09Topping") && doL9()) return true;
    }

    // L10 – Garbage / Palindome
    if (my_level() >= 10) {
        if (doL10()) return true;
    }

    // L11 – MacGuffin / Desert
    if (my_level() >= 11) {
        if (!questFinished("questL11MacGuffin") && doL11()) return true;
    }

    // L12 – Island War
    if (my_level() >= 12) {
        if (doL12()) return true;
    }

    // L13 – NS Tower
    if (my_level() >= 13) {
        if (!questFinished("questL13Final") && doL13()) return true;
    }

    // Nothing queued: power level to unlock the next quest
    int needed = 2;
    if (!questFinished("questL03Rat"))     needed = 3;
    else if (!questFinished("questL04Bat"))needed = 4;
    else if (!questFinished("questL05Goblin")) needed = 5;
    else if (!questFinished("questL06Friar")) needed = 6;
    else if (!questFinished("questL08Trapper")) needed = 8;
    else if (!questFinished("questL09Topping")) needed = 9;
    else if (!questFinished("questL10Garbage")) needed = 10;
    else if (!questFinished("questL11MacGuffin")) needed = 11;
    else if (!questFinished("questL12War")) needed = 12;
    else needed = 13;

    powerLevel(needed);
    return true;
}

// Runs the full current ascension until NS is defeated (or we run out of adventures).
void playRun() {
    log("--- Starting run loop (day " + my_daycount() + ", level " + my_level() +
        ", adv " + my_adventures() + ") ---");

    setupCombat();
    gearForCombat();

    // Seed adventures if we have almost none
    if (my_adventures() < 5) {
        consume();
    }

    int iterations = 0;
    while (my_adventures() > 0 && iterations < SAFETY_LOOP_LIMIT) {
        iterations++;

        // Top off consumption periodically
        if (my_adventures() < 15) {
            consume();
            if (my_adventures() == 0) break;
        }

        // If king is liberated, we're done for this run
        if (inAftercore()) {
            log("King liberated – run complete!");
            break;
        }

        if (!questTick()) {
            log("questTick returned false – possibly out of relevant actions.");
            break;
        }
    }

    if (iterations >= SAFETY_LOOP_LIMIT) {
        log_warn("Hit safety loop limit (" + SAFETY_LOOP_LIMIT + "). Stopping for today.");
    }
}


// ============================================================
//  AFTERCORE: PERM SKILL + FARM MEAT
// ============================================================

void permCurrentTarget() {
    skill sk = nextPermTarget();
    if (sk == $skill[none]) {
        log("No perm target found – all done!");
        return;
    }

    if (!have_skill(sk)) {
        log_warn("Cannot perm " + sk + " – you did not learn it this run! " +
                 "This usually means the class-specific guild was inaccessible or you ran out of meat/adventures.");
        log_warn("The script will still try to re-ascend. You may need to manually perm a skill.");
        return;
    }

    log("Perming: " + sk);
    // KoLmafia perm command: uses the Astral Boutique after beating NS
    cli_execute("perm " + sk);

    if (have_skill(sk)) {
        log("Successfully permed: " + sk);
    } else {
        log_warn("Perm command ran but have_skill() still returns false. Check manually.");
    }
}

void farmMeatAftercore() {
    if (!inAftercore()) return;
    if (my_adventures() <= 0) { consume(); }
    if (my_meat() >= AFTERCORE_FARM_GOAL) {
        log("Meat goal already reached (" + my_meat() + " meat). Skipping farming.");
        return;
    }

    log("Farming meat in aftercore (goal: " + AFTERCORE_FARM_GOAL + ")...");
    maximize("meat drop -tie", false);

    while (my_adventures() > 0 && my_meat() < AFTERCORE_FARM_GOAL) {
        recover();
        // Best HC aftercore farming: Cobb's Knob Treasury
        go($location[Cobb's Knob Treasury]);
        if (my_adventures() < 5) consume();
    }

    log("Aftercore farming done. Meat: " + my_meat());
}


// ============================================================
//  RE-ASCENSION
// ============================================================

void doAscend() {
    skill  sk   = nextPermTarget();
    class  cl   = nextPermClass();
    string moon = nextPermMoon();

    if (sk == $skill[none] || cl == $class[none]) {
        log("No more perm targets – not ascending.");
        return;
    }

    log("Ascending as " + cl + " (Hardcore, " + moon + " sign) to perm " + sk);

    // KoLmafia CLI ascend command syntax:
    // ascend <class> <path> <lifestyle> <moonsign>
    // where path is "nopath" for No-path / Standard.
    string cmd = "ascend " + to_string(cl) + " nopath hardcore " + moon;
    log("Running: " + cmd);
    cli_execute(cmd);

    // After ascending, refresh to verify we're in a new run
    cli_execute("refresh all");

    if (inRun()) {
        log("New run started successfully as " + my_class() + ".");
    } else {
        log_warn("cli ascend command ran, but we don't appear to be in a run. " +
                 "You may need to manually navigate Valhalla / confirm ascension.");
    }
}


// ============================================================
//  READINESS REPORT
// ============================================================

void printStatus() {
    print_html("<b style='font-size:14px'>── preskillgrind status ──</b>");
    print_html("KoLmafia revision: r" + get_revision());
    print_html("Ascensions completed: " + my_ascensions());
    print_html("Current meat: " + my_meat());
    if (inRun()) {
        print_html("Currently in: Hardcore run as " + my_class() +
                   " | Level " + my_level() + " | " + my_adventures() + " adv");
    } else if (inAftercore()) {
        print_html("Currently: Aftercore (King liberated)");
    } else {
        print_html("Currently: Between runs");
    }

    print_html("<br><b>Perm progress:</b>");
    foreach i, pt in PERM_LIST {
        string tick = have_skill(pt.sk) ? "<font color='green'>✓</font>" : "<font color='red'>✗</font>";
        print_html(tick + " " + pt.description);
    }
    print_html("");

    if (allPermsDone()) {
        print_html("<font color='green'><b>✓ ALL DONE – install autoscend and run it!</b></font>");
        print_html("  Install: <code>git checkout loathers/autoscend</code>");
        print_html("  Run:     type <code>autoscend</code> in gCLI");
    } else if (allHardReqsMet()) {
        print_html("<font color='#a0c040'><b>★ autoscend minimum requirements met (Saucestorm + Cannelloni Cocoon).</b></font>");
        print_html("<font color='#a0c040'>You can run autoscend now, or continue for smoother runs.</font>");
        skill next = nextPermTarget();
        print_html("Next perm target: <b>" + next + "</b> (play as " + nextPermClass() + ")");
    } else {
        skill next = nextPermTarget();
        print_html("Next perm target: <b>" + next + "</b> (play as " + nextPermClass() + ")");
        print_html("<font color='orange'>autoscend hard requirements NOT yet met. Need: Saucestorm + Cannelloni Cocoon.</font>");
    }
}


// ============================================================
//  MAIN ENTRY POINT
// ============================================================

void main() {
    buildPermList();
    printStatus();

    if (allPermsDone()) {
        log("All target skills already permed! You are ready for autoscend.");
        log("Install with:  git checkout loathers/autoscend");
        log("Then run:      autoscend");
        return;
    }

    // Sanity check: KoLmafia version
    if (get_revision() < 28000) {
        abort("KoLmafia is too old (r" + get_revision() + "). Update to at least r28000.");
    }

    log("Starting preskillgrind loop. Target: " + count(PERM_LIST) + " perms total.");

    int loopCount = 0;
    int maxLoops  = 30; // hard safety cap on outer loop

    while (!allPermsDone() && loopCount < maxLoops) {
        loopCount++;
        log("=== Outer loop iteration " + loopCount + " | Ascensions: " + my_ascensions() + " ===");

        if (inRun()) {
            // ----- We are mid-run: keep playing -----
            playRun();

            if (inAftercore()) {
                // Run just completed this session
                permCurrentTarget();
                farmMeatAftercore();

                if (!allPermsDone()) {
                    doAscend();
                }
            } else {
                // Run not yet complete (ran out of adventures today)
                log("Out of adventures for today. Stopping until next rollover.");
                log("Re-run this script after rollover to continue.");
                break;
            }

        } else if (inAftercore()) {
            // ----- Aftercore but haven't permed/ascended yet -----
            permCurrentTarget();
            farmMeatAftercore();

            if (!allPermsDone()) {
                doAscend();
            }

        } else {
            // ----- Between runs: ascend into the next one -----
            if (my_adventures() > 0) {
                // Farm meat before ascending (we have adventures outside a run)
                maximize("meat drop -tie", false);
                while (my_adventures() > 0 && my_meat() < AFTERCORE_FARM_GOAL) {
                    go($location[Cobb's Knob Treasury]);
                }
            }

            doAscend();

            // If ascend worked, next iteration starts the run
        }

        printStatus();
    }

    // Final report
    if (allPermsDone()) {
        print_html("<h2 style='color:green'>🎉 preskillgrind complete!</h2>");
        print_html("All required skills are permed. Ready for autoscend!");
        print_html("Install: <code>git checkout loathers/autoscend</code>");
        print_html("Then type <code>autoscend</code> in the gCLI.");
    } else if (allHardReqsMet()) {
        print_html("<b style='color:#a0c040'>autoscend minimum requirements met.</b>");
        print_html("You can run autoscend now, or re-run preskillgrind to continue quality-of-life perms.");
    } else {
        log_warn("Script stopped before all perms complete. Re-run after rollover, or check manually.");
    }
}
