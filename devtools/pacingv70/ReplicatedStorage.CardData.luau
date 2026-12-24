-- CardData.lua - final card data for Steal a Manhwa Pack. Plain data only; no functions.

local CardData = {}

-- Cards: 55 total, in pack order. income is coins per second.
CardData.cards = {
	-- Pack p1: Newsstand Pack (Zone 1)
	{ id = "p1-01", name = "The Sound of Your Heart", rarity = "Common", income = 1, genre = "Comedy" },
	{ id = "p1-02", name = "Seasons of Blossom", rarity = "Common", income = 1, genre = "Romance" },
	{ id = "p1-03", name = "A Good Day to be a Dog", rarity = "Common", income = 1, genre = "Rom-Com" },
	{ id = "p1-04", name = "Nevertheless", rarity = "Rare", income = 1.5, genre = "Romance" },
	{ id = "p1-05", name = "Our Beloved Summer", rarity = "Rare", income = 1.5, genre = "Rom-Com" },
	{ id = "p1-06", name = "See You in My 19th Life", rarity = "Epic", income = 3, genre = "Romance" },
	{ id = "p1-07", name = "My ID is Gangnam Beauty!", rarity = "Epic", income = 3, genre = "Drama" },
	{ id = "p1-08", name = "Yumi's Cells", rarity = "Legendary", income = 7, genre = "Slice of Life" },
	{ id = "p1-09", name = "Lookism", rarity = "Mythic", income = 15, genre = "Drama" },
	-- Pack p2: Bookstore Pack (Zone 2)
	{ id = "p2-01", name = "Positively Yours", rarity = "Common", income = 1, genre = "Romance" },
	{ id = "p2-02", name = "Winter Woods", rarity = "Common", income = 1, genre = "Fantasy Drama" },
	{ id = "p2-03", name = "Whale Star: The Gyeongseong Mermaid", rarity = "Common", income = 1, genre = "Historical Drama" },
	{ id = "p2-04", name = "Your Throne", rarity = "Rare", income = 1.5, genre = "Fantasy" },
	{ id = "p2-05", name = "Why Raeliana Ended Up at the Duke's Mansion", rarity = "Rare", income = 1.5, genre = "Fantasy Romance" },
	{ id = "p2-06", name = "Who Made Me a Princess", rarity = "Epic", income = 3, genre = "Fantasy Romance" },
	{ id = "p2-07", name = "Villains Are Destined to Die", rarity = "Epic", income = 3, genre = "Fantasy Romance" },
	{ id = "p2-08", name = "The Remarried Empress", rarity = "Legendary", income = 7, genre = "Fantasy Romance" },
	{ id = "p2-09", name = "Omniscient Reader", rarity = "Mythic", income = 15, genre = "Action Fantasy" },
	-- Pack p3: Print Run Pack (Zone 3)
	{ id = "p3-01", name = "Orange Marmalade", rarity = "Common", income = 1, genre = "Vampire Romance" },
	{ id = "p3-02", name = "Super Secret", rarity = "Common", income = 1, genre = "Romance" },
	{ id = "p3-03", name = "Spirit Fingers", rarity = "Common", income = 1, genre = "Slice of Life" },
	{ id = "p3-04", name = "Teenage Mercenary", rarity = "Rare", income = 1.5, genre = "Action" },
	{ id = "p3-05", name = "Burning Effect", rarity = "Rare", income = 1.5, genre = "Dystopian Action" },
	{ id = "p3-06", name = "GOSU", rarity = "Epic", income = 3, genre = "Martial Arts" },
	{ id = "p3-07", name = "Hardcore Leveling Warrior", rarity = "Epic", income = 3, genre = "Action Fantasy" },
	{ id = "p3-08", name = "The Breaker", rarity = "Legendary", income = 7, genre = "Martial Arts" },
	{ id = "p3-09", name = "The God of High School", rarity = "Mythic", income = 15, genre = "Action" },
	-- Pack p4: Studio Pack (Zone 4)
	{ id = "p4-01", name = "Daytime Star", rarity = "Common", income = 1, genre = "Romance Drama" },
	{ id = "p4-02", name = "Operation: True Love", rarity = "Common", income = 1, genre = "Rom-Com" },
	{ id = "p4-03", name = "Romance 101", rarity = "Common", income = 1, genre = "Rom-Com" },
	{ id = "p4-04", name = "Something About Us", rarity = "Rare", income = 1.5, genre = "Romance" },
	{ id = "p4-05", name = "The Girl Downstairs", rarity = "Rare", income = 1.5, genre = "Drama" },
	{ id = "p4-06", name = "What's Wrong with Secretary Kim?", rarity = "Epic", income = 3, genre = "Rom-Com" },
	{ id = "p4-07", name = "Misaeng: Incomplete Life", rarity = "Epic", income = 3, genre = "Workplace Drama" },
	{ id = "p4-08", name = "A Business Proposal", rarity = "Legendary", income = 7, genre = "Rom-Com" },
	{ id = "p4-09", name = "True Beauty", rarity = "Mythic", income = 15, genre = "Romance" },
	-- Pack p5: Archive Pack (Zone 5)
	{ id = "p5-01", name = "Ghost Teller", rarity = "Common", income = 1, genre = "Horror" },
	{ id = "p5-02", name = "Days of Hana", rarity = "Common", income = 1, genre = "Werewolf Romance" },
	{ id = "p5-03", name = "Refund High School", rarity = "Common", income = 1, genre = "Fantasy" },
	{ id = "p5-04", name = "Bastard", rarity = "Rare", income = 1.5, genre = "Thriller" },
	{ id = "p5-05", name = "Pyramid Game", rarity = "Rare", income = 1.5, genre = "Psychological Drama" },
	{ id = "p5-06", name = "The Uncanny Counter", rarity = "Epic", income = 3, genre = "Urban Fantasy" },
	{ id = "p5-07", name = "Tomb Raider King", rarity = "Epic", income = 3, genre = "Action Fantasy" },
	{ id = "p5-08", name = "Sweet Home", rarity = "Legendary", income = 7, genre = "Horror" },
	{ id = "p5-09", name = "Noblesse", rarity = "Mythic", income = 15, genre = "Action" },
	-- Pack p6: Finale Pack (Zone 6)
	{ id = "p6-01", name = "Overgeared", rarity = "Rare", income = 1.5, genre = "Fantasy" },
	{ id = "p6-02", name = "The World After the Fall", rarity = "Rare", income = 1.5, genre = "Action Fantasy" },
	{ id = "p6-03", name = "Return of the Blossoming Blade", rarity = "Epic", income = 3, genre = "Murim Action" },
	{ id = "p6-04", name = "Nano Machine", rarity = "Epic", income = 3, genre = "Murim Sci-Fi" },
	{ id = "p6-05", name = "Lout of Count's Family", rarity = "Epic", income = 3, genre = "Fantasy" },
	{ id = "p6-06", name = "Cheese in the Trap", rarity = "Legendary", income = 7, genre = "Drama" },
	{ id = "p6-07", name = "Eleceed", rarity = "Legendary", income = 7, genre = "Action" },
	{ id = "p6-08", name = "Weak Hero", rarity = "Legendary", income = 7, genre = "Action" },
	{ id = "p6-09", name = "Solo Leveling", rarity = "Mythic", income = 15, genre = "Action Fantasy" },
	{ id = "p6-10", name = "Tower of God", rarity = "Mythic", income = 15, genre = "Fantasy" },
}

