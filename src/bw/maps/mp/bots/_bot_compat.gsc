// pmlbots compatibility shims: Bot Warfare was written against stock CoD4 scripts; Promod rewrote/removed these.
// Part of Promod Competitive Bots (derived from Bot Warfare by INeedGames; see docs/ATTRIBUTION.md)
maydropweapon( weap )
{
	return true;
}

isprimaryweapon( weap )
{
	c = weaponclass( weap );
	return ( c == "rifle" || c == "smg" || c == "mg" || c == "spread" || c == "sniper" );
}

issidearm( weap )
{
	return ( weaponclass( weap ) == "pistol" );
}

ishackweapon( weap )
{
	return false;
}

isgrenade( weap )
{
	return ( weaponclass( weap ) == "grenade" );
}

getrankforxp( xp )
{
	return 0;
}

getrankinfominxp( rank )
{
	return 0;
}

leaderdialog( a, b, c )
{
}

saveheadicon()
{
}

restoreheadicon()
{
}