-- Packs: pack ids match card id prefixes (p1-01 is in pack p1). odds are percentages; each row sums to 100.
-- 0.70.0 pacing pass (docs/PACING_V70.md): pack odds p1..p5 raised at the tail so the last unit of
-- every zone is reachable in hours, not days; p6 is unchanged.
CardData.packs = {
	{
		id = "p1",
		name = "Newsstand Pack",
		zone = 1,
		cardCount = 9,
		shape = { Common = 3, Rare = 2, Epic = 2, Legendary = 1, Mythic = 1 },
		odds = { Common = 66.5, Rare = 25, Epic = 6, Legendary = 1.5, Mythic = 1.0 },
	},
	{
		id = "p2",
		name = "Bookstore Pack",
		zone = 2,
		cardCount = 9,
		shape = { Common = 3, Rare = 2, Epic = 2, Legendary = 1, Mythic = 1 },
		odds = { Common = 45, Rare = 34, Epic = 14, Legendary = 5.0, Mythic = 2.0 },
	},
	{
		id = "p3",
		name = "Print Run Pack",
		zone = 3,
		cardCount = 9,
		shape = { Common = 3, Rare = 2, Epic = 2, Legendary = 1, Mythic = 1 },
		odds = { Common = 30, Rare = 38, Epic = 22, Legendary = 8.5, Mythic = 1.5 },
	},
	{
		id = "p4",
		name = "Studio Pack",
		zone = 4,
		cardCount = 9,
		shape = { Common = 3, Rare = 2, Epic = 2, Legendary = 1, Mythic = 1 },
		odds = { Common = 18, Rare = 32, Epic = 33, Legendary = 14, Mythic = 3 },
	},
	{
		id = "p5",
		name = "Archive Pack",
		zone = 5,
		cardCount = 9,
		shape = { Common = 3, Rare = 2, Epic = 2, Legendary = 1, Mythic = 1 },
		odds = { Common = 14, Rare = 21, Epic = 38, Legendary = 20, Mythic = 7 },
	},
	{
		id = "p6",
		name = "Finale Pack",
		zone = 6,
		cardCount = 10,
		shape = { Common = 0, Rare = 2, Epic = 3, Legendary = 3, Mythic = 2 },
		odds = { Common = 0, Rare = 10, Epic = 35, Legendary = 40, Mythic = 15 },
	},
}

return CardData
